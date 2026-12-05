import 'package:flutter/material.dart';

import '../api.dart';
import '../theme.dart';
import '../widgets.dart';

/// Dragon vs Tiger — proper board: history strip, red Dragon panel vs blue
/// Tiger panel with a Tie box in the middle, chip picker, reveal animation.
class DragonTigerScreen extends StatefulWidget {
  const DragonTigerScreen({Key? key}) : super(key: key);

  @override
  State<DragonTigerScreen> createState() => _DragonTigerScreenState();
}

class _DragonTigerScreenState extends State<DragonTigerScreen> {
  Map<String, dynamic>? balance;
  String? choice; // 'dragon' | 'tiger' | 'tie'
  int chipAmount = 50;
  bool busy = false;
  bool revealed = false;

  Map<String, dynamic>? dragonCard;
  Map<String, dynamic>? tigerCard;
  String? resultText;
  int? lastWin;
  int? lastFee;

  /// Most recent results first: 'D', 'T' or 'Tie'.
  final List<String> history = [];

  @override
  void initState() {
    super.initState();
    _refreshBalance();
  }

  Future<void> _refreshBalance() async {
    try {
      final w = await ApiClient.instance.wallet();
      if (mounted) setState(() => balance = w);
    } catch (_) {}
  }

  int get _transferable {
    final t = balance?['transferable'] ?? 0;
    return t is int ? t : int.tryParse(t.toString()) ?? 0;
  }

  int get _balanceTotal {
    final t = balance?['total'] ?? 0;
    return t is int ? t : int.tryParse(t.toString()) ?? 0;
  }

  void _showError(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _placeBet() async {
    if (choice == null) {
      _showError('প্রথমে Dragon, Tiger বা Tie বেছে নিন');
      return;
    }
    if (chipAmount < 1) {
      _showError('বেটের পরিমাণ ১ এর কম হতে পারবে না');
      return;
    }
    if (chipAmount > _transferable) {
      _showError('ব্যালেন্স যথেষ্ট নয় (Transferable: $_transferable)');
      return;
    }
    setState(() {
      busy = true;
      revealed = false;
      dragonCard = null;
      tigerCard = null;
      resultText = null;
      lastWin = null;
      lastFee = null;
    });
    try {
      final res = await ApiClient.instance.dtBet(choice!, chipAmount);
      final Map<String, dynamic> r = res;

      final dynamic dCard = r['dragonCard'] ?? r['dragon'];
      final dynamic tCard = r['tigerCard'] ?? r['tiger'];
      final String result = (r['result'] ?? r['winner'] ?? '').toString();
      final int win = r['payout'] is int
          ? r['payout'] as int
          : int.tryParse((r['payout'] ?? r['win'] ?? 0).toString()) ?? 0;
      final int fee = r['fee'] is int
          ? r['fee'] as int
          : int.tryParse((r['fee'] ?? 0).toString()) ?? 0;

      // Reveal animation: cards flip in 400ms after the bet lands.
      await Future.delayed(const Duration(milliseconds: 400));
      if (!mounted) return;
      setState(() {
        dragonCard = dCard is Map<String, dynamic> ? dCard : null;
        tigerCard = tCard is Map<String, dynamic> ? tCard : null;
        revealed = true;
        lastWin = win;
        lastFee = fee;
        final bool won = win > 0;
        final String winnerBn = result.toLowerCase().contains('dragon')
            ? 'Dragon জিতেছে'
            : result.toLowerCase().contains('tiger')
                ? 'Tiger জিতেছে'
                : result.toLowerCase().contains('tie')
                    ? 'Tie!'
                    : result;
        resultText = won
            ? '$winnerBn! +$win'
            : (result.toLowerCase().contains('tie')
                ? 'Tie! -$chipAmount'
                : 'হারলেন -$chipAmount');
        if (result.toLowerCase().contains('dragon')) {
          history.insert(0, 'D');
        } else if (result.toLowerCase().contains('tiger')) {
          history.insert(0, 'T');
        } else if (result.toLowerCase().contains('tie')) {
          history.insert(0, 'Tie');
        }
        if (history.length > 20) history.removeRange(20, history.length);
      });
      await _refreshBalance();
    } catch (e) {
      _showError(e.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.bg,
      appBar: AppBar(
        title: const Text('Dragon vs Tiger'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(child: CoinPill(amount: _balanceTotal)),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildHistoryStrip(),
            const SizedBox(height: 16),
            _buildBoard(),
            const SizedBox(height: 16),
            if (revealed && resultText != null) _buildResultBanner(),
            const SizedBox(height: 16),
            _buildChipPicker(),
            const SizedBox(height: 12),
            Text(
              'বেট: $chipAmount    Transferable: $_transferable',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white70, fontSize: 14),
            ),
            const SizedBox(height: 16),
            GoldButton(
              label: busy ? 'Dealing…' : 'BET / DEAL — $chipAmount',
              onPressed: busy ? null : _placeBet,
            ),
          ],
        ),
      ),
    );
  }

