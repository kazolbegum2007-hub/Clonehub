import 'package:flutter/material.dart';

import '../api.dart';
import '../i18n.dart';
import '../theme.dart';
import '../widgets.dart';
import 'auth_screen.dart';

/// Profile: identity, referral info, daily streak, server URL setting,
/// logout, and a dev-only seed-login hint.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _urlCtrl = TextEditingController();

  Map<String, dynamic>? _referral;
  String? _error;
  bool _loading = true;
  bool _savingUrl = false;

  @override
  void initState() {
    super.initState();
    _urlCtrl.text = ApiClient.instance.baseUrl;
    _load();
  }

  @override
  void dispose() {
    _urlCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await ApiClient.instance.referral();
      if (!mounted) return;
      setState(() {
        _referral = data;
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

  Future<void> _saveUrl() async {
    final url = _urlCtrl.text.trim();
    if (url.isEmpty) {
      _snack(tr('enter_server_url'));
      return;
    }
    setState(() => _savingUrl = true);
    try {
      await ApiClient.instance.setBaseUrl(url);
      final health = await ApiClient.instance.health();
      if (!mounted) return;
      _snack(tr('server_ok',
          {'info': '${health['step'] ?? ''} ${health['model'] ?? ''}'}));
      setState(() {});
    } catch (e) {
      _snack(tr('server_fail',
          {'err': e.toString().replaceFirst('Exception: ', '')}));
    } finally {
      if (mounted) setState(() => _savingUrl = false);
    }
  }

  Future<void> _logout() async {
    await ApiClient.instance.logout();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const AuthScreen()),
      (_) => false,
    );
  }

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(
            width: 110,
            child: Text(label,
                style: const TextStyle(color: AppTheme.muted)),
          ),
          Expanded(
            child: Text(value,
                style: const TextStyle(
                    color: AppTheme.cream, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = ApiClient.instance.currentUser ?? {};
    final username = (user['username'] ?? 'Guest').toString();
    final id = (user['id'] ?? '').toString();
    final role = (user['role'] ?? 'player').toString();
    final phone = (user['phone'] ?? '').toString();
    final streak = (user['daily_streak'] as num?)?.toInt() ?? 0;
    final isGuest = user['is_guest'] == true;

    final code = (_referral?['referral_code'] ?? user['referral_code'] ?? '')
        .toString();
    final link = (_referral?['referral_link'] ?? '').toString();
    final referredCount =
        (_referral?['referred_count'] as num?)?.toInt() ?? 0;
    final referred = (_referral?['referred'] as List?) ?? [];

    return Scaffold(
      appBar: AppBar(
        title: Text(tr('profile')),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 12),
            child: Center(child: LangToggle()),
          ),
        ],
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AppTheme.gold))
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      AvatarCircle(name: username, size: 64, goldRing: true),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              username,
                              style: const TextStyle(
                                color: AppTheme.cream,
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              'ID: $id • $role${isGuest ? ' • Guest' : ''}',
                              style: const TextStyle(color: AppTheme.muted),
                            ),
                            if (phone.isNotEmpty)
                              Text(
                                'ফোন: $phone',
                                style:
                                    const TextStyle(color: AppTheme.muted),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppTheme.cardBg,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppTheme.goldDark),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _infoRow('Daily Streak', '$streak দিন 🔥'),
                        _infoRow(
                            'Transferable',
                            '${(user['balance_transferable'] as num?)?.toInt() ?? 0}'),
                        _infoRow(
                            'Bonus',
                            '${(user['balance_bonus'] as num?)?.toInt() ?? 0}'),
                        _infoRow(
                            'Total',
                            '${(user['balance_total'] as num?)?.toInt() ?? 0}'),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  const SectionTitle(title: 'Refer & Earn / রেফারেল'),
                  const SizedBox(height: 12),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(_error!,
                          style: const TextStyle(color: AppTheme.red)),
                    ),
                  _infoRow('Referral Code', code.isEmpty ? '—' : code),
                  if (link.isNotEmpty) _infoRow('Link', link),
                  _infoRow('Referred', '$referredCount জন'),
                  const SizedBox(height: 8),
                  if (referred.isEmpty)
                    const Text(
                      'এখনো কেউ আপনার কোডে জয়েন করেনি।',
                      style: TextStyle(color: AppTheme.muted),
                    )
                  else
                    ...referred.map((r) {
                      final m = r as Map<String, dynamic>;
                      final name = (m['username'] ?? '').toString();
                      final created =
                          (m['created_at'] ?? '').toString();
                      return Card(
                        child: ListTile(
                          leading: AvatarCircle(name: name, size: 36),
                          title: Text(name,
                              style: const TextStyle(
                                  color: AppTheme.cream)),
                          subtitle: Text(
                            created.length >= 10
                                ? created.substring(0, 10)
                                : created,
                            style:
                                const TextStyle(color: AppTheme.muted),
                          ),
                        ),
                      );
                    }),
                  const SizedBox(height: 20),
                  const SectionTitle(title: 'Server / সার্ভার'),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _urlCtrl,
                    keyboardType: TextInputType.url,
                    decoration: const InputDecoration(
                      labelText: 'Server URL',
                      hintText: 'http://10.0.2.2:3000',
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Emulator: http://10.0.2.2:3000 • আসল ফোন: http://192.168.1.5:3000 (আপনার PC IP দিন)',
                    style: TextStyle(color: AppTheme.muted, fontSize: 12),
                  ),
                  const SizedBox(height: 12),
                  GoldButton(
                    label: _savingUrl ? tr('saving') : tr('save_server_url'),
                    onPressed: _savingUrl ? null : _saveUrl,
                  ),
                  const SizedBox(height: 20),
                  GoldButton(
                    label: tr('logout'),
                    secondary: true,
                    onPressed: _logout,
                  ),
                  const SizedBox(height: 24),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppTheme.cardBg,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Text(
                      'Dev only — seed logins:\n'
                      'admin / admin123 (super_admin)\n'
                      'dealer1 / dealer123 (dealer)\n'
                      'player1 / player123 (player)',
                      style:
                          TextStyle(color: AppTheme.muted, fontSize: 12),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
    );
  }
}
