import 'package:flutter/material.dart';

import '../api.dart';
import '../theme.dart';
import '../widgets.dart';
import 'lobby_screen.dart';

/// Login / Register / Guest entry screen. Guests can bind a real account
/// afterwards from the section shown at the bottom.
class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  final _userCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _codeCtrl = TextEditingController();
  final _serverCtrl = TextEditingController();

  // Bind-account fields (shown when the signed-in user is a guest).
  final _bindUserCtrl = TextEditingController();
  final _bindPassCtrl = TextEditingController();
  final _bindPhoneCtrl = TextEditingController();

  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
    _serverCtrl.text = ApiClient.instance.baseUrl;
  }

  @override
  void dispose() {
    _tabs.dispose();
    _serverCtrl.dispose();
    _userCtrl.dispose();
    _passCtrl.dispose();
    _phoneCtrl.dispose();
    _codeCtrl.dispose();
    _bindUserCtrl.dispose();
    _bindPassCtrl.dispose();
    _bindPhoneCtrl.dispose();
    super.dispose();
  }

  void _goLobby() {
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const LobbyScreen()),
    );
  }

  void _showError(Object e) {
    setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
  }

  Future<void> _saveServerUrl() async {
    final url = _serverCtrl.text.trim();
    if (url.isNotEmpty && url != ApiClient.instance.baseUrl) {
      await ApiClient.instance.setBaseUrl(url);
    }
  }

  Future<void> _run(Future<void> Function() fn) async {
    await _saveServerUrl();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await fn();
      _goLobby();
    } catch (e) {
      _showError(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _login() async {
    final id = _userCtrl.text.trim();
    final pw = _passCtrl.text;
    if (id.isEmpty || pw.isEmpty) {
      setState(() => _error = 'Username/phone ও password দিন');
      return;
    }
    await _run(() => ApiClient.instance.login(id, pw));
  }

  Future<void> _register() async {
    final u = _userCtrl.text.trim();
    final pw = _passCtrl.text;
    if (u.isEmpty || pw.isEmpty) {
      setState(() => _error = 'Username ও password দিন');
      return;
    }
    await _run(() => ApiClient.instance.register(
          u,
          pw,
          phone: _phoneCtrl.text.trim().isEmpty
              ? null
              : _phoneCtrl.text.trim(),
          code:
              _codeCtrl.text.trim().isEmpty ? null : _codeCtrl.text.trim(),
        ));
  }

  Future<void> _guest() async {
    await _run(() => ApiClient.instance.guest());
  }

  Future<void> _bind() async {
    final u = _bindUserCtrl.text.trim();
    final pw = _bindPassCtrl.text;
    if (u.isEmpty || pw.isEmpty) {
      setState(() => _error = 'Bind করতে username ও password দিন');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ApiClient.instance.bind(
        u,
        pw,
        phone: _bindPhoneCtrl.text.trim().isEmpty
            ? null
            : _bindPhoneCtrl.text.trim(),
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('অ্যাকাউন্ট bind হয়েছে ✓')),
        );
        setState(() {});
      }
    } catch (e) {
      _showError(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  bool get _isGuest =>
      ApiClient.instance.currentUser?['is_guest'] == true;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 16),
              const Center(
                child: Text(
                  'PATTI CIRCLE',
                  style: TextStyle(
                    color: AppTheme.gold,
                    fontSize: 30,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 2,
                  ),
                ),
              ),
              const Center(
                child: Text(
                  'পাত্তি সার্কেল — খেলুন, জিতুন',
                  style: TextStyle(color: AppTheme.cream, fontSize: 14),
                ),
              ),
              const SizedBox(height: 24),
              TextField(
                controller: _serverCtrl,
                keyboardType: TextInputType.url,
                decoration: const InputDecoration(
                  labelText: 'Server URL / সার্ভার ঠিকানা',
                  hintText: 'http://127.0.0.1:3000',
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'ফোনেই সার্ভার চললে 127.0.0.1:3000 রাখুন। Termux-এ npm start দিয়ে সার্ভার চালু রাখতে হবে।',
                style: TextStyle(color: AppTheme.muted, fontSize: 12),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              TabBar(
                controller: _tabs,
                labelColor: AppTheme.gold,
                unselectedLabelColor: AppTheme.muted,
                indicatorColor: AppTheme.gold,
                tabs: const [
                  Tab(text: 'Login / লগইন'),
                  Tab(text: 'Register / রেজিস্টার'),
                ],
              ),
              const SizedBox(height: 20),
              TextField(
                controller: _userCtrl,
                decoration: const InputDecoration(
                  labelText: 'Username / Phone',
                  hintText: 'ইউজারনেম বা ফোন নম্বর',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _passCtrl,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Password',
                  hintText: 'পাসওয়ার্ড',
                ),
              ),
              const SizedBox(height: 12),
              // Phone + referral code only apply to registration, but
              // keeping them visible keeps the form simple.
              TextField(
                controller: _phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Phone (optional)',
                  hintText: 'ফোন নম্বর (ঐচ্ছিক)',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _codeCtrl,
                decoration: const InputDecoration(
                  labelText: 'Referral Code (optional)',
                  hintText: 'রেফারেল কোড (ঐচ্ছিক)',
                ),
              ),
              const SizedBox(height: 20),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    _error!,
                    style: const TextStyle(color: AppTheme.red),
                    textAlign: TextAlign.center,
                  ),
                ),
              GoldButton(
                label: _busy ? 'অপেক্ষা করুন…' : 'Login / লগইন',
                onPressed: _busy ? null : _login,
              ),
              const SizedBox(height: 10),
              GoldButton(
                label: _busy ? 'অপেক্ষা করুন…' : 'Register / রেজিস্টার',
                secondary: true,
                onPressed: _busy ? null : _register,
              ),
              const SizedBox(height: 16),
              const Row(
                children: [
                  Expanded(child: Divider(color: AppTheme.goldDark)),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 10),
                    child: Text('অথবা', style: TextStyle(color: AppTheme.muted)),
                  ),
                  Expanded(child: Divider(color: AppTheme.goldDark)),
                ],
              ),
              const SizedBox(height: 16),
              GoldButton(
                label: '🎮  Guest হিসেবে খেলুন',
                secondary: true,
                onPressed: _busy ? null : _guest,
              ),
              if (_isGuest) ...[
                const SizedBox(height: 28),
                const SectionTitle(title: 'Bind account / অ্যাকাউন্ট বাঁধুন'),
                const SizedBox(height: 12),
                const Text(
                  'Guest অ্যাকাউন্ট হারিয়ে যাওয়া এড়াতে username ও password দিয়ে bind করুন।',
                  style: TextStyle(color: AppTheme.muted),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _bindUserCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Username',
                    hintText: 'নতুন ইউজারনেম',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _bindPassCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Password',
                    hintText: 'পাসওয়ার্ড',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _bindPhoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Phone (optional)',
                    hintText: 'ফোন নম্বর (ঐচ্ছিক)',
                  ),
                ),
                const SizedBox(height: 14),
                GoldButton(
                  label: _busy ? 'অপেক্ষা করুন…' : 'Bind Account',
                  onPressed: _busy ? null : _bind,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
