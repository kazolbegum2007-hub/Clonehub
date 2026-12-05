import 'dart:async';

import 'package:flutter/material.dart';

import '../api.dart';
import '../mp_socket.dart';
import '../theme.dart';
import '../widgets.dart';

/// Multiplayer Teen Patti table — same gold/dark look as
/// [TeenPattiScreen] (green felt oval, 6 seats, centre pot, action bar)
/// but driven by a live server room: players come from the room state,
/// not hardcoded bot names. You sit bottom-centre; the turn player gets
/// a gold ring + countdown from `turnEndsAt`.
class MultiplayerRoomScreen extends StatefulWidget {
  final int level;

  const MultiplayerRoomScreen({required this.level, super.key});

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
  String? _error;
  int _secondsLeft = 0;
  Timer? _clock;
  MultiplayerSocket? _mp;
  StreamSubscription<Map<String, dynamic>>? _roomSub;
  StreamSubscription<String>? _errorSub;

  @override
  void initState() {
    super.initState();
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
      final res = await ApiClient.instance.joinRoom(widget.level);
      final room = res['room'];
      if (!mounted) return;
      final mp = MultiplayerSocket(level: widget.level);
      _mp = mp;
      _roomSub = mp.roomState.listen((roomState) {
        if (mounted) setState(() => _room = roomState);
      });
      _errorSub = mp.errors.listen((msg) {
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(msg)));
        }
      });
      setState(() {
        _roomId = res['roomId']?.toString();
        _room = room is Map<String, dynamic>
            ? room
            : (room is Map ? Map<String, dynamic>.from(room) : null);
        _joining = false;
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
      _room?['status'] == 'finished' || _room?['result'] != null;

  bool get _isWaiting => _room?['status'] == 'waiting';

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

  int get _balanceTotal {
    final t = _balance?['total'] ?? 0;
    return t is int ? t : int.tryParse(t.toString()) ?? 0;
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
    return Scaffold(
      backgroundColor: AppTheme.bg,
      appBar: AppBar(
        title: Text('Teen Patti 👥 — Level ${widget.level}'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(child: CoinPill(amount: _balanceTotal)),
          ),
        ],
      ),
      body: _joining
          ? const Center(child: CircularProgressIndicator())
          : _error != null && _room == null
              ? _buildJoinError()
              : _room == null
                  ? const Center(child: CircularProgressIndicator())
                  : Stack(
                      children: [
                        _buildTable(size),
                        _buildSeats(size),
                        _buildCentre(size),
                        _buildTimerBar(),
                        if (_isWaiting) _buildWaitingOverlay(),
                        if (_busy)
                          const Positioned(
                            top: 8,
                            right: 16,
                            child: SizedBox(
                              width: 20,
                              height: 20,
                              child:
                                  CircularProgressIndicator(strokeWidth: 2),
                            ),
                          ),
                        if (_isFinished) _buildWinnerOverlay(),
                        _buildActionBar(),
                      ],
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
              _error ?? 'Could not join the room',
              style: const TextStyle(color: AppTheme.cream, fontSize: 15),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            GoldButton(label: 'Try Again', onPressed: _join),
            const SizedBox(height: 10),
            GoldButton(
              label: 'Back to Lobby',
              secondary: true,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      ),
    );
  }

  /// Green felt oval table with a brown/gold outer rail (same as bots).
  Widget _buildTable(Size size) {
    return Positioned.fill(
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: size.width * 0.03,
          vertical: size.height * 0.06,
        ),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: const BorderRadius.all(Radius.elliptical(220, 160)),
            gradient: const LinearGradient(
              colors: [Color(0xFF5A3A1A), Color(0xFF3A2410)],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
            border: Border.all(color: AppTheme.gold, width: 3),
            boxShadow: const [
              BoxShadow(color: Colors.black54, blurRadius: 18, spreadRadius: 2),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Container(
              decoration: const BoxDecoration(
                borderRadius: BorderRadius.all(Radius.elliptical(200, 145)),
                gradient: RadialGradient(
                  colors: [AppTheme.felt, AppTheme.feltDark],
                  center: Alignment.center,
                  radius: 0.9,
                ),
                border: Border(
                  top: BorderSide(color: Color(0xFF1E7A46), width: 2),
                  bottom: BorderSide(color: Color(0xFF065027), width: 2),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Seat slots around the oval. You are always bottom-centre; the other
  /// players fill the surrounding slots in seat order. Slots are computed
  /// from the screen width so the table fits at 380 px.
  List<Offset> _slots(Size size) {
    const seatW = 108.0;
    const leftX = 6.0;
    final rightX = size.width - seatW - 6;
    final cx = size.width / 2 - seatW / 2;
    final h = size.height;
    return [
      Offset(leftX, h * 0.09),
      Offset(cx - 72, h * 0.03),
      Offset(cx + 72, h * 0.03),
      Offset(rightX, h * 0.09),
      Offset(rightX, h * 0.36),
      Offset(leftX, h * 0.36),
    ];
  }

  Widget _buildSeats(Size size) {
    final you = _you;
    final others = _players
        .where((p) => p['userId'] != _myUserId)
        .toList()
      ..sort((a, b) =>
          ((a['seat'] as num?)?.toInt() ?? 0) -
          ((b['seat'] as num?)?.toInt() ?? 0));
    final slots = _slots(size);
    final children = <Widget>[];
    for (var i = 0; i < slots.length; i++) {
      final player = i < others.length ? others[i] : null;
      children.add(_seat(size,
          left: slots[i].dx, top: slots[i].dy, player: player));
    }
    // You — bottom-centre.
    children.add(_seat(size,
        left: size.width / 2 - 54,
        top: size.height * 0.66,
        player: you,
        isYou: true));
    return Stack(children: children);
  }

  Widget _seat(Size size,
      {required double left,
      required double top,
      Map<String, dynamic>? player,
      bool isYou = false}) {
    final bool empty = player == null;
    final String name =
        empty ? 'Empty' : (player['username'] ?? 'Player').toString();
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
    // are always visible (unless you tapped Hide).
    final bool faceDown =
        !isYou && !_isFinished && (cards.isEmpty || cards.first == null);

    return Positioned(
      left: left,
      top: top,
      child: Opacity(
        opacity: empty
            ? 0.45
            : (!connected ? 0.55 : 1.0),
        child: SizedBox(
          width: 108,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                decoration: isTurn
                    ? BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: AppTheme.gold, width: 3),
                        boxShadow: [
                          BoxShadow(
                            color: AppTheme.gold.withValues(alpha: 0.7),
                            blurRadius: 10,
                          ),
                        ],
                      )
                    : null,
                child: AvatarCircle(
                  name: name,
                  size: 46,
                  goldRing: isYou || isWinner,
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
              if (!empty) ...[
                Text(
                  player['isBot'] == true ? '🤖 Bot • 🪙 $contributed' : '🪙 $contributed',
                  style: const TextStyle(color: Colors.white70, fontSize: 11),
                ),
                _badge(
                  folded: folded,
                  seen: seen,
                  isWinner: isWinner,
                  connected: connected,
                ),
                if (isTurn)
                  const Padding(
                    padding: EdgeInsets.only(top: 2),
                    child: Text(
                      'Your turn',
                      style: TextStyle(
                        color: AppTheme.gold,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                const SizedBox(height: 4),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: List.generate(3, (i) {
                    final card = i < cards.length &&
                            cards[i] is Map<String, dynamic>
                        ? cards[i] as Map<String, dynamic>
                        : null;
                    final bool down =
                        faceDown || (isYou && _hideCards) || card == null;
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 1.5),
                      child: PlayingCard(
                        card: down ? null : card,
                        faceDown: down,
                        width: 34,
                        height: 50,
                      ),
                    );
                  }),
                ),
                if (_isFinished && handName != null && handName.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text(
                      handName,
                      style: const TextStyle(
                        color: AppTheme.gold,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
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
      label = 'Offline';
      color = Colors.grey;
    } else if (isWinner) {
      label = 'WINNER';
      color = AppTheme.gold;
    } else if (folded) {
      label = 'Packed';
      color = AppTheme.red;
    } else if (seen) {
      label = 'Seen';
      color = Colors.green;
    } else {
      label = 'Blind';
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

  /// Centre of the table: pot, chip stack, dealer button.
  Widget _buildCentre(Size size) {
    return Positioned(
      left: size.width * 0.32,
      top: size.height * 0.30,
      width: size.width * 0.36,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.black45,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppTheme.gold, width: 1.5),
            ),
            child: Text(
              'POT $_pot',
              style: const TextStyle(
                color: AppTheme.gold,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(height: 8),
          const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              PokerChip(value: 10),
              SizedBox(width: 4),
              PokerChip(value: 50),
              SizedBox(width: 4),
              PokerChip(value: 100),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            width: 30,
            height: 30,
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: const Text(
              'D',
              style: TextStyle(
                  fontWeight: FontWeight.bold, color: Colors.black),
            ),
          ),
          if (_mp != null && !_mp!.usingSocket)
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text(
                'Polling…',
                style: TextStyle(color: Colors.white54, fontSize: 11),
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
            _isActive
                ? (_isMyTurn
                    ? '⏱ Your turn — $_secondsLeft s'
                    : '⏱ $_secondsLeft s')
                : _isWaiting
                    ? '⏱ Waiting for players…'
                    : '⏱ Hand finished',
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
            const Text(
              'Waiting for players…',
              style: TextStyle(
                color: AppTheme.gold,
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              names.isEmpty ? 'You are alone in this room.' : 'In room: $names',
              style: const TextStyle(color: Colors.white, fontSize: 13),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 4),
            const Text(
              'The hand starts shortly after a 2nd player joins (brief wait so more players can sit down). If nobody comes, 2 bots join after 10s.',
              style: TextStyle(color: Colors.white70, fontSize: 12),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: 140,
              child: GoldButton(
                label: 'Leave',
                secondary: true,
                onPressed: _busy ? null : _leaveToLobby,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionBar() {
    final bool showBar = _isActive && !_youFolded && _isMyTurn;
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 16),
        decoration: const BoxDecoration(
          color: Color(0xFF10182E),
          border: Border(top: BorderSide(color: Colors.white12)),
        ),
        child: showBar
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: GoldButton(
                          label: 'Chaal $_chaal',
                          onPressed: _busy ? null : () => _doAction('chaal'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: GoldButton(
                          label: 'Pack',
                          secondary: true,
                          onPressed: _busy ? null : () => _doAction('pack'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: GoldButton(
                          label: 'Show',
                          onPressed: _busy ? null : () => _doAction('show'),
                        ),
                      ),
                    ],
                  ),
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
                          ? (_hideCards ? '👁 See Cards' : '🙈 Hide Cards')
                          : '👁 See Cards (2× chaal)',
                      style: const TextStyle(color: AppTheme.gold),
                    ),
                  ),
                ],
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _isFinished
                        ? 'Hand finished'
                        : _isWaiting
                            ? 'Waiting for players…'
                            : _youFolded
                                ? 'You packed — waiting for the hand to finish'
                                : _isActive
                                    ? 'Waiting for your turn…'
                                    : 'Waiting…',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white60),
                  ),
                  if (_isActive && !_youFolded && !_isMyTurn) ...[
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
                            ? (_hideCards ? '👁 See Cards' : '🙈 Hide Cards')
                            : '👁 See Cards (2× chaal)',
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
      child: Container(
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
              Text(
                youWon ? 'You won $payout!' : '$winnerText won',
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
              Text('Pot: $pot    Fee: $fee    Payout: $payout',
                  style: const TextStyle(color: Colors.white70)),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: GoldButton(
                      label: 'New Hand',
                      onPressed: _busy ? null : _newHand,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: GoldButton(
                      label: 'Lobby',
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
    );
  }
}
