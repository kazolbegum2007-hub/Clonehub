import 'package:flutter/material.dart';

import '../api.dart';
import '../theme.dart';
import '../widgets.dart';

/// Andar Bahar — top middle card slot, red Andar panel on the left,
/// blue Bahar panel on the right. The dealt sequence is revealed one card
/// at a time into the two columns until the matching card appears.
class AndarBaharScreen extends StatefulWidget {
  const AndarBaharScreen({Key? key}) : super(key: key);

  @override
  State<AndarBaharScreen> createState() => _AndarBaharScreenState();
}

class _AndarBaharScreenState extends State<AndarBaharScreen> {
  Map<String, dynamic>? balance;
  String? choice; // 'andar' | 'bahar'
  int chipAmount = 50;
  bool busy = false;

  Map<String, dynamic>? middleCard;
  final List<Map<String, dynamic>> andarCards = [];
  final List<Map<String, dynamic>> baharCards = [];
  String? resultText;
  int? lastWin;
  int? lastFee;
  bool _revealing = false;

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
      _showError('প্রথমে Andar বা Bahar বেছে নিন');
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
      _revealing = true;
      middleCard = null;
      andarCards.clear();
      baharCards.clear();
      resultText = null;
      lastWin = null;
      lastFee = null;
    });
    try {
      final res = await ApiClient.instance.abBet(choice!, chipAmount);
      final Map<String, dynamic> r = res;

      final dynamic mid = r['middle'] ?? r['middleCard'] ?? r['joker'] ?? r['card'];
      final List seq = r['sequence'] is List
          ? r['sequence'] as List
          : const [];
      final String result = (r['result'] ?? r['winner'] ?? '').toString();
      final int win = r['payout'] is int
          ? r['payout'] as int
          : int.tryParse((r['payout'] ?? r['win'] ?? 0).toString()) ?? 0;
      final int fee = r['fee'] is int
          ? r['fee'] as int
          : int.tryParse((r['fee'] ?? 0).toString()) ?? 0;

      if (!mounted) return;
      setState(() {
        middleCard = mid is Map<String, dynamic> ? mid : null;
      });

      // Reveal the sequence one card at a time, 300ms apart.
      for (final step in seq) {
        if (!mounted) return;
        await Future.delayed(const Duration(milliseconds: 300));
        if (!mounted) return;
        final Map<String, dynamic> s =
            step is Map<String, dynamic> ? step : {};
        final dynamic c = s['card'];
        final String side = (s['side'] ?? '').toString().toLowerCase();
        if (c is Map<String, dynamic>) {
          setState(() {
            if (side == 'andar') {
              andarCards.add(c);
            } else {
              baharCards.add(c);
            }
          });
        }
      }

      if (!mounted) return;
      setState(() {
        lastWin = win;
        lastFee = fee;
        _revealing = false;
        final bool won = win > 0;
        final String sideBn =
            result.toLowerCase().contains('andar') ? 'Andar' : 'Bahar';
        final bool youWon = (choice == 'andar' &&
                result.toLowerCase().contains('andar')) ||
            (choice == 'bahar' && result.toLowerCase().contains('bahar'));
        resultText = won || youWon
            ? '$sideBn জিতেছে — আপনি জিতলেন +$win'
            : '$sideBn জিতেছে — হারলেন -$chipAmount';
      });
      await _refreshBalance();
    } catch (e) {
      _showError(e.toString());
      if (mounted) setState(() => _revealing = false);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.bg,
      appBar: AppBar(
        title: const Text('Andar Bahar'),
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
            _buildMiddleCard(),
            const SizedBox(height: 16),
            _buildBoard(),
            const SizedBox(height: 16),
            if (resultText != null && !_revealing) _buildResultBanner(),
            if (_revealing)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Text('কার্ড বিলি হচ্ছে…',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white70)),
              ),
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
              label: busy ? 'Dealing…' : 'BET — $chipAmount',
              onPressed: busy ? null : _placeBet,
            ),
          ],
        ),
      ),
    );
  }

  /// Top middle card slot — the joker / middle card.
  Widget _buildMiddleCard() {
    return Column(
      children: [
        const Text(
          'মাঝের কার্ড',
          style: TextStyle(color: Colors.white70, fontSize: 13),
        ),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: AppTheme.cardBg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppTheme.gold, width: 1.5),
          ),
          child: AnimatedOpacity(
            opacity: middleCard == null ? 0.35 : 1.0,
            duration: const Duration(milliseconds: 300),
            child: PlayingCard(
              card: middleCard,
              faceDown: middleCard == null,
              width: 72,
              height: 104,
            ),
          ),
        ),
      ],
    );
  }

  /// Andar (red, left) vs Bahar (blue, right) board with sequence columns.
  Widget _buildBoard() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: _sideColumn(isAndar: true)),
        const SizedBox(width: 12),
        Expanded(child: _sideColumn(isAndar: false)),
      ],
    );
  }

  Widget _sideColumn({required bool isAndar}) {
    final String key = isAndar ? 'andar' : 'bahar';
    final bool selected = choice == key;
    final List<Map<String, dynamic>> cards =
        isAndar ? andarCards : baharCards;
    return GestureDetector(
      onTap: () => setState(() => choice = key),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: isAndar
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
          children: [
            Text(
              isAndar ? 'ANDAR' : 'BAHAR',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.5,
              ),
            ),
            const Text('1:1',
                style: TextStyle(color: Colors.white70, fontSize: 12)),
            const SizedBox(height: 10),
            if (cards.isEmpty)
              const SizedBox(
                height: 60,
                child: Center(
                  child: Text('—',
                      style: TextStyle(color: Colors.white54, fontSize: 20)),
                ),
              )
            else
              Wrap(
                spacing: 4,
                runSpacing: 4,
                alignment: WrapAlignment.center,
                children: cards
                    .map((c) => AnimatedOpacity(
                          opacity: 1.0,
                          duration: const Duration(milliseconds: 300),
                          child: PlayingCard(
                              card: c, width: 40, height: 58),
                        ))
                    .toList(),
              ),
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
