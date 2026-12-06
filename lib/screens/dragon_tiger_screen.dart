import 'dart:async';

import 'package:flutter/material.dart';

import '../api.dart';
import '../i18n.dart';
import '../mp_socket.dart';
import '../theme.dart';
import '../widgets.dart';

/// Dragon vs Tiger — LIVE shared table (not solo instant bet).
///
/// On open: `dtLiveJoin`. The table is polled every 2 s via `dtLive()`
/// AND listened to via socket `dt_state` ([LiveTableSocket]); polling
/// is the fallback if the socket never connects. One round runs for
/// everyone: betting window → dealing → result. If you open mid-round
/// you are a waiting spectator until the next betting window — you do
/// NOT interrupt the round. Bets are disabled outside the betting
/// phase. Leave calls `dtLiveLeave` and pops.
class DragonTigerScreen extends StatefulWidget {
  const DragonTigerScreen({super.key});

  @override
  State<DragonTigerScreen> createState() => _DragonTigerScreenState();
}

class _DragonTigerScreenState extends State<DragonTigerScreen> {
  Map<String, dynamic>? _live;
  Map<String, dynamic>? _balance;
  String? _choice; // 'dragon' | 'tiger' | 'tie'
  int _chipAmount = 50;
  bool _busy = false;
  bool _joining = true;
  bool _left = false;
  String? _error;

  /// My bet for the current round (choice + amount), cleared on a new round.
  String? _myBetChoice;
  int? _myBetAmount;
  int? _myPayout;
  String? _lastRoundId;
  int _endsAtMs = 0;
  int _secondsLeft = 0;

  /// Local road history (most recent first) — used only if the server
  /// does not send `history` in the live state.
  final List<String> _localHistory = [];

  Timer? _pollTimer;
  Timer? _clockTimer;
  LiveTableSocket? _socket;
  StreamSubscription<Map<String, dynamic>>? _socketSub;