  /// Top strip of last results as D / T / Tie chips.
  Widget _buildHistoryStrip() {
    if (history.isEmpty) {
      return const Text(
        'ইতিহাস: এখনো কোনো রাউন্ড খেলা হয়নি',
        textAlign: TextAlign.center,
        style: TextStyle(color: Colors.white54, fontSize: 13),
      );
    }
    return SizedBox(
      height: 34,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: history.length,
        separatorBuilder: (_, __) => const SizedBox(width: 6),
        itemBuilder: (context, i) {
          final h = history[i];
          final Color c = h == 'D'
              ? AppTheme.red
              : h == 'T'
                  ? AppTheme.blue
                  : Colors.green;
          return Container(
            width: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: c,
              borderRadius: BorderRadius.circular(17),
              border: Border.all(color: Colors.white30),
            ),
            child: Text(
              h,
              style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 13),
            ),
          );
        },
      ),
    );
  }

  /// Dragon (red) vs Tiger (blue) board with the Tie box in the centre.
  Widget _buildBoard() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: _sidePanel(isDragon: true)),
        _tieBox(),
        Expanded(child: _sidePanel(isDragon: false)),
      ],
    );
  }

  Widget _sidePanel({required bool isDragon}) {
    final String key = isDragon ? 'dragon' : 'tiger';
    final bool selected = choice == key;
    final Map<String, dynamic>? card =
        isDragon ? dragonCard : tigerCard;
    return GestureDetector(
      onTap: () => setState(() => choice = key),
      child: Container(
        height: 230,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: isDragon
                ? [const Color(0xFFB71C1C), const Color(0xFF7F0000)]
                : [const Color(0xFF1565C0), const Color(0xFF0D47A1)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? AppTheme.gold : Colors.white24,
            width: selected ? 3 : 1,
          ),
          boxShadow: selected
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
              isDragon ? 'DRAGON' : 'TIGER',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.5,
              ),
            ),
            const SizedBox(height: 4),
            const Text('1:1',
                style: TextStyle(color: Colors.white70, fontSize: 12)),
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
    final bool selected = choice == 'tie';
    return GestureDetector(
      onTap: () => setState(() => choice = 'tie'),
      child: Container(
        width: 64,
        margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 70),
        decoration: BoxDecoration(
          color: Colors.green.shade800,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? AppTheme.gold : Colors.white24,
            width: selected ? 3 : 1,
          ),
        ),
        alignment: Alignment.center,
        child: const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('TIE',
                style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 15)),
            Text('8:1',
                style: TextStyle(color: Colors.white70, fontSize: 11)),
          ],
        ),
      ),
    );
  }

  Widget _buildResultBanner() {
    final bool won = (lastWin ?? 0) > 0;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: won ? Colors.green.shade800 : Colors.red.shade800,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.gold, width: 1.5),
      ),
      child: Column(
        children: [
          Text(
            resultText ?? '',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          if (lastFee != null && lastFee! > 0)
            Text('Fee: $lastFee',
                style: const TextStyle(color: Colors.white70, fontSize: 12)),
        ],
      ),
    );
  }

  Widget _buildChipPicker() {
    const chips = [10, 50, 100, 500];
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: chips.map((v) {
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: PokerChip(
            value: v,
            selected: chipAmount == v,
            onTap: () => setState(() => chipAmount = v),
          ),
        );
      }).toList(),
    );
  }
}
