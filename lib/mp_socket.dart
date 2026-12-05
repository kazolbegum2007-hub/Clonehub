import 'dart:async';

import 'package:socket_io_client/socket_io_client.dart' as io;

import 'api.dart';

/// Live room-state transport for multiplayer Teen Patti.
///
/// Primary transport is Socket.io (server pushes `room_state` after every
/// change). If the socket cannot connect, or drops, this falls back to
/// REST polling every 2 s and resumes the socket when it reconnects.
///
/// Polling note: polling first tries GET /api/game/rooms/:roomId (new
/// server), which returns the full room for a seated player. On an old
/// server that endpoint 404s, so polling falls back to two degraded
/// paths — re-join a *waiting* room (safe: the server returns the full
/// room for a player already sitting in a waiting room) and merge the
/// `listRooms` summary (pot / status / connected flags) into the last
/// full state for an *active* room. A full refresh of an active room
/// arrives after your own next action (REST returns the full room).
/// The socket path has none of these limits.
///
/// Usage:
/// ```dart
/// final mp = MultiplayerSocket(level: level);
/// mp.roomState.listen((room) => setState(() => _room = room));
/// mp.errors.listen((msg) => _snack(msg));
/// await mp.connect(roomId, initialRoom: joinResponse['room']);
/// await mp.action('chaal'); // REST; the room comes back on roomState
/// await mp.leave();
/// mp.dispose();
/// ```
class MultiplayerSocket {
  /// [level] is the legacy level-room id. Tier/board rooms pass null:
  /// polling then only merges the room-list summary and never re-joins
  /// via the legacy level endpoint (that would land in a different room).
  MultiplayerSocket({this.level});

  final int? level;

  final StreamController<Map<String, dynamic>> _stateController =
      StreamController<Map<String, dynamic>>.broadcast();
  final StreamController<String> _errorController =
      StreamController<String>.broadcast();

  /// Full room states, newest first. Emitted on socket push, on your own
  /// actions, and (degraded) on poll ticks.
  Stream<Map<String, dynamic>> get roomState => _stateController.stream;

  /// Server `room_error` messages and transport problems.
  Stream<String> get errors => _errorController.stream;

  /// True while the socket is connected (live pushes). False while
  /// polling — the UI shows a small "Polling…" hint in that case.
  bool get usingSocket => _socketConnected;

  bool get usingPolling => _pollTimer != null;

  io.Socket? _socket;
  bool _socketConnected = false;
  Timer? _pollTimer;
  String? _roomId;
  Map<String, dynamic>? _lastRoom;
  bool _disposed = false;

  /// Connects the socket for [roomId] and emits [initialRoom] first
  /// (usually the `room` from the join REST response).
  Future<void> connect(String roomId,
      {Map<String, dynamic>? initialRoom}) async {
    _roomId = roomId;
    if (initialRoom != null) {
      _lastRoom = Map<String, dynamic>.from(initialRoom);
      _stateController.add(_lastRoom!);
    }
    _connectSocket();
    // If the socket has not connected within 3 s, start polling so the
    // table is never stuck on a stale state.
    Future.delayed(const Duration(seconds: 3), () {
      if (!_disposed && !_socketConnected) _startPolling();
    });
  }

  void _connectSocket() {
    final token = ApiClient.instance.token;
    if (token == null || token.isEmpty) {
      _startPolling();
      return;
    }
    try {
      final socket = io.io(
        ApiClient.instance.baseUrl,
        io.OptionBuilder()
            .setTransports(['websocket'])
            .setAuth(<String, dynamic>{'token': token})
            .enableForceNew()
            .build(),
      );
      _socket = socket;
      socket.onConnect((_) {
        if (_disposed) return;
        _socketConnected = true;
        _stopPolling();
        socket.emit('join_room', <String, dynamic>{'roomId': _roomId});
      });
      socket.on('room_state', (data) {
        if (_disposed) return;
        final room = _roomFrom(data);
        if (room != null) {
          _lastRoom = room;
          _stateController.add(room);
        }
      });
      socket.on('room_error', (data) {
        if (_disposed) return;
        final msg = data is Map
            ? (data['error']?.toString() ?? 'room error')
            : data.toString();
        _errorController.add(msg);
      });
      socket.onDisconnect((_) {
        if (_disposed) return;
        _socketConnected = false;
        _startPolling();
      });
      socket.onConnectError((data) {
        if (_disposed) return;
        _socketConnected = false;
        _startPolling();
      });
      socket.connect();
    } catch (_) {
      _socketConnected = false;
      _startPolling();
    }
  }

  Map<String, dynamic>? _roomFrom(dynamic data) {
    if (data is Map<String, dynamic>) {
      final room = data['room'];
      if (room is Map<String, dynamic>) return room;
      if (room is Map) return Map<String, dynamic>.from(room);
    }
    if (data is Map) {
      final room = data['room'];
      if (room is Map) return Map<String, dynamic>.from(room);
    }
    return null;
  }

  /// Performs a room action over REST (the source of truth) and emits
  /// the returned full room. Returns the raw response map.
  Future<Map<String, dynamic>> action(String actionName) async {
    final roomId = _roomId;
    if (roomId == null) throw Exception('not in a room');
    final res = await ApiClient.instance.roomAction(roomId, actionName);
    final room = res['room'];
    if (room is Map<String, dynamic>) {
      _lastRoom = room;
      if (!_stateController.isClosed) _stateController.add(room);
    } else if (room is Map) {
      _lastRoom = Map<String, dynamic>.from(room);
      if (!_stateController.isClosed) _stateController.add(_lastRoom!);
    }
    return res;
  }