  @override
  void initState() {
    super.initState();
    _join();
    _pollTimer =
        Timer.periodic(const Duration(seconds: 2), (_) => _refresh());
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _endsAtMs == 0) return;
      final left =
          ((_endsAtMs - DateTime.now().millisecondsSinceEpoch) / 1000).ceil();
      final clamped = left < 0 ? 0 : left;
      if (clamped != _secondsLeft) setState(() => _secondsLeft = clamped);
    });
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _clockTimer?.cancel();
    _socketSub?.cancel();
    _socket?.dispose();
    _leaveBestEffort();
    super.dispose();
  }

  void _leaveBestEffort() {
    if (_left) return;
    _left = true;
    ApiClient.instance.dtLiveLeave().catchError((_) => <String, dynamic>{});
  }

  Future<void> _join() async {
    try {
      await ApiClient.instance.dtLiveJoin();
    } catch (_) {
      // Join is best-effort: the table state is still readable via poll.
    }
    _socket = LiveTableSocket(events: const ['dt_state']);
    _socketSub = _socket!.states.listen((evt) {
      final data = evt['data'];
      if (data is Map<String, dynamic>) _applyLive(data);
      if (data is Map) _applyLive(Map<String, dynamic>.from(data));
    });
    _socket!.connect();
    await _refresh();
    await _refreshBalance();
    if (mounted) setState(() => _joining = false);
  }

  Future<void> _refresh() async {
    try {
      final data = await ApiClient.instance.dtLive();
      if (mounted) _applyLive(data);
    } catch (_) {
      // Poll failures are silent; the next tick retries.
    }
  }

  Future<void> _refreshBalance() async {
    try {
      final w = await ApiClient.instance.wallet();
      if (mounted) setState(() => _balance = w);
    } catch (_) {}
  }

  void _applyLive(Map<String, dynamic> data) {
    // Server may wrap the table in `table` / `live` / `state`.
    Map<String, dynamic> table = data;
    for (final key in ['table', 'live', 'state', 'game']) {
      final inner = data[key];
      if (inner is Map<String, dynamic>) {
        table = inner;
        break;
      }
      if (inner is Map) {
        table = Map<String, dynamic>.from(inner);
        break;
      }
    }
    if (!mounted) return;
    setState(() {
      final roundId =
          (table['roundId'] ?? table['round'] ?? table['id'])?.toString();
      if (roundId != null && roundId != _lastRoundId) {
        _lastRoundId = roundId;
        _myBetChoice = null;
        _myBetAmount = null;
        _myPayout = null;
      }
      // Track the round result in local history if server sends none.
      final result = (table['result'] ?? table['winner'])?.toString();
      if (result != null &&
          _phaseOf(table) == 'result' &&
          (_localHistory.isEmpty ||
              _localHistory.first != _historyCode(result))) {
        _localHistory.insert(0, _historyCode(result));
        if (_localHistory.length > 20) {
          _localHistory.removeRange(20, _localHistory.length);
        }
      }
      _live = table;
      // The server echoes my bet back as table.myBet (choice, amount,
      // round, payout once the round resolves) — sync from it so the
      // result banner shows the real payout, not a local guess.
      final myBet = table['myBet'];
      if (myBet is Map) {
        final c = myBet['choice']?.toString();
        if (c != null && c.isNotEmpty) _myBetChoice = c;
        if (myBet['amount'] != null) _myBetAmount = _intOf(myBet['amount']);
        if (myBet['payout'] != null) _myPayout = _intOf(myBet['payout']);
      }
      _endsAtMs = _endsMsOf(table);
      if (_endsAtMs > 0) {
        _secondsLeft =
            ((_endsAtMs - DateTime.now().millisecondsSinceEpoch) / 1000)
                .ceil()
                .clamp(0, 999);
      } else {
        _secondsLeft =
            (table['secondsLeft'] ?? table['countdown'] ?? 0) is int
                ? (table['secondsLeft'] ?? table['countdown'] ?? 0) as int
                : int.tryParse(
                        (table['secondsLeft'] ?? table['countdown'] ?? 0)
                            .toString()) ??
                    0;
      }
    });
  }

  int _endsMsOf(Map<String, dynamic> t) {
    for (final key in ['endsAt', 'phaseEndsAt', 'roundEndsAt', 'betEndsAt']) {
      final v = t[key];
      if (v is num) return v.toInt();
      final parsed = int.tryParse(v.toString());
      if (parsed != null && parsed > 1000000000) return parsed;
    }
    return 0;
  }

  String _phaseOf(Map<String, dynamic> t) {
    final raw = (t['phase'] ?? t['status'] ?? 'betting').toString().toLowerCase();
    if (raw.contains('bet')) return 'betting';
    if (raw.contains('deal')) return 'dealing';
    if (raw.contains('result') || raw.contains('finish')) return 'result';
    return 'waiting';
  }

  String _historyCode(String result) {
    final r = result.toLowerCase();
    if (r.contains('dragon') || r == 'd') return 'D';
    if (r.contains('tiger') || r == 't') return 'T';
    return 'Tie';
  }

  int _intOf(dynamic v, [int fallback = 0]) {
    if (v is int) return v;
    if (v is num) return v.toInt();
    return int.tryParse(v.toString()) ?? fallback;
  }

  // ---------- derived live data ----------

  String get _phase => _live == null ? 'waiting' : _phaseOf(_live!);

  bool get _bettingOpen => _phase == 'betting';

  /// Mid-round with no bet placed this round = waiting spectator.
  bool get _waitingSpectator =>
      !_bettingOpen && _phase != 'result' && _myBetChoice == null;

  bool get _hasBet => _myBetChoice != null;

  String get _tableId {
    final id = _live?['tableId'] ?? _live?['table'] ?? _live?['id'];
    return id?.toString() ?? 'DT-1';
  }

  String get _roundLabel {
    final r = _live?['roundId'] ?? _live?['round'] ?? _live?['roundNumber'];
    if (r == null) return '';
    return ' · ${tr('round', {'n': fmtNum(_intOf(r))})}';
  }

  String get _phaseLabel {
    switch (_phase) {
      case 'betting':
        return tr('phase_betting');
      case 'dealing':
        return tr('phase_dealing');
      case 'result':
        return tr('phase_result');
      default:
        return tr('phase_waiting');
    }
  }

  List<String> get _history {
    final raw = _live?['history'];
    if (raw is List && raw.isNotEmpty) {
      return raw
          .map((e) {
            if (e is Map) {
              return _historyCode(
                  (e['result'] ?? e['winner'] ?? e['code'] ?? '').toString());
            }
            return _historyCode(e.toString());
          })
          .take(20)
          .toList();
    }
    return List<String>.from(_localHistory);
  }

  Map<String, int> get _stats {
    final s = _live?['stats'];
    if (s is Map) {
      return {
        'dragon': _intOf(s['dragon']),
        'tiger': _intOf(s['tiger']),
        'tie': _intOf(s['tie']),
      };
    }
    var d = 0, t = 0, tie = 0;
    for (final h in _history) {
      if (h == 'D') d++;
      if (h == 'T') t++;
      if (h == 'Tie') tie++;
    }
    return {'dragon': d, 'tiger': t, 'tie': tie};
  }

  Map<String, int> get _botBets {
    final b = _live?['botBets'] ?? _live?['bets'] ?? _live?['betCounts'];
    if (b is Map) {
      return {
        'dragon': _intOf(b['dragon']),
        'tiger': _intOf(b['tiger']),
        'tie': _intOf(b['tie']),
      };
    }
    return {'dragon': 0, 'tiger': 0, 'tie': 0};
  }

  Map<String, dynamic>? _cardOf(String key) {
    final c = _live?[key];
    return c is Map<String, dynamic>
        ? c
        : (c is Map ? Map<String, dynamic>.from(c) : null);
  }

  int get _transferable {
    final t = _balance?['transferable'] ?? 0;
    return t is int ? t : int.tryParse(t.toString()) ?? 0;
  }

  /// Winning side of the finished round: 'dragon' | 'tiger' | 'tie'.
  String? get _resultCode {
    if (_phase != 'result') return null;
    final result =
        (_live?['result'] ?? _live?['winner'] ?? '').toString().toLowerCase();
    if (result.contains('dragon')) return 'dragon';
    if (result.contains('tiger')) return 'tiger';
    if (result.contains('tie')) return 'tie';
    return null;
  }

  void _showError(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _placeBet() async {
    if (!_bettingOpen) {
      _showError(tr('betting_closed'));
      return;
    }
    if (_choice == null) {
      _showError(tr('choose_side'));
      return;
    }
    if (_chipAmount < 1) {
      _showError(tr('bet_too_small'));
      return;
    }
    if (_chipAmount > _transferable) {
      _showError(tr('insufficient', {'n': fmtNum(_transferable)}));
      return;
    }
    setState(() => _busy = true);
    try {
      final res =
          await ApiClient.instance.dtLiveBet(_choice!, _chipAmount);
      if (!mounted) return;
      setState(() {
        _myBetChoice = _choice;
        _myBetAmount = _chipAmount;
        final payout = res['payout'];
        if (payout != null) _myPayout = _intOf(payout);
      });
      _showError(tr('bet_placed',
          {'choice': _choice!, 'n': fmtNum(_chipAmount)}));
      await _refreshBalance();
      await _refresh();
    } catch (e) {
      _showError(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _leave() async {
    _leaveBestEffort();
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        await _leave();
      },
      child: Scaffold(
        backgroundColor: const Color(0xFF0B0614),
        appBar: AppBar(
          backgroundColor: const Color(0xFF10071F),
          foregroundColor: Colors.white,
          elevation: 0,
          title: Text(tr('dragon_tiger')),
          actions: [
            const Padding(
              padding: EdgeInsets.only(right: 8),
              child: Center(child: LangToggle()),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Center(child: CoinPill(amount: _transferable)),
            ),
          ],
        ),
        body: _joining
            ? const Center(child: CircularProgressIndicator())
            : _error != null && _live == null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(_error!,
                          style: const TextStyle(color: AppTheme.cream)),
                    ),
                  )
                : DecoratedBox(
                    decoration: const BoxDecoration(
                      gradient: RadialGradient(
                        center: Alignment(0, -0.45), radius: 1.2,
                        colors: [Color(0xFF291044), Color(0xFF10071F), Color(0xFF080510)],
                      ),
                    ),
                    child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(14, 14, 14, 22),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildPhaseBar(),
                        const SizedBox(height: 12),
                        _buildHistoryStrip(),
                        const SizedBox(height: 6),
                        _buildStatsRow(),
                        const SizedBox(height: 16),
                        _buildBoard(),
                        const SizedBox(height: 16),
                        if (_phase == 'result' && _live != null)
                          _buildResultBanner(),
                        if (_waitingSpectator) _buildWaitingBanner(),
                        if (_hasBet && _phase != 'result')
                          _buildMyBetBanner(),
                        const SizedBox(height: 16),
                        _buildChipPicker(),
                        const SizedBox(height: 12),
                        Text(
                          '${tr('bet', {'n': fmtNum(_chipAmount)})}    ${tr('transferable')}: ${fmtNum(_transferable)}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              color: Colors.white70, fontSize: 14),
                        ),
                        const SizedBox(height: 16),
                        GoldButton(
                          label: _busy
                              ? tr('dealing')
                              : tr('bet_deal',
                                  {'n': fmtNum(_chipAmount)}),
                          onPressed:
                              (_busy || !_bettingOpen) ? null : _placeBet,
                        ),
                        if (!_bettingOpen) ...[
                          const SizedBox(height: 8),
                          Text(
                            tr('betting_closed'),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                                color: AppTheme.muted, fontSize: 13),
                          ),
                        ],
                        const SizedBox(height: 12),
                        GoldButton(
                          label: tr('leave'),
                          secondary: true,
                          onPressed: _leave,
                        ),
                      ],
                    ),
                    ),
                  ),
      ),
    );
  }

  Widget _buildPhaseBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFF32164B), Color(0xFF1A0D2B)]),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF9B4DCE), width: 1.1),
        boxShadow: const [BoxShadow(color: Color(0x553F1760), blurRadius: 14, offset: Offset(0, 5))],
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '${tr('table', {'id': _tableId})}$_roundLabel',
              style: const TextStyle(
                  color: AppTheme.cream, fontWeight: FontWeight.bold),
            ),
          ),
          Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: _bettingOpen ? Colors.green.shade800 : Colors.black45,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              '$_phaseLabel · ${fmtNum(_secondsLeft)}s',
              style: const TextStyle(
                  color: Colors.white, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHistoryStrip() {
    final history = _history;
    if (history.isEmpty) {
      return Text(
        tr('history'),
        textAlign: TextAlign.center,
        style: const TextStyle(color: Colors.white54, fontSize: 13),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          tr('road', {'n': fmtNum(history.length)}),
          style: const TextStyle(color: AppTheme.muted, fontSize: 12),
        ),
        const SizedBox(height: 6),
        // 2-row x 10-column road grid (newest first), not a strip.
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 10,
            mainAxisSpacing: 5,
            crossAxisSpacing: 5,
          ),
          itemCount: history.length > 20 ? 20 : history.length,
          itemBuilder: (context, i) {
            final h = history[i];
            final Color c = h == 'D'
                ? AppTheme.red
                : h == 'T'
                    ? AppTheme.blue
                    : Colors.green;
            return Container(
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: c,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: Colors.white30),
              ),
              child: Text(
                h,
                style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 12),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildStatsRow() {
    final stats = _stats;
    final bets = _botBets;
    return Column(
      children: [
        Text(
          tr('wins', {
            'd': fmtNum(stats['dragon']!),
            't': fmtNum(stats['tiger']!),
            'tie': fmtNum(stats['tie']!),
          }),
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white70, fontSize: 13),
        ),
        if (bets['dragon']! + bets['tiger']! + bets['tie']! > 0) ...[
          const SizedBox(height: 4),
          Text(
            tr('bot_bets', {
              'd': fmtNum(bets['dragon']!),
              't': fmtNum(bets['tiger']!),
              'tie': fmtNum(bets['tie']!),
            }),
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppTheme.muted, fontSize: 12),
          ),
        ],
      ],
    );
  }

  Widget _buildBoard() {
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 14, 10, 12),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft, end: Alignment.bottomRight,
          colors: [Color(0xFF32134B), Color(0xFF160A25), Color(0xFF0D0717)],
        ),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: const Color(0xFFB84CFF), width: 1.7),
        boxShadow: const [
          BoxShadow(color: Color(0x663F1760), blurRadius: 22, spreadRadius: 1),
          BoxShadow(color: Colors.black54, blurRadius: 16, offset: Offset(0, 8)),
        ],
      ),
      child: Column(
        children: [
          const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.auto_awesome, color: Color(0xFFE9B8FF), size: 15),
              SizedBox(width: 7),
              Text('ELITE PURPLE ARENA',
                style: TextStyle(color: Color(0xFFE9B8FF), fontSize: 11,
                  fontWeight: FontWeight.w800, letterSpacing: 2.0)),
              SizedBox(width: 7),
              Icon(Icons.auto_awesome, color: Color(0xFFE9B8FF), size: 15),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              gradient: const RadialGradient(
                colors: [Color(0xFF3A1854), Color(0xFF211033), Color(0xFF160A25)],
              ),
              border: Border.all(color: const Color(0x66E1A7FF)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: _sidePanel(isDragon: true)),
                const SizedBox(width: 6),
                _tieBox(),
                const SizedBox(width: 6),
                Expanded(child: _sidePanel(isDragon: false)),
              ],
            ),
          ),
          const SizedBox(height: 10),
          const Text('DRAGON  •  TIE  •  TIGER',
            style: TextStyle(color: Colors.white54, fontSize: 10,
              letterSpacing: 1.6, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }

  Widget _sidePanel({required bool isDragon}) {
    final String key = isDragon ? 'dragon' : 'tiger';
    final bool selected = _choice == key;
    final Map<String, dynamic>? card =
        _cardOf(isDragon ? 'dragonCard' : 'tigerCard') ??
            _cardOf(key);
    final bool revealed = _phase == 'result' && card != null;
    // Winning side glows gold on result.
    final bool isWinner = _resultCode == key;
    return GestureDetector(
      onTap: _bettingOpen ? () => setState(() => _choice = key) : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 400),
        height: 230,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: isDragon
                ? [const Color(0xFF69259A), const Color(0xFF32104F)]
                : [const Color(0xFF351B75), const Color(0xFF17103F)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isWinner
                ? AppTheme.gold
                : selected
                    ? AppTheme.gold
                    : Colors.white24,
            width: isWinner || selected ? 3 : 1,
          ),
          boxShadow: isWinner
              ? [
                  BoxShadow(
                    color: AppTheme.gold.withValues(alpha: 0.8),
                    blurRadius: 16,
                    spreadRadius: 2,
                  ),
                ]
              : selected
                  ? [
                      BoxShadow(
                          color: AppTheme.gold.withValues(alpha: 0.5),
                          blurRadius: 12,
                          spreadRadius: 1)
                    ]
                  : null,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(isDragon ? '🐉' : '🐯', style: const TextStyle(fontSize: 44)),
            const SizedBox(height: 6),
            Text(
              isDragon ? tr('dragon') : tr('tiger'),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.5,
              ),
            ),
            const SizedBox(height: 4),
            Text(tr('one_to_one'),
                style: const TextStyle(color: Colors.white70, fontSize: 12)),
            const SizedBox(height: 10),
            AnimatedOpacity(
              opacity: revealed ? 1.0 : 0.0,
              duration: const Duration(milliseconds: 400),
              child: PlayingCard(
                card: card,
                faceDown: card == null,
                width: 64,
                height: 92,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tieBox() {
    final bool selected = _choice == 'tie';
    // Tie glows GREEN on a tie result.
    final bool isWinner = _resultCode == 'tie';
    return GestureDetector(
      onTap: _bettingOpen ? () => setState(() => _choice = 'tie') : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 400),
        width: 64,
        margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 70),
        decoration: BoxDecoration(
          color: Colors.green.shade800,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isWinner
                ? Colors.greenAccent
                : selected
                    ? AppTheme.gold
                    : Colors.white24,
            width: isWinner || selected ? 3 : 1,
          ),
          boxShadow: isWinner
              ? [
                  BoxShadow(
                    color: Colors.greenAccent.withValues(alpha: 0.8),
                    blurRadius: 16,
                    spreadRadius: 2,
                  ),
                ]
              : null,
        ),
        alignment: Alignment.center,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(tr('tie'),
                style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 15)),
            Text(tr('tie_odds'),
                style: const TextStyle(color: Colors.white70, fontSize: 11)),
          ],
        ),
      ),
    );
  }

  Widget _buildResultBanner() {
    final result =
        (_live?['result'] ?? _live?['winner'] ?? '').toString();
    final winnerBn = result.toLowerCase().contains('dragon')
        ? tr('dragon_won')
        : result.toLowerCase().contains('tiger')
            ? tr('tiger_won')
            : tr('tie_result');
    final payout = _myPayout ?? _intOf(_live?['payout']);
    final bool iWon = _hasBet &&
        ((_myBetChoice == 'tie' && result.toLowerCase().contains('tie')) ||
            (_myBetChoice == 'dragon' &&
                result.toLowerCase().contains('dragon')) ||
            (_myBetChoice == 'tiger' &&
                result.toLowerCase().contains('tiger')));
    final bool tieHalfBack = _hasBet &&
        result.toLowerCase().contains('tie') &&
        _myBetChoice != 'tie';
    final fee = _intOf(_live?['fee']);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: (iWon || tieHalfBack)
            ? Colors.green.shade800
            : Colors.red.shade800,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.gold, width: 1.5),
      ),
      child: Column(
        children: [
          Text(
            iWon
                ? tr('you_won_amt',
                    {'winner': winnerBn, 'n': fmtNum(payout)})
                : tieHalfBack
                    ? tr('tie_half_back',
                        {'n': fmtNum((_myBetAmount ?? 0) ~/ 2)})
                    : _hasBet
                        ? tr('you_lost_amt',
                            {'n': fmtNum(_myBetAmount ?? 0)})
                        : winnerBn,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          if (fee > 0)
            Text(tr('fee', {'n': fmtNum(fee)}),
                style: const TextStyle(color: Colors.white70, fontSize: 12)),
        ],
      ),
    );
  }

  Widget _buildWaitingBanner() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.black45,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.gold, width: 1.5),
      ),
      child: Text(
        '⏳ ${tr('waiting_next_round')}',
        textAlign: TextAlign.center,
        style: const TextStyle(color: AppTheme.gold, fontSize: 14),
      ),
    );
  }

  Widget _buildMyBetBanner() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFF32164B), Color(0xFF1A0D2B)]),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF9B4DCE), width: 1.1),
        boxShadow: const [BoxShadow(color: Color(0x553F1760), blurRadius: 14, offset: Offset(0, 5))],
      ),
      child: Text(
        tr('bet_placed', {
          'choice': _myBetChoice ?? '',
          'n': fmtNum(_myBetAmount ?? 0),
        }),
        textAlign: TextAlign.center,
        style: const TextStyle(color: AppTheme.cream, fontSize: 13),
      ),
    );
  }

  Widget _buildChipPicker() {
    const chips = [10, 50, 100, 500, 1000];
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: chips.map((v) {
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: PokerChip(
            value: v,
            selected: _chipAmount == v,
            onTap: () => setState(() => _chipAmount = v),
          ),
        );
      }).toList(),
    );
  }
}
