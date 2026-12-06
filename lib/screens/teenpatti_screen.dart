import 'dart:async';

import 'package:flutter/material.dart';

import '../api.dart';
import '../theme.dart';
import '../widgets.dart';

/// Teen Patti table screen — green felt oval table, 6 seats, centre pot,
/// bottom action bar. Talks to the Node.js backend via [ApiClient].
class TeenPattiScreen extends StatefulWidget {
  final int level;

  const TeenPattiScreen({required this.level, super.key});

  @override
  State<TeenPattiScreen> createState() => _TeenPattiScreenState();
}

class _TeenPattiScreenState extends State<TeenPattiScreen> {
  Map<String, dynamic>? game;
  Map<String, dynamic>? balance;
  bool busy = false;
  bool _dealt = false;
  bool _seeCards = true;
  int _secondsLeft = 15;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _startHand();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startTimer() {
    _timer?.cancel();
    setState(() => _secondsLeft = 15);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      setState(() {
        _secondsLeft = _secondsLeft > 0 ? _secondsLeft - 1 : 15;
      });
    });
  }

  Future<void> _startHand() async {
    setState(() {
      busy = true;
      _dealt = false;
    });
    try {
      final res = await ApiClient.instance.tpStart(widget.level);
      _applyResponse(res);
      await _refreshBalance();
      // Deal animation: cards fade/slide in shortly after the hand loads.
      await Future.delayed(const Duration(milliseconds: 120));
      if (mounted) setState(() => _dealt = true);
      _startTimer();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _refreshBalance() async {
    try {
      final w = await ApiClient.instance.wallet();
      if (mounted) setState(() => balance = w);
    } catch (_) {
      // Balance is display-only; a failed refresh must not break the hand.
    }
  }

  /// Accepts either {"game": {...}, "balance": {...}} or the game map itself.
  void _applyResponse(Map<String, dynamic> res) {
    final g = res['game'];
    setState(() {
      game = g is Map<String, dynamic>
          ? g
          : (g is Map ? Map<String, dynamic>.from(g) : res);
      final b = res['balance'] ?? res['wallet'];
      if (b is Map<String, dynamic>) balance = b;
      if (b is Map) balance = Map<String, dynamic>.from(b);
    });
  }

  Future<void> _doAction(String action) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final res = await ApiClient.instance.tpAction(action);
      _applyResponse(res);
      await _refreshBalance();
      if (game?['status'] == 'finished') _timer?.cancel();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  // ---------- derived game data ----------

  List<Map<String, dynamic>> get _players {
    final raw = game?['players'];
    if (raw is! List) return [];
    return raw
        .whereType<Map>()
        .map((p) => Map<String, dynamic>.from(p))
        .toList();
  }

  Map<String, dynamic>? get _you {
    for (final p in _players) {
      final name = (p['name'] ?? '').toString().toLowerCase();
      if (p['isYou'] == true || name == 'you' || name == 'আপনি') return p;
    }
    return _players.isNotEmpty ? _players.first : null;
  }

  bool get _isFinished => game?['status'] == 'finished' || game?['result'] != null;

  bool get _youFolded =>
      _you?['folded'] == true || _you?['status'] == 'packed';

  int get _chaal {
    final c = game?['chaal'] ?? game?['currentBet'] ?? game?['minBet'] ?? 10;
    return c is int ? c : int.tryParse(c.toString()) ?? 10;
  }

  int get _pot {
    final p = game?['pot'] ?? 0;
    return p is int ? p : int.tryParse(p.toString()) ?? 0;
  }

  int get _walletTransferable {
    final t = balance?['transferable'] ?? 0;
    return t is int ? t : int.tryParse(t.toString()) ?? 0;
  }

  List<dynamic> _cardsOf(Map<String, dynamic> player) {
    final c = player['cards'];
    if (c is List) return c;
    return const [];
  }

  // ---------- build ----------

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    return Scaffold(
      backgroundColor: AppTheme.bg,
      appBar: AppBar(
        backgroundColor: const Color(0xFF10071F),
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text('Teen Patti · Level ${widget.level}'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(child: CoinPill(amount: _walletTransferable)),
          ),
        ],
      ),
      body: game == null
          ? const Center(child: CircularProgressIndicator())
          : Stack(
              children: [
                _buildTable(size),
                _buildSeats(size),
                _buildCentre(size),
                _buildTimerBar(),
                if (busy)
                  const Positioned(
                    top: 8,
                    right: 16,
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                if (_isFinished) _buildWinnerOverlay(),
                _buildActionBar(),
              ],
            ),
    );
  }

  /// Elite Purple oval table inspired by the selected Design 6 reference.
  Widget _buildTable(Size size) {
    return Positioned.fill(
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0, -0.25),
            radius: 1.15,
            colors: [Color(0xFF281044), Color(0xFF10071F), Color(0xFF080510)],
          ),
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(size.width * 0.025, size.height * 0.055,
              size.width * 0.025, size.height * 0.145),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: const BorderRadius.all(Radius.elliptical(240, 170)),
              gradient: const LinearGradient(
                colors: [Color(0xFF321052), Color(0xFF1B0B31), Color(0xFF120820)],
                begin: Alignment.topLeft, end: Alignment.bottomRight,
              ),
              border: Border.all(color: const Color(0xFFB84CFF), width: 2.2),
              boxShadow: const [
                BoxShadow(color: Color(0xAA9B35FF), blurRadius: 24, spreadRadius: 2),
                BoxShadow(color: Colors.black87, blurRadius: 22, offset: Offset(0, 10)),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: const BorderRadius.all(Radius.elliptical(225, 155)),
                  gradient: const RadialGradient(
                    center: Alignment.center, radius: 0.95,
                    colors: [Color(0xFF351451), Color(0xFF210D38), Color(0xFF170925)],
                  ),
                  border: Border.all(color: const Color(0x66E1A7FF), width: 1),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSeats(Size size) {
    final players = _players;
    Map<String, dynamic>? byName(String name) {
      for (final p in players) {
        if ((p['name'] ?? '').toString().toLowerCase() == name.toLowerCase()) {
          return p;
        }
      }
      return null;
    }

    return Stack(
      children: [
        // Rahim — top-left
        _seat(size, left: size.width * 0.05, top: size.height * 0.10,
            player: byName('Rahim')),
        // Decorative empty seat — top-centre-left
        _seat(size, left: size.width * 0.30, top: size.height * 0.045,
            player: null),
        // Decorative empty seat — top-centre-right
        _seat(size, left: size.width * 0.58, top: size.height * 0.045,
            player: null),
        // Karim — top-right
        _seat(size, left: size.width * 0.78, top: size.height * 0.10,
            player: byName('Karim')),
        // Salma — mid-right
        _seat(size, left: size.width * 0.80, top: size.height * 0.38,
            player: byName('Salma')),
        // You — bottom-centre
        _seat(size, left: size.width * 0.41, top: size.height * 0.66,
            player: _you, isYou: true),
      ],
    );
  }

  Widget _seat(Size size,
      {required double left,
      required double top,
      Map<String, dynamic>? player,
      bool isYou = false}) {
    final bool empty = player == null;
    final String name = empty ? 'Empty' : (player['name'] ?? 'Player').toString();
    final bool folded =
        player?['folded'] == true || player?['status'] == 'packed';
    final bool isWinner = _isFinished &&
        (game?['result']?['winnerNames'] is List
            ? (game!['result']['winnerNames'] as List)
                .map((e) => e.toString().toLowerCase())
                .contains(name.toLowerCase())
            : (game?['result']?['winner'] ?? '').toString().toLowerCase() ==
                name.toLowerCase());
    final String? handName = player?['handName']?.toString();
    final bool seen = player?['seen'] == true;
    final int coins = player?['coins'] is int
        ? player!['coins'] as int
        : int.tryParse((player?['coins'] ?? player?['bet'] ?? 0).toString()) ??
            0;
    final bool faceDown = !isYou && !_isFinished;
    final cards = _cardsOf(player ?? {});

    return Positioned(
      left: left,
      top: top,
      child: Opacity(
        opacity: empty ? 0.45 : 1.0,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AvatarCircle(
              name: name,
              size: 46,
              goldRing: isYou || isWinner,
            ),
            const SizedBox(height: 2),
            Text(
              name,
              style: TextStyle(
                color: isYou ? const Color(0xFFFFD66B) : Colors.white,
                fontWeight: isYou ? FontWeight.bold : FontWeight.w500,
                fontSize: 12,
              ),
            ),
            if (!empty) ...[
              Text(
                '🪙 $coins',
                style: const TextStyle(color: Colors.white70, fontSize: 11),
              ),
              _badge(folded: folded, seen: seen, isWinner: isWinner),
              const SizedBox(height: 4),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: List.generate(3, (i) {
                  final card =
                      i < cards.length && cards[i] is Map<String, dynamic>
                          ? cards[i] as Map<String, dynamic>
                          : null;
                  final bool showFaceDown =
                      faceDown && !(_seeCards && isYou) && card != null;
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 1.5),
                    child: AnimatedOpacity(
                      opacity: _dealt ? 1.0 : 0.0,
                      duration: const Duration(milliseconds: 300),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 300),
                        transform: Matrix4.translationValues(
                            0, _dealt ? 0 : 10, 0),
                        child: PlayingCard(
                          card: showFaceDown ? null : card,
                          faceDown: showFaceDown || card == null,
                          width: 34,
                          height: 50,
                        ),
                      ),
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
    );
  }

  Widget _badge(
      {required bool folded, required bool seen, required bool isWinner}) {
    String label;
    Color color;
    if (isWinner) {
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
            '⏱ $_secondsLeft s',
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
          const SizedBox(height: 3),
          LinearProgressIndicator(
            value: _secondsLeft / 15,
            backgroundColor: const Color(0x553B2056),
            valueColor:
                const AlwaysStoppedAnimation<Color>(Color(0xFFD77BFF)),
            minHeight: 4,
          ),
        ],
      ),
    );
  }

  Widget _buildActionBar() {
    final bool showBar =
        !_isFinished && game?['status'] == 'active' && !_youFolded;
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 16),
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF211033), Color(0xFF10071F)],
            begin: Alignment.topCenter, end: Alignment.bottomCenter,
          ),
          border: Border(top: BorderSide(color: Color(0xFF8F36C9), width: 1.2)),
          boxShadow: [BoxShadow(color: Colors.black54, blurRadius: 18, offset: Offset(0, -5))],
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
                          onPressed: busy ? null : () => _doAction('chaal'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: GoldButton(
                          label: 'Pack',
                          secondary: true,
                          onPressed: busy ? null : () => _doAction('pack'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: GoldButton(
                          label: 'Show',
                          onPressed: busy ? null : () => _doAction('show'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: () => setState(() => _seeCards = !_seeCards),
                    child: Text(
                      _seeCards ? '🙈 Hide Cards' : '👁 See Cards',
                      style: const TextStyle(color: AppTheme.gold),
                    ),
                  ),
                ],
              )
            : Text(
                _isFinished
                    ? 'Hand finished'
                    : _youFolded
                        ? 'You packed — waiting for the hand to finish'
                        : 'Waiting…',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white60),
              ),
      ),
    );
  }

  Widget _buildWinnerOverlay() {
    final result = game?['result'];
    final Map<String, dynamic> res =
        result is Map<String, dynamic> ? result : {};
    final List winners = res['winnerNames'] is List
        ? res['winnerNames'] as List
        : (res['winner'] != null ? [res['winner']] : const []);
    // Server sends hands as a LIST [{name, handName, cards}]; accept a Map too.
    final List<String> handLines = <String>[];
    if (res['hands'] is List) {
      for (final h in res['hands'] as List) {
        if (h is Map) handLines.add('${h['name']}: ${h['handName']}');
      }
    } else if (res['hands'] is Map) {
      (res['hands'] as Map).forEach((k, v) => handLines.add('$k: $v'));
    }
    final int pot = res['pot'] is int
        ? res['pot'] as int
        : _pot;
    final int fee = res['fee'] is int
        ? res['fee'] as int
        : int.tryParse((res['fee'] ?? 0).toString()) ?? 0;
    final int payout = res['payout'] is int
        ? res['payout'] as int
        : int.tryParse((res['payout'] ?? res['win'] ?? 0).toString()) ?? 0;
    final bool youWon = winners
        .map((e) => e.toString().toLowerCase())
        .contains('you');
    final String winnerText =
        winners.isEmpty ? '—' : winners.map((e) => e.toString()).join(', ');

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
                      onPressed: busy ? null : _startHand,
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
