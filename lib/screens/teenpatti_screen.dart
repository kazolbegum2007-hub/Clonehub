import 'dart:async';

import 'package:flutter/material.dart';

import '../api.dart';
import '../i18n.dart';
import '../theme.dart';
import '../widgets.dart';
import 'wallet_screen.dart';

/// Teen Patti table screen — v2 cyan/blue oval felt over the
/// casino-hall background, dealer figure, gold INVITE seats, silver
/// PACK/SHOW + CHAAL action bar. Talks to the Node.js backend via
/// [ApiClient]. Bot logic unchanged.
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
        title: Text('${tr('teen_patti')} — Level ${fmtNum(widget.level)}'),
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
      body: game == null
          ? const Center(child: CircularProgressIndicator())
          : CasinoBackground(
              child: Stack(
                children: [
                  _buildTable(size),
                  _buildTopRow(),
                  _buildDealer(size),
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
            ),
    );
  }

  void _comingSoon(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  /// Top row of the felt: Buy pill (opens Wallet — coins come only
  /// from a dealer, never free) + camera / gear / chat. Camera and
  /// chat are coming-soon toasts only; gear opens the table-info popup.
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
                  onTap: () => TableInfoPopup.show(
                    context,
                    boot: _boot,
                    chaal: _chaal,
                    pot: _pot,
                    seated: _players.length,
                  ),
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

  /// Drawn dealer figure at the top centre of the felt.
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

  int get _boot {
    final b = game?['boot'] ?? game?['minBet'] ?? _chaal;
    return b is int ? b : int.tryParse(b.toString()) ?? _chaal;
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
        _seat(size, left: size.width * 0.05, top: size.height * 0.21,
            player: byName('Rahim')),
        // Empty seat — top-centre-left (below the dealer)
        _seat(size, left: size.width * 0.30, top: size.height * 0.185,
            player: null),
        // Empty seat — top-centre-right
        _seat(size, left: size.width * 0.58, top: size.height * 0.185,
            player: null),
        // Karim — top-right
        _seat(size, left: size.width * 0.78, top: size.height * 0.21,
            player: byName('Karim')),
        // Salma — mid-right
        _seat(size, left: size.width * 0.80, top: size.height * 0.40,
            player: byName('Salma')),
        // You — bottom-centre
        _seat(size, left: size.width * 0.41, top: size.height * 0.64,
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
        opacity: empty ? 1.0 : (folded ? 0.6 : 1.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (empty)
              const InviteSeat()
            else ...[
              AvatarCircle(
                name: name,
                size: isYou ? 50 : 46,
                goldRing: isYou || isWinner,
                purpleRing: true,
              ),
              const SizedBox(height: 2),
              Text(
                name,
                style: TextStyle(
                  color: isYou ? AppTheme.gold : Colors.white,
                  fontWeight: isYou ? FontWeight.bold : FontWeight.w500,
                  fontSize: 12,
                ),
              ),
            ],
            if (!empty) ...[
              Text(
                '🪙 ${fmtNum(coins)}',
                style: const TextStyle(color: Colors.white70, fontSize: 11),
              ),
              _badge(folded: folded, seen: seen, isWinner: isWinner),
              const SizedBox(height: 4),
              Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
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
                              width: isYou ? 40 : 34,
                              height: isYou ? 58 : 50,
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                  // Orange SEE ribbon on the hero's hidden (blind) cards.
                  if (isYou &&
                      !_seeCards &&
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
            tr('turn_seconds', {'s': fmtNum(_secondsLeft)}),
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
          const SizedBox(height: 3),
          LinearProgressIndicator(
            value: _secondsLeft / 15,
            backgroundColor: Colors.white24,
            valueColor:
                const AlwaysStoppedAnimation<Color>(AppTheme.gold),
            minHeight: 4,
          ),
        ],
      ),
    );
  }

  /// Silver PACK / SHOW + dark-teal CHAAL cluster (no raise — the bot
  /// table has no raise action). Same actions as before: chaal, pack,
  /// show, see/hide.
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
          color: AppTheme.cardBg,
          border: Border(top: BorderSide(color: AppTheme.goldDark)),
        ),
        child: showBar
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: SilverButton(
                          label: '✕ ${tr('pack')}',
                          tone: SilverTone.red,
                          onPressed: busy ? null : () => _doAction('pack'),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        flex: 2,
                        child: SilverButton(
                          label: '✓ ${tr('show')}',
                          tone: SilverTone.green,
                          onPressed: busy ? null : () => _doAction('show'),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        flex: 5,
                        child: ChaalCluster(
                          label: tr('chaal',
                              {'n': '৳${fmtNum(_chaal)}'}),
                          onChaal: busy ? null : () => _doAction('chaal'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: () => setState(() => _seeCards = !_seeCards),
                    child: Text(
                      _seeCards ? tr('hide_cards') : tr('see_cards_seen'),
                      style: const TextStyle(color: AppTheme.gold),
                    ),
                  ),
                ],
              )
            : Text(
                _isFinished
                    ? tr('hand_finished')
                    : _youFolded
                        ? tr('you_packed')
                        : tr('waiting'),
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
                youWon
                    ? tr('you_won', {'n': fmtNum(payout)})
                    : tr('won', {'name': winnerText}),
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
                      onPressed: busy ? null : _startHand,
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
    );
  }
}