  /// Leaves the room over REST (server folds you if the hand is active).
  Future<void> leave() async {
    final roomId = _roomId;
    _roomId = null;
    _stopPolling();
    _socket?.disconnect();
    if (roomId != null) {
      try {
        await ApiClient.instance.leaveRoom(roomId);
      } catch (_) {
        // Leaving is best-effort on exit; the server also drops
        // disconnected players from waiting rooms after 30 s.
      }
    }
  }

  void _startPolling() {
    if (_pollTimer != null || _disposed || _roomId == null) return;
    _pollTimer = Timer.periodic(const Duration(seconds: 2), (_) => _poll());
  }

  void _stopPolling() {
    _pollTimer?.cancel();
    _pollTimer = null;
  }

  Future<void> _poll() async {
    final roomId = _roomId;
    if (roomId == null || _disposed) return;
    try {
      final last = _lastRoom;
      // Tier rooms: try the NEW single-room endpoint first — it returns
      // the full room (players, hands, turn). Old servers 404/400, in
      // which case fall through to the summary merge below.
      final lvl = level;
      if (lvl == null && last != null) {
        try {
          final res = await ApiClient.instance.roomById(roomId);
          final room = res['room'];
          if (room is Map<String, dynamic>) {
            _lastRoom = room;
            if (!_stateController.isClosed) _stateController.add(room);
            return;
          } else if (room is Map) {
            _lastRoom = Map<String, dynamic>.from(room);
            if (!_stateController.isClosed) _stateController.add(_lastRoom!);
            return;
          }
        } catch (_) {
          // Old server — fall through to the list-summary merge.
        }
      }
      // Waiting room (legacy level rooms only): re-join is safe and
      // returns the full room. Tier rooms have no re-join endpoint, so
      // fall through to the summary merge instead.
      if (last != null && last['status'] == 'waiting' && lvl != null) {
        final res = await ApiClient.instance.joinRoom(lvl);
        final room = res['room'];
        if (room is Map<String, dynamic>) {
          _lastRoom = room;
          if (!_stateController.isClosed) _stateController.add(room);
        } else if (room is Map) {
          _lastRoom = Map<String, dynamic>.from(room);
          if (!_stateController.isClosed) _stateController.add(_lastRoom!);
        }
        return;
      }
      // Active/finished room: merge the list summary into the last
      // full state (pot, status, connected flags only).
      final res = await ApiClient.instance.listRooms(level);
      final rooms = res['rooms'];
      if (rooms is! List) return;
      Map<String, dynamic>? summary;
      for (final r in rooms) {
        if (r is Map && r['id']?.toString() == roomId) {
          summary = Map<String, dynamic>.from(r);
          break;
        }
      }
      if (summary == null || last == null) return;
      final merged = Map<String, dynamic>.from(last);
      merged['pot'] = summary['pot'] ?? merged['pot'];
      merged['status'] = summary['status'] ?? merged['status'];
      final sumPlayers = summary['players'];
      final lastPlayers = merged['players'];
      if (sumPlayers is List && lastPlayers is List) {
        for (final sp in sumPlayers) {
          if (sp is! Map) continue;
          for (final lp in lastPlayers) {
            if (lp is Map &&
                lp['seat'] == sp['seat'] &&
                lp['userId'] == sp['userId']) {
              lp['connected'] = sp['connected'] ?? lp['connected'];
            }
          }
        }
      }
      _lastRoom = merged;
      if (!_stateController.isClosed) _stateController.add(merged);
    } catch (_) {
      // Poll failures are silent; the next tick retries.
    }
  }

  void dispose() {
    _disposed = true;
    _stopPolling();
    _socket?.disconnect();
    _socket?.dispose();
    _socket = null;
    _stateController.close();
    _errorController.close();
  }
}

/// Generic live-table socket for Dragon Tiger / Andar Bahar.
///
/// Listens to server-pushed state events (e.g. `dt_state`, `ab_state`).
/// The screens ALSO poll the matching REST endpoint every 2 s, so a
/// missing/failed socket never stalls the table — polling is the
/// fallback and the socket is a latency improvement only.
class LiveTableSocket {
  LiveTableSocket({required this.events});

  final List<String> events;

  final StreamController<Map<String, dynamic>> _controller =
      StreamController<Map<String, dynamic>>.broadcast();

  /// Emits {'event': 'dt_state'|'ab_state', 'data': <decoded map>}.
  Stream<Map<String, dynamic>> get states => _controller.stream;

  bool get connected => _connected;

  io.Socket? _socket;
  bool _connected = false;
  bool _disposed = false;

  void connect() {
    final token = ApiClient.instance.token;
    if (token == null || token.isEmpty) return;
    try {
      final socket = io.io(
        ApiClient.instance.baseUrl,
        io.OptionBuilder()
            .setTransports(['websocket'])
            .setAuth(<String, dynamic>{'token': token})
            .enableForceNew()
            .build(),
      );
      _socket = socket;
      socket.onConnect((_) {
        if (_disposed) return;
        _connected = true;
      });
      for (final event in events) {
        socket.on(event, (data) {
          if (_disposed || _controller.isClosed) return;
          final map = data is Map<String, dynamic>
              ? data
              : (data is Map
                  ? Map<String, dynamic>.from(data)
                  : <String, dynamic>{'data': data});
          _controller.add(<String, dynamic>{'event': event, 'data': map});
        });
      }
      socket.onDisconnect((_) => _connected = false);
      socket.onConnectError((_) => _connected = false);
      socket.connect();
    } catch (_) {
      _connected = false;
    }
  }

  void dispose() {
    _disposed = true;
    _socket?.disconnect();
    _socket?.dispose();
    _socket = null;
    _controller.close();
  }
}
