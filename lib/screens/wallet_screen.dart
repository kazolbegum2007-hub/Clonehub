import 'package:flutter/material.dart';

import '../api.dart';
import '../theme.dart';
import '../widgets.dart';

/// Wallet: balances, transfer form with live limits, and history.
class WalletScreen extends StatefulWidget {
  const WalletScreen({super.key});

  @override
  State<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends State<WalletScreen> {
  final _toCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();

  Map<String, dynamic>? _wallet;
  List<dynamic> _history = [];
  Map<String, dynamic>? _limits;
  String? _error;
  bool _loading = true;
  bool _transferBusy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _toCtrl.dispose();
    _amountCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final wallet = await ApiClient.instance.wallet();
      final history = await ApiClient.instance.walletHistory();
      final limits = await ApiClient.instance.transferLimits();
      if (!mounted) return;
      setState(() {
        _wallet = wallet;
        _history = (history['entries'] as List?) ?? [];
        _limits = limits;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  void _snack(String msg) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _transfer() async {
    final to = _toCtrl.text.trim();
    final amount = int.tryParse(_amountCtrl.text.trim());
    if (to.isEmpty || amount == null || amount <= 0) {
      _snack('প্রাপকের username ও সঠিক amount দিন');
      return;
    }
    setState(() => _transferBusy = true);
    try {
      final data =
          await ApiClient.instance.transfer(toUsername: to, amount: amount);
      if (!mounted) return;
      _snack('Transfer সফল: ${data['amount']} কয়েন → ${data['to']}');
      _toCtrl.clear();
      _amountCtrl.clear();
      await _load();
    } catch (e) {
      _snack(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _transferBusy = false);
    }
  }

  Widget _balanceCard(
      String label, int amount, Color accent, String note) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppTheme.cardBg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: accent),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label,
                style: TextStyle(color: accent, fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            Text(
              '$amount',
              style: const TextStyle(
                color: AppTheme.cream,
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 4),
            Text(note,
                style: const TextStyle(color: AppTheme.muted, fontSize: 11)),
          ],
        ),
      ),
    );
  }

  String _fmtDate(String? raw) {
    if (raw == null || raw.isEmpty) return '';
    // created_at is ISO-ish; keep the date + time part, drop the rest.
    return raw.length >= 16 ? raw.substring(0, 16).replaceAll('T', ' ') : raw;
  }

  @override
  Widget build(BuildContext context) {
    final transferable =
        (_wallet?['transferable'] as num?)?.toInt() ?? 0;
    final bonus = (_wallet?['bonus'] as num?)?.toInt() ?? 0;
    final total = (_wallet?['total'] as num?)?.toInt() ?? 0;

    final maxPerDay = (_limits?['maxPerDay'] as num?)?.toInt();
    final maxAmount = (_limits?['maxAmount'] as num?)?.toInt();
    final usedToday = (_limits?['used_today'] as num?)?.toInt() ?? 0;
    final remainingToday =
        (_limits?['remaining_today'] as num?)?.toInt() ?? 0;
    final bonusNote = (_limits?['bonus_note'] ?? '').toString();

    return Scaffold(
      appBar: AppBar(title: const Text('Wallet / ওয়ালেট')),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AppTheme.gold))
          : RefreshIndicator(
              onRefresh: _load,
              color: AppTheme.gold,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_error != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Text(_error!,
                            style: const TextStyle(color: AppTheme.red),
                            textAlign: TextAlign.center),
                      ),
                    Row(
                      children: [
                        _balanceCard('Transferable', transferable,
                            AppTheme.gold, 'ট্রান্সফার ও বেট করা যায়'),
                        const SizedBox(width: 12),
                        _balanceCard('Bonus', bonus, AppTheme.muted,
                            'বোনাস কয়েন ট্রান্সফার/বেট করা যায় না'),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Center(
                      child: CoinPill(amount: total),
                    ),
                    const SizedBox(height: 20),
                    const SectionTitle(title: 'Transfer / ট্রান্সফার'),
                    const SizedBox(height: 12),
                    if (_limits != null)
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppTheme.cardBg,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppTheme.goldDark),
                        ),
                        child: Text(
                          'আজ $usedToday/${maxPerDay ?? '?'} বার'
                          ' • বাকি $remainingToday বার'
                          '${maxAmount != null ? ' • সর্বোচ্চ $maxAmount/বার' : ''}'
                          '${bonusNote.isNotEmpty ? '\n$bonusNote' : ''}',
                          style: const TextStyle(color: AppTheme.cream),
                        ),
                      ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _toCtrl,
                      decoration: const InputDecoration(
                        labelText: 'প্রাপকের Username',
                        hintText: 'যাকে পাঠাবেন তার username',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _amountCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Amount',
                        hintText: 'কয়েনের পরিমাণ',
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [100, 200, 500].map((v) {
                        final selected =
                            _amountCtrl.text.trim() == '$v';
                        return PokerChip(
                          value: v,
                          selected: selected,
                          onTap: () =>
                              setState(() => _amountCtrl.text = '$v'),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 14),
                    GoldButton(
                      label: _transferBusy ? 'পাঠানো হচ্ছে…' : 'Transfer',
                      onPressed: _transferBusy ? null : _transfer,
                    ),
                    const SizedBox(height: 24),
                    const SectionTitle(title: 'History / ইতিহাস'),
                    const SizedBox(height: 10),
                    if (_history.isEmpty)
                      const Text(
                        'কোনো লেনদেন নেই এখনো।',
                        style: TextStyle(color: AppTheme.muted),
                      )
                    else
                      ..._history.map((e) {
                        final entry = e as Map<String, dynamic>;
                        final amount =
                            (entry['amount'] as num?)?.toInt() ?? 0;
                        final type = (entry['type'] ?? '').toString();
                        final note = (entry['note'] ?? '').toString();
                        final date =
                            _fmtDate(entry['created_at']?.toString());
                        final isOut = amount < 0 ||
                            type.toLowerCase().contains('out') ||
                            type.toLowerCase().contains('transfer');
                        return Card(
                          child: ListTile(
                            leading: Icon(
                              isOut
                                  ? Icons.arrow_upward
                                  : Icons.arrow_downward,
                              color: isOut ? AppTheme.red : Colors.green,
                            ),
                            title: Text(
                              '$type • $amount',
                              style: const TextStyle(
                                  color: AppTheme.cream,
                                  fontWeight: FontWeight.bold),
                            ),
                            subtitle: Text(
                              [note, date]
                                  .where((s) => s.isNotEmpty)
                                  .join(' • '),
                              style:
                                  const TextStyle(color: AppTheme.muted),
                            ),
                          ),
                        );
                      }),
                    const SizedBox(height: 16),
                  ],
                ),
              ),
            ),
    );
  }
}
