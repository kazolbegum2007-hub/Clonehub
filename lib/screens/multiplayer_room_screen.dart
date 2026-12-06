import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../api.dart';
import '../i18n.dart';
import '../mp_socket.dart';
import '../theme.dart';
import '../widgets.dart';
import 'wallet_screen.dart';

/// Multiplayer Teen Patti table — v2 cyan/blue oval felt over the
/// casino-hall background, dealer figure, gold INVITE seats, chip
/// stack + pot pill, silver PACK/SHOW + CHAAL cluster action bar.
/// Driven by a live server room: players come from the room state,
/// not hardcoded bot names. You sit bottom-centre; the turn player gets
/// a gold ring + countdown from `turnEndsAt`.
///
/// Two ways in:
/// - legacy: [level] only → joins a level room via POST /rooms/join.
/// - tier/board: [roomId] (+ [initialRoom], [tier], [boardName],
///   [boardNumber], [boot]) from [BoardSelectionScreen].
/// The ONLY board-switching control is the "Change Board" button, which
/// calls POST /rooms/change-board and reconnects to the new roomId in
/// the same tier. There is no other board/tier picker inside the table.
class MultiplayerRoomScreen extends StatefulWidget {
  final int? level;
  final String? roomId;
  final Map<String, dynamic>? initialRoom;
  final String? tier;
  final String? boardName;
  final int? boardNumber;
  final int? boot;

  const MultiplayerRoomScreen({
    this.level,
    this.roomId,
    this.initialRoom,
    this.tier,
    this.boardName,
    this.boardNumber,
    this.boot,
    super.key,
  });

  @override
  State<MultiplayerRoomScreen> createState() => _MultiplayerRoomScreenState();
}

class _MultiplayerRoomScreenState extends State<MultiplayerRoomScreen> {
  Map<String, dynamic>? _room;
  String? _roomId;
  Map<String, dynamic>? _balance;
  bool _busy = false;
  bool _joining = true;
  bool _hideCards = false;
  bool _changingBoard = false;
  bool _resultDismissed = false;
  String? _error;
  int _secondsLeft = 0;
  Timer? _clock;
  MultiplayerSocket? _mp;
  StreamSubscription<Map<String, dynamic>>? _roomSub;
  StreamSubscription<String>? _errorSub;

  /// Mutable board identity: Change Board updates these so the title
  /// and toast always show the NEW board, not the one we joined on.
  late String? _boardName;
  late int? _boardNumber;

  /// True once an 'active' state has been seen in THIS room since
  /// joining (reset on join / change-board). The winner overlay only
  /// shows after that — never for a room entered while already
  /// 'finished'.
  bool _sawActive = false;

  bool get _isTierRoom => widget.roomId != null;

  /// Top-bar title: tier/board name + number + boot.
  String get _roomTitle {
    if (_isTierRoom) {
      final board = _boardName ??
          (_boardNumber != null
              ? tr('board', {'n': fmtNum(_boardNumber!)})
              : tr('teen_patti'));
      final boot = widget.boot != null
          ? ' · ${tr('boot', {'n': fmtNum(widget.boot!)})}'
          : '';
      return '$board$boot';
    }
    return '${tr('teen_patti')} 👥 — Level ${widget.level ?? ''}';
  }

  /// Header subtitle: tier table · board #N · boot.
  String get _roomSubtitle {
    if (_isTierRoom) {
      final board = _boardName ??
          (_boardNumber != null
              ? tr('board', {'n': fmtNum(_boardNumber!)})
              : tr('teen_patti'));
      return '$board · ${tr('boot', {'n': fmtNum(_boot)})}';
    }
    return tr('teen_patti');
  }

  /// Board boot: tier boot from the board screen, else the room's boot.
  int get _boot {
    if (widget.boot != null) return widget.boot!;
    return _intOrNull(_room?['boot']) ?? 10;
  }

  /// What a chaal costs you right now: the table stake, doubled once
  /// you have seen your cards.
  int get _chaalCost => _youSeen ? 2 * _chaal : _chaal;

  /// "green-3" -> (tier 'green', number 3).
  ({String tier, int number})? _parseBoardId(String id) {
    final m = RegExp(r'^([a-zA-Z]+)-(\d+)$').firstMatch(id.trim());
    if (m == null) return null;
    return (tier: m.group(1)!, number: int.parse(m.group(2)!));
  }

  @override
  void initState() {
    super.initState();
    _boardName = widget.boardName;
    _boardNumber = widget.boardNumber;
    _sawActive = false;
    _join();
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _room == null) return;
      final ends = _room!['turnEndsAt'];
      final endMs = ends is num ? ends.toInt() : 0;
      final left = endMs > 0
          ? ((endMs - DateTime.now().millisecondsSinceEpoch) / 1000).ceil()
          : 0;
      final clamped = left < 0 ? 0 : left;
      if (clamped != _secondsLeft) setState(() => _secondsLeft = clamped);
    });
  }

  @override
  void dispose() {
    _clock?.cancel();
    _roomSub?.cancel();
    _errorSub?.cancel();
    // Fire-and-forget: leaving folds you if the hand is active, and
    // removes your seat if it is waiting/finished.
    _mp?.leave();
    _mp?.dispose();
    super.dispose();
  }

  Future<void> _join() async {
    setState(() {
      _joining = true;
      _error = null;
    });
    try {
      Map<String, dynamic>? room;
      String? roomId;
      if (_isTierRoom) {
        // Already seated by the board-selection join — no second join.
        roomId = widget.roomId;
        room = widget.initialRoom;
      } else {
        final res = await ApiClient.instance.joinRoom(widget.level!);
        final r = res['room'];
        room = r is Map<String, dynamic>
            ? r
            : (r is Map ? Map<String, dynamic>.from(r) : null);
        roomId = res['roomId']?.toString();
      }
      if (!mounted) return;
      final mp = MultiplayerSocket(level: _isTierRoom ? null : widget.level);
      _mp = mp;
      _roomSub = mp.roomState.listen((roomState) {
        if (!mounted) return;
        setState(() {
          // A new (non-finished) state clears a dismissed result overlay.
          if (roomState['status'] != 'finished') _resultDismissed = false;
          if (roomState['status'] == 'active') _sawActive = true;
          _room = roomState;
        });
      });
      _errorSub = mp.errors.listen((msg) {
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(msg)));
        }
      });
      setState(() {
        _roomId = roomId;
        _room = room;
        _joining = false;
        _sawActive = room?['status'] == 'active';
      });
      if (_roomId != null) {
        await mp.connect(_roomId!, initialRoom: _room);
      }
      await _refreshBalance();
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString().replaceFirst('Exception: ', '');
          _joining = false;
        });
      }
    }
  }

  /// Change Board: the ONLY board switch in the table. Same tier, new
  /// roomId — reconnect the socket to the new room.
  Future<void> _changeBoard() async {
    final roomId = _roomId;
    if (_changingBoard || roomId == null) return;
    setState(() => _changingBoard = true);
    try {
      final res = await ApiClient.instance.changeBoard(roomId);
      final newRoomId =
          (res['roomId'] ?? res['room']?['id'])?.toString();
      if (newRoomId == null || newRoomId.isEmpty) {
        throw Exception('no roomId in change-board response');
      }
      final r = res['room'];
      final newRoom = r is Map<String, dynamic>
          ? r
          : (r is Map ? Map<String, dynamic>.from(r) : null);
      // Parse the NEW board from the response (room/board id like
      // "green-3", or an explicit boardId/boardNumber) and update the
      // mutable board state BEFORE reconnecting, so the title and the
      // toast below both show the new board.
      final newBoardId = (res['boardId'] ??
              newRoom?['boardId'] ??
              newRoom?['id'] ??
              newRoomId)
          ?.toString();
      int? newNumber = _intOrNull(
          res['boardNumber'] ?? newRoom?['number'] ?? newRoom?['boardNumber']);
      if (newBoardId != null) {
        final parsed = _parseBoardId(newBoardId);
        if (parsed != null) {
          newNumber ??= parsed.number;
        }
      }
      await _mp?.leave();
      _mp?.dispose();
      _roomSub?.cancel();
      _errorSub?.cancel();
      if (!mounted) return;
      final mp = MultiplayerSocket(level: null);
      _mp = mp;
      _roomSub = mp.roomState.listen((roomState) {
        if (mounted) {
          setState(() {
            if (roomState['status'] != 'finished') _resultDismissed = false;
            if (roomState['status'] == 'active') _sawActive = true;
            _room = roomState;
          });
        }
      });
      _errorSub = mp.errors.listen((msg) {
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(msg)));
        }
      });
      setState(() {
        _roomId = newRoomId;
        _room = newRoom;
        _resultDismissed = false;
        _sawActive = newRoom?['status'] == 'active';
        if (newNumber != null) _boardNumber = newNumber;
        // Keep the name in sync with the new number when we have no
        // server-provided name (old server: derive from the id).
        if (newNumber != null) {
          _boardName = tr('board', {'n': fmtNum(newNumber)});
        }
      });
      await mp.connect(newRoomId, initialRoom: newRoom);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(tr('board_changed',
                  {'n': fmtNum(_boardNumber ?? 0)}))),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(
                  e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } finally {
      if (mounted) setState(() => _changingBoard = false);
    }
  }

  Future<void> _refreshBalance() async {
    try {
      final w = await ApiClient.instance.wallet();
      if (mounted) setState(() => _balance = w);
    } catch (_) {
      // Balance is display-only; a failed refresh must not break the room.
    }
  }

  Future<void> _doAction(String action) async {
    if (_busy || _mp == null) return;
    setState(() => _busy = true);
    try {
      await _mp!.action(action);
      await _refreshBalance();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _leaveToLobby() async {
    await _mp?.leave();
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _newHand() async {
    // Tier/board rooms stay in the same room — the next hand starts
    // there automatically. Just dismiss the result overlay.
    if (_isTierRoom) {
      setState(() => _resultDismissed = true);
      return;
    }
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await _mp?.leave();
      _mp?.dispose();
      _mp = null;
      _roomSub?.cancel();
      _errorSub?.cancel();
      setState(() {
        _room = null;
        _roomId = null;
      });
      await _join();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // ---------- derived room data ----------

  List<Map<String, dynamic>> get _players {
    final raw = _room?['players'];
    if (raw is! List) return [];
    return raw
        .whereType<Map>()
        .map((p) => Map<String, dynamic>.from(p))
        .toList();
  }

  int? get _myUserId {
    final id = ApiClient.instance.currentUser?['id'];
    return id is num ? id.toInt() : int.tryParse(id.toString());
  }

  Map<String, dynamic>? get _you {
    for (final p in _players) {
      if (p['userId'] == _myUserId) return p;
    }
    return null;
  }

  bool get _isFinished =>
      (_room?['status'] == 'finished' || _room?['result'] != null) &&
      !_resultDismissed &&
      _sawActive;

  bool get _isWaiting => _room?['status'] == 'waiting';

  /// Spectator mid-hand: you joined while a hand was already running.
  /// The server marks you waiting (player.waiting / spectator / inHand
  /// false, or room.waitingUserIds). Cards stay hidden, the action bar
  /// is disabled, and socket/poll updates auto-seat you next hand —
  /// no tap needed.
  bool get _youWaiting {
    if (!_isActive) return false;
    final you = _you;
    if (you == null) return false;
    if (you['waiting'] == true ||
        you['spectator'] == true ||
        you['inHand'] == false) {
      return true;
    }
    final waiting = _room?['waitingUserIds'];
    if (waiting is List) return waiting.contains(_myUserId);
    return false;
  }

  bool get _isActive => _room?['status'] == 'active';

  bool get _isMyTurn =>
      _isActive && _room?['currentTurnUserId'] == _myUserId;

  bool get _youFolded => _you?['folded'] == true;

  bool get _youSeen => _you?['seen'] == true;

  int get _chaal {
    final c = _room?['chaal'] ?? 0;
    return c is int ? c : int.tryParse(c.toString()) ?? 0;
  }

  int get _pot {
    final p = _room?['pot'] ?? 0;
    return p is int ? p : int.tryParse(p.toString()) ?? 0;
  }

  int get _walletTransferable {
    final t = _balance?['transferable'] ?? 0;
    return t is int ? t : int.tryParse(t.toString()) ?? 0;
  }

  int? _intOrNull(dynamic v) {
    if (v == null) return null;
    if (v is int) return v;
    if (v is num) return v.toInt();
    return int.tryParse(v.toString());
  }

  /// Players still in the hand (not folded, not waiting/spectating).
  /// Show is only offered when exactly 2 remain.
  int get _inHandCount {
    var n = 0;
    for (final p in _players) {
      if (p['folded'] == true) continue;
      if (p['waiting'] == true ||
          p['spectator'] == true ||
          p['inHand'] == false) {
        continue;
      }
      n++;
    }
    return n;
  }

  /// Localised short label for a player's last action, or null to hide.
  String? _lastActionLabel(dynamic action) {
    switch (action?.toString().toLowerCase()) {
      case 'chaal':
        return tr('la_chaal');
      case 'pack':
        return tr('la_pack');
      case 'show':
        return tr('la_show');
      case 'see':
        return tr('la_see');
      case 'raise':
        return tr('la_raise');
      default:
        return null;
    }
  }

  List<dynamic> _cardsOf(Map<String, dynamic> player) {
    final c = player['cards'];
    if (c is List) return c;
    return const [];
  }

  bool _isWinner(Map<String, dynamic> player) {
    final result = _room?['result'];
    if (result is! Map) return false;
    final ids = result['winnerUserIds'];
    if (ids is List) return ids.contains(player['userId']);
    final names = result['winnerNames'];
    if (names is List) {
      return names
          .map((e) => e.toString().toLowerCase())
          .contains((player['username'] ?? '').toString().toLowerCase());
    }
    return false;
  }

  // ---------- build ----------

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    // Back (system or app-bar) stands you up via leaveRoom (packs if in
    // a live hand) and returns to board selection; the table keeps
    // running — nothing is stopped locally.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        await _leaveToLobby();
      },
      child: Scaffold(
        backgroundColor: AppTheme.bg,
        appBar: AppBar(
          title: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_roomTitle),
              Text(
                _roomSubtitle,
                style: const TextStyle(
                  color: AppTheme.muted,
                  fontSize: 11,
                  fontWeight: FontWeight.normal,
                ),
              ),
            ],
          ),
          actions: [
            const Padding(
              padding: EdgeInsets.only(right: 8),
              child: Center(child: LangToggle()),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Center(child: CoinPill(amount: _walletTransferable)),
            ),
          ],
        ),
        body: _joining
            ? const Center(child: CircularProgressIndicator())
            : _error != null && _room == null
                ? _buildJoinError()
                : _room == null
                    ? const Center(child: CircularProgressIndicator())
                    : CasinoBackground(
                        child: Stack(
                          children: [
                            _buildTable(size),
                            _buildBoardBar(),
                            _buildTopRow(),
                            _buildDealer(size),
                            _buildSeats(size),
                            _buildCentre(size),
                            _buildTimerBar(),
                            if (_isWaiting) _buildWaitingOverlay(),
                            if (_youWaiting) _buildSpectatorBanner(),
                            if (_busy || _changingBoard)
                              const Positioned(
                                top: 8,
                                right: 16,
                                child: SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2),
                                ),
                              ),
                            if (_isFinished) _buildWinnerOverlay(),
                            _buildActionBar(),
                          ],
                        ),
                      ),
      ),
    );
  }

  Widget _buildJoinError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, color: AppTheme.red, size: 48),
            const SizedBox(height: 12),
            Text(
              _error ?? tr('could_not_join'),
              style: const TextStyle(color: AppTheme.cream, fontSize: 15),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            GoldButton(label: tr('try_again'), onPressed: _join),
            const SizedBox(height: 10),
            GoldButton(
              label: tr('back_to_lobby'),
              secondary: true,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      ),
    );
  }

  /// Cyan/blue oval felt over the casino-hall background (v2 table).
  Widget _buildTable(Size size) {
    return Positioned.fill(
      child: Padding(
        padding: EdgeInsets.only(
          left: size.width * 0.03,
          right: size.width * 0.03,
          top: size.height * 0.075,
          bottom: size.height * 0.05,
        ),
        child: const FeltTable(),
      ),
    );
  }

  /// Board bar below the header: board info left, gold Change Board
  /// button right — the ONLY board control inside the table.
  Widget _buildBoardBar() {
    return Positioned(
      left: 0,
      right: 0,
      top: 0,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        color: Colors.black38,
        child: Row(
          children: [
            Expanded(
              child: Text(
                _roomTitle,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (_isTierRoom)
              GestureDetector(
                onTap: _changingBoard ? null : _changeBoard,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [AppTheme.gold, AppTheme.goldDark],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    ),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    _changingBoard
                        ? tr('changing_board')
                        : '⇄ ${tr('change_board')}',
                    style: const TextStyle(
                      color: Colors.black,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _showTableInfo() {
    TableInfoPopup.show(
      context,
      boot: _boot,
      chaal: _chaal,
      pot: _pot,
      seated: _players.length,
    );
  }

  void _comingSoon(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  /// Top row of the felt: Buy pill top-left (opens Wallet — coins come
  /// only from a dealer, never free), camera / gear / chat top-right.
  /// Camera and chat are coming-soon toasts only; gear opens the
  /// table-info popup.
  Widget _buildTopRow() {
    return Positioned(
      left: 0,
      right: 0,
      top: MediaQuery.of(context).size.height * 0.088,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            BuyPill(
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const WalletScreen()),
              ),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                TableRoundButton(
                  icon: Icons.videocam,
                  onTap: () => _comingSoon(tr('camera_soon')),
                ),
                const SizedBox(width: 8),
                TableRoundButton(
                  icon: Icons.settings,
                  onTap: _showTableInfo,
                ),
                const SizedBox(width: 8),
                TableRoundButton(
                  icon: Icons.chat_bubble_outline,
                  onTap: () => _comingSoon(tr('chat_soon')),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// Drawn dealer figure at the top centre of the felt (TIP tag beside
  /// it). The TIP tag shows the same coming-soon toast as camera/chat —
  /// there is no tipping flow in v2.
  Widget _buildDealer(Size size) {
    return Positioned(
      left: 0,
      right: 0,
      top: size.height * 0.082,
      child: Center(
        child: DealerFigure(
          size: 84,
          onTip: () => _comingSoon(tr('coming_soon')),
        ),
      ),
    );
  }

  /// Seat slots around the oval, by seat index 0..5: left-top (0),
  /// top-centre (1, below the dealer), right-top (2), right side (3),
  /// hero bottom-centre (4), left side (5). You are rendered in YOUR
  /// seat slot (gold glow), wherever that is.
  List<Offset> _slots(Size size) {
    const seatW = 108.0;
    final leftX = size.width * 0.04;
    final rightX = size.width - seatW - size.width * 0.04;
    final cx = size.width / 2 - seatW / 2;
    final h = size.height;
    return [
      Offset(leftX, h * 0.21),
      Offset(cx, h * 0.185),
      Offset(rightX, h * 0.21),
      Offset(rightX, h * 0.40),
      Offset(cx, h * 0.62),
      Offset(leftX, h * 0.40),
    ];
  }

  Widget _buildSeats(Size size) {
    // EXACTLY 6 seats, built from the server `seat` values (0-5).
    // Unfilled slots show Empty; no extra bottom-centre "you" slot.
    final bySeat = <int, Map<String, dynamic>>{};
    for (final p in _players) {
      final seat = p['seat'];
      final idx = seat is num ? seat.toInt() : int.tryParse('$seat');
      if (idx != null && idx >= 0 && idx < 6) bySeat[idx] = p;
    }
    final slots = _slots(size);
    final children = <Widget>[];
    for (var i = 0; i < 6; i++) {
      final player = bySeat[i];
      children.add(_seat(size,
          left: slots[i].dx,
          top: slots[i].dy,
          player: player,
          isYou: player != null && player['userId'] == _myUserId));
    }
    return Stack(children: children);
  }

  Widget _seat(Size size,
      {required double left,
      required double top,
      Map<String, dynamic>? player,
      bool isYou = false}) {
    final bool empty = player == null;
    final String name =
        empty ? tr('empty') : (player['username'] ?? 'Player').toString();
    final bool folded = player?['folded'] == true;
    final bool seen = player?['seen'] == true;
    final bool connected = player?['connected'] != false;
    final bool isWinner = !empty && _isWinner(player);
    final bool isTurn = !empty &&
        _isActive &&
        _room?['currentTurnUserId'] == player['userId'];
    final String? handName = player?['handName']?.toString();
    final int contributed = player?['contributed'] is int
        ? player!['contributed'] as int
        : int.tryParse((player?['contributed'] ?? 0).toString()) ?? 0;
    final cards = _cardsOf(player ?? {});
    // Others' cards arrive as [null, null, null] until finished; yours
    // are always visible (unless you tapped Hide) — except while you
    // are a waiting spectator mid-hand, when your cards stay hidden.
    final bool faceDown =
        (!isYou && !_isFinished && (cards.isEmpty || cards.first == null)) ||
            (isYou && _youWaiting);

    return Positioned(
      left: left,
      top: top,
      child: Opacity(
        // Empty seats are dimmed; packed seats dim grey too.
        opacity: empty
            ? 1.0
            : (!connected
                ? 0.55
                : (folded ? 0.6 : 1.0)),
        child: SizedBox(
          width: 108,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (empty)
                const InviteSeat()
              else ...[
              // Timer RING around the turn player's avatar: gold, red
              // under 5 s. The linear bar at the bottom stays too.
              SizedBox(
                width: 54,
                height: 54,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    if (isTurn)
                      SizedBox(
                        width: 54,
                        height: 54,
                        child: CircularProgressIndicator(
                          value: (_secondsLeft / 15).clamp(0.0, 1.0),
                          strokeWidth: 3,
                          color: _secondsLeft <= 5
                              ? AppTheme.red
                              : AppTheme.gold,
                          backgroundColor: Colors.white24,
                        ),
                      ),
                    AvatarCircle(
                      name: name,
                      size: isYou ? 50 : 46,
                      goldRing: isYou || isWinner,
                      purpleRing: true,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 2),
              Text(
                name,
                style: TextStyle(
                  color: isYou ? AppTheme.gold : Colors.white,
                  fontWeight: isYou ? FontWeight.bold : FontWeight.w500,
                  fontSize: 12,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              ],
              if (!empty) ...[
                Text(
                  player['isBot'] == true
                      ? '${tr('bot')} • 🪙 ${fmtNum(contributed)}'
                      : '🪙 ${fmtNum(contributed)}',
                  style: const TextStyle(color: Colors.white70, fontSize: 11),
                ),
                // Bet pill (gold border) when the player has put coins in.
                if (contributed > 0)
                  Container(
                    margin: const EdgeInsets.only(top: 2),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 7, vertical: 1),
                    decoration: BoxDecoration(
                      color: Colors.black45,
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(color: AppTheme.gold, width: 1),
                    ),
                    child: Text(
                      tr('bet', {'n': '৳${fmtNum(contributed)}'}),
                      style: const TextStyle(
                          color: AppTheme.gold,
                          fontSize: 10,
                          fontWeight: FontWeight.bold),
                    ),
                  ),
                _badge(
                  folded: folded,
                  seen: seen,
                  isWinner: isWinner,
                  connected: connected,
                ),
                // Last-action pill from player['lastAction'] (new
                // server); hidden when absent (old server).
                if (_lastActionLabel(player['lastAction']) != null)
                  Container(
                    margin: const EdgeInsets.only(top: 2),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                    decoration: BoxDecoration(
                      color: AppTheme.gold.withValues(alpha: 0.9),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      _lastActionLabel(player['lastAction'])!,
                      style: const TextStyle(
                          color: Colors.black,
                          fontSize: 10,
                          fontWeight: FontWeight.bold),
                    ),
                  ),
                if (isTurn)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      tr('your_turn', {'s': fmtNum(_secondsLeft)}),
                      style: const TextStyle(
                        color: AppTheme.gold,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                // Bot thinking dots under the turn bot's avatar.
                if (isTurn && player['isBot'] == true)
                  const _ThinkingDots(),
                const SizedBox(height: 4),
                // Hero blind cards carry an orange SEE ribbon; other
                // players' cards stay face-down until showdown.
                Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.center,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: List.generate(3, (i) {
                    final card = i < cards.length &&
                            cards[i] is Map<String, dynamic>
                        ? cards[i] as Map<String, dynamic>
                        : null;
                    final bool down =
                        faceDown || (isYou && _hideCards) || card == null;
                    // Card flip at showdown: scale + rotation when the
                    // revealed state changes.
                    return AnimatedSwitcher(
                      duration: const Duration(milliseconds: 450),
                      transitionBuilder: (child, animation) {
                        final curved = CurvedAnimation(
                            parent: animation, curve: Curves.easeInOut);
                        return ScaleTransition(
                          scale: Tween<double>(begin: 0.6, end: 1)
                              .animate(curved),
                          child: RotationTransition(
                            turns: Tween<double>(begin: 0.25, end: 0)
                                .animate(curved),
                            child: child,
                          ),
                        );
                      },
                      child: Padding(
                        key: ValueKey(
                            '${_isFinished}_${card?['label'] ?? card?['rank'] ?? 'down'}_$i'),
                        padding:
                            const EdgeInsets.symmetric(horizontal: 1.5),
                        child: PlayingCard(
                          card: down ? null : card,
                          faceDown: down,
                          width: isYou ? 40 : 34,
                          height: isYou ? 58 : 50,
                        ),
                      ),
                    );
                  }),
                    ),
                    if (isYou &&
                        !seen &&
                        !_youWaiting &&
                        cards.any((c) => c is Map<String, dynamic>))
                      Positioned(
                        top: -8,
                        right: -6,
                        child: Transform.rotate(
                          angle: 0.12,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [
                                  AppTheme.inviteOrange,
                                  AppTheme.inviteOrangeDark
                                ],
                              ),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.white70),
                            ),
                            child: Text(
                              tr('see'),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                // Hand-rank badge: under YOUR cards whenever you are in
                // the hand and have cards (the server reveals your own
                // handName to you); for everyone else only at showdown.
                // Once seen, your rank shows as a gold pill.
                if (handName != null &&
                    handName.isNotEmpty &&
                    ((isYou &&
                            cards.any((c) => c is Map<String, dynamic>)) ||
                        _isFinished))
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Container(
                      padding: isYou && seen
                          ? const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 2)
                          : EdgeInsets.zero,
                      decoration: isYou && seen
                          ? BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [AppTheme.gold, AppTheme.goldDark],
                              ),
                              borderRadius: BorderRadius.circular(9),
                            )
                          : null,
                      child: Text(
                        handName,
                        style: TextStyle(
                          color: isYou && seen
                              ? Colors.black
                              : AppTheme.gold,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _badge({
    required bool folded,
    required bool seen,
    required bool isWinner,
    required bool connected,
  }) {
    String label;
    Color color;
    if (!connected) {
      label = tr('offline');
      color = Colors.grey;
    } else if (isWinner) {
      label = tr('winner');
      color = AppTheme.gold;
    } else if (folded) {
      label = tr('packed');
      color = AppTheme.red;
    } else if (seen) {
      label = tr('seen');
      color = Colors.green;
    } else {
      label = tr('blind');
      color = Colors.grey;
    }
    return Container(
      margin: const EdgeInsets.only(top: 2),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: const TextStyle(
            color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
      ),
    );
  }

  /// Centre of the table (40% height): chip stack + pot pill.
  Widget _buildCentre(Size size) {
    return Positioned(
      left: 0,
      right: 0,
      top: size.height * 0.40,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          PotCluster(pot: _pot),
          if (_mp != null && !_mp!.usingSocket)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                tr('polling'),
                style: const TextStyle(color: Colors.white54, fontSize: 11),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildTimerBar() {
    return Positioned(
      left: 16,
      right: 16,
      bottom: 118,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            _youWaiting
                ? tr('waiting_spectator')
                : _isActive
                    ? (_isMyTurn
                        ? tr('your_turn', {'s': fmtNum(_secondsLeft)})
                        : tr('turn_seconds', {'s': fmtNum(_secondsLeft)}))
                    : _isWaiting
                        ? tr('waiting_players')
                        : tr('hand_finished'),
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
          const SizedBox(height: 3),
          LinearProgressIndicator(
            value: _isActive ? _secondsLeft / 15 : 0,
            backgroundColor: Colors.white24,
            valueColor: const AlwaysStoppedAnimation<Color>(AppTheme.gold),
            minHeight: 4,
          ),
        ],
      ),
    );
  }

  /// WAITING badge/state for a mid-hand spectator: cards hidden,
  /// action bar disabled, and a note that they auto-join next hand.
  Widget _buildSpectatorBanner() {
    return Positioned(
      left: 24,
      right: 24,
      top: MediaQuery.of(context).size.height * 0.42,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.78),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppTheme.gold),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '⏳ ${tr('waiting_spectator')}',
              style: const TextStyle(
                color: AppTheme.gold,
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              tr('waiting_spectator_sub'),
              style: const TextStyle(color: Colors.white70, fontSize: 12),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWaitingOverlay() {
    final names = _players
        .map((p) => (p['username'] ?? 'Player').toString())
        .join(', ');
    return Positioned(
      left: 24,
      right: 24,
      top: MediaQuery.of(context).size.height * 0.42,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.78),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppTheme.gold),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              tr('waiting_players'),
              style: const TextStyle(
                color: AppTheme.gold,
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              names.isEmpty
                  ? tr('alone_room')
                  : tr('in_room', {'names': names}),
              style: const TextStyle(color: Colors.white, fontSize: 13),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 4),
            Text(
              tr('hand_starts_soon'),
              style: const TextStyle(color: Colors.white70, fontSize: 12),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: 140,
              child: GoldButton(
                label: tr('leave'),
                secondary: true,
                onPressed: _busy ? null : _leaveToLobby,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Bottom action bar — shown ONLY on the hero's turn. Silver
  /// PACK / SHOW buttons + a dark-teal CHAAL/Blind cluster with a "+"
  /// raise button. Buttons go dim (38%) when coins are insufficient.
  Widget _buildActionBar() {
    final bool showBar =
        _isActive && !_youFolded && !_youWaiting && _isMyTurn;
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 16),
        decoration: const BoxDecoration(
          color: AppTheme.cardBg,
          border: Border(top: BorderSide(color: AppTheme.goldDark)),
        ),
        child: showBar
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Message line (+ Hide toggle once seen) above the
                  // buttons, then the hand-rank line.
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          tr('your_turn', {'s': fmtNum(_secondsLeft)}),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      if (_youSeen)
                        TextButton(
                          onPressed: _busy
                              ? null
                              : () => setState(
                                  () => _hideCards = !_hideCards),
                          child: Text(
                            _hideCards
                                ? tr('see_cards_seen')
                                : tr('hide_cards'),
                            style: const TextStyle(color: AppTheme.gold),
                          ),
                        ),
                    ],
                  ),
                  if (_youSeen &&
                      (_you?['handName']?.toString().isNotEmpty ?? false))
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 6),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [AppTheme.gold, AppTheme.goldDark],
                          ),
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Text(
                          _you!['handName'].toString(),
                          style: const TextStyle(
                            color: Colors.black,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: SilverButton(
                          label: '✕ ${tr('pack')}',
                          tone: SilverTone.red,
                          onPressed:
                              _busy ? null : () => _doAction('pack'),
                        ),
                      ),
                      if (!_youSeen) ...[
                        const SizedBox(width: 6),
                        Expanded(
                          flex: 2,
                          child: SilverButton(
                            label: tr('see'),
                            onPressed:
                                (_busy || _walletTransferable < 2 * _chaal)
                                    ? null
                                    : () => _doAction('see'),
                          ),
                        ),
                      ],
                      if (_inHandCount == 2) ...[
                        const SizedBox(width: 6),
                        Expanded(
                          flex: 2,
                          child: SilverButton(
                            label: tr('show_amt',
                                {'n': '৳${fmtNum(_chaal)}'}),
                            tone: SilverTone.green,
                            onPressed:
                                _busy ? null : () => _doAction('show'),
                          ),
                        ),
                      ],
                      const SizedBox(width: 6),
                      Expanded(
                        flex: 5,
                        child: ChaalCluster(
                          label: _youSeen
                              ? tr('chaal',
                                  {'n': '৳${fmtNum(_chaalCost)}'})
                              : tr('blind_amt',
                                  {'n': '৳${fmtNum(_chaal)}'}),
                          onChaal:
                              (_busy || _walletTransferable < _chaalCost)
                                  ? null
                                  : () => _doAction('chaal'),
                          onRaise: (_busy ||
                                  _walletTransferable < 2 * _chaalCost)
                              ? null
                              : () => _doAction('raise'),
                        ),
                      ),
                    ],
                  ),
                ],
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _isFinished
                        ? tr('hand_finished')
                        : _youWaiting
                            ? tr('waiting_spectator')
                            : _isWaiting
                                ? tr('waiting_players')
                                : _youFolded
                                    ? tr('you_packed')
                                    : _isActive
                                        ? tr('waiting_turn')
                                        : tr('waiting'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white60),
                  ),
                  if (_isActive &&
                      !_youFolded &&
                      !_youWaiting &&
                      !_isMyTurn) ...[
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: _busy
                          ? null
                          : () {
                              if (_youSeen) {
                                setState(() => _hideCards = !_hideCards);
                              } else {
                                _doAction('see');
                              }
                            },
                      child: Text(
                        _youSeen
                            ? (_hideCards
                                ? tr('see_cards_seen')
                                : tr('hide_cards'))
                            : tr('see_cards'),
                        style: const TextStyle(color: AppTheme.gold),
                      ),
                    ),
                  ],
                ],
              ),
      ),
    );
  }

  Widget _buildWinnerOverlay() {
    final result = _room?['result'];
    final Map<String, dynamic> res =
        result is Map<String, dynamic> ? result : {};
    final List winners =
        res['winnerNames'] is List ? res['winnerNames'] as List : const [];
    final List<String> handLines = <String>[];
    if (res['hands'] is List) {
      for (final h in res['hands'] as List) {
        if (h is Map) handLines.add('${h['name']}: ${h['handName']}');
      }
    }
    final int pot = res['pot'] is int
        ? res['pot'] as int
        : int.tryParse((res['pot'] ?? _pot).toString()) ?? _pot;
    final int fee = res['fee'] is int
        ? res['fee'] as int
        : int.tryParse((res['fee'] ?? 0).toString()) ?? 0;
    final int payout = res['payout'] is int
        ? res['payout'] as int
        : int.tryParse((res['payout'] ?? 0).toString()) ?? 0;
    final String winnerText =
        winners.isEmpty ? '—' : winners.map((e) => e.toString()).join(', ');
    final myName =
        (ApiClient.instance.currentUser?['username'] ?? '').toString();
    final bool youWon = winners
        .map((e) => e.toString().toLowerCase())
        .contains(myName.toLowerCase());

    return Positioned.fill(
      child: Stack(
        children: [
          Container(
            color: Colors.black.withValues(alpha: 0.72),
            alignment: Alignment.center,
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 32),
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppTheme.cardBg,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppTheme.gold, width: 2),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('🏆', style: TextStyle(fontSize: 40)),
                  const SizedBox(height: 8),
                  if (youWon) ...[
                    Text(
                      tr('you_won_label'),
                      style: const TextStyle(
                        color: AppTheme.gold,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    // Payout counts up from 0 over ~750 ms.
                    TweenAnimationBuilder<int>(
                      tween: IntTween(begin: 0, end: payout),
                      duration: const Duration(milliseconds: 750),
                      builder: (context, value, _) => Text(
                        '🪙 ${fmtNum(value)}',
                        style: const TextStyle(
                          color: AppTheme.gold,
                          fontSize: 28,
                          fontWeight: FontWeight.bold,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ] else
                    Text(
                      tr('won', {'name': winnerText}),
                      style: const TextStyle(
                        color: AppTheme.gold,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
              const SizedBox(height: 10),
              ...handLines.map(
                (line) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Text(
                    line,
                    style: const TextStyle(color: Colors.white, fontSize: 14),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                  tr('pot_fee_note', {
                    'pot': fmtNum(pot),
                    'fee': fmtNum(fee),
                    'payout': fmtNum(payout),
                  }),
                  style: const TextStyle(color: Colors.white70)),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: GoldButton(
                      label: tr('new_hand'),
                      onPressed: _busy ? null : _newHand,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: GoldButton(
                      label: tr('back_to_lobby'),
                      secondary: true,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
          // Falling gold confetti when YOU won (auto-stops).
          if (youWon) const _ConfettiOverlay(),
        ],
      ),
    );
  }
}

/// Bot thinking dots: cycles 1–3 dots every 400 ms.
class _ThinkingDots extends StatefulWidget {
  const _ThinkingDots();

  @override
  State<_ThinkingDots> createState() => _ThinkingDotsState();
}

class _ThinkingDotsState extends State<_ThinkingDots> {
  int _dots = 1;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(milliseconds: 400), (_) {
      if (mounted) setState(() => _dots = _dots % 3 + 1);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Text(
        '${'●' * _dots} ${tr('thinking')}',
        style: const TextStyle(color: AppTheme.muted, fontSize: 10),
      ),
    );
  }
}

/// Falling gold confetti dots for a win (~26 dots, ~2.5 s, then stops).
class _ConfettiOverlay extends StatefulWidget {
  const _ConfettiOverlay();

  @override
  State<_ConfettiOverlay> createState() => _ConfettiOverlayState();
}

class _ConfettiOverlayState extends State<_ConfettiOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final List<({double x, double delay, double size, double speed})>
      _dots;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2500),
    )..forward();
    final rand = math.Random(7);
    _dots = List.generate(26, (_) {
      return (
        x: rand.nextDouble(),
        delay: rand.nextDouble() * 0.5,
        size: 5 + rand.nextDouble() * 6,
        speed: 0.7 + rand.nextDouble() * 0.6,
      );
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (context, _) {
          return LayoutBuilder(
            builder: (context, constraints) {
              final h = constraints.maxHeight;
              final w = constraints.maxWidth;
              return Stack(
                children: _dots.map((d) {
                  final progress =
                      ((_ctrl.value - d.delay) / d.speed).clamp(0.0, 1.0);
                  return Positioned(
                    left: d.x * w,
                    top: progress * h,
                    child: Opacity(
                      opacity: 1 - progress,
                      child: Container(
                        width: d.size,
                        height: d.size,
                        decoration: const BoxDecoration(
                          color: AppTheme.gold,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              );
            },
          );
        },
      ),
    );
  }
}
