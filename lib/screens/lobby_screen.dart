import 'package:flutter/material.dart';

import '../api.dart';
import '../theme.dart';
import '../widgets.dart';
import 'andar_bahar_screen.dart';
import 'dragon_tiger_screen.dart';
import 'multiplayer_room_screen.dart';
import 'profile_screen.dart';
import 'teenpatti_screen.dart';
import 'wallet_screen.dart';

/// Game tile definition for the lobby grid.
class _GameTile {
  const _GameTile({
    required this.en,
    required this.bn,
    required this.icon,
    required this.colors,
    this.playable = false,
  });

  final String en;
  final String bn;
  final String icon;
  final List<Color> colors;
  final bool playable;
}

const List<_GameTile> _tiles = [
  _GameTile(
      en: 'Teen Patti',
      bn: 'তিন পাত্তি',
      icon: '♠',
      colors: [Color(0xFF0B6B3A), Color(0xFF084E2B)],
      playable: true),
  _GameTile(
      en: 'Dragon VS Tiger',
      bn: 'ড্রাগন বনাম টাইগার',
      icon: '🐉',
      colors: [Color(0xFFB71C1C), Color(0xFF7F0000)],
      playable: true),
  _GameTile(
      en: 'Andar Bahar',
      bn: 'আন্দার বাহার',
      icon: '♥',
      colors: [Color(0xFF6A1B9A), Color(0xFF4A148C)],
      playable: true),
  _GameTile(
      en: 'Crash', bn: 'ক্র্যাশ', icon: '🚀', colors: [Color(0xFF1565C0), Color(0xFF0D47A1)]),
  _GameTile(
      en: 'Aviator', bn: 'এভিয়েটর', icon: '✈️', colors: [Color(0xFF00838F), Color(0xFF006064)]),
  _GameTile(
      en: 'Water Margin', bn: 'ওয়াটার মার্জিন', icon: '🌊', colors: [Color(0xFF0277BD), Color(0xFF01579B)]),
  _GameTile(
      en: 'Olympus', bn: 'অলিম্পাস', icon: '⚡', colors: [Color(0xFF5D4037), Color(0xFF3E2723)]),
  _GameTile(
      en: '7 Up Down', bn: '৭ আপ ডাউন', icon: '🎲', colors: [Color(0xFFEF6C00), Color(0xFFE65100)]),
  _GameTile(
      en: 'Hazari', bn: 'হাজারি', icon: '🃏', colors: [Color(0xFF2E7D32), Color(0xFF1B5E20)]),
  _GameTile(
      en: '5 Lions Megaways', bn: '৫ লায়ন', icon: '🦁', colors: [Color(0xFFF9A825), Color(0xFFF57F17)]),
  _GameTile(
      en: 'Fortune Tiger', bn: 'ফরচুন টাইগার', icon: '🐯', colors: [Color(0xFFC62828), Color(0xFF8E0000)]),
  _GameTile(
      en: 'Car Roulette', bn: 'কার রুলেট', icon: '🚗', colors: [Color(0xFF37474F), Color(0xFF263238)]),
  _GameTile(
      en: 'Best of Five', bn: 'বেস্ট অফ ফাইভ', icon: '⭐', colors: [Color(0xFFAD1457), Color(0xFF880E4F)]),
  _GameTile(
      en: 'Pure Slots', bn: 'পিওর স্লট', icon: '🎰', colors: [Color(0xFF6A1B9A), Color(0xFF4A148C)]),
  _GameTile(
      en: 'Fruit Slots', bn: 'ফ্রুট স্লট', icon: '🍒', colors: [Color(0xFFC62828), Color(0xFF7F0000)]),
  _GameTile(
      en: 'Fishing Joy', bn: 'ফিশিং জয়', icon: '🎣', colors: [Color(0xFF00838F), Color(0xFF004D40)]),
  _GameTile(
      en: 'Bounty Captain', bn: 'বাউন্টি ক্যাপ্টেন', icon: '🏴‍☠️', colors: [Color(0xFF4E342E), Color(0xFF3E2723)]),
];

class LobbyScreen extends StatefulWidget {
  const LobbyScreen({super.key});

  @override
  State<LobbyScreen> createState() => _LobbyScreenState();
}

class _LobbyScreenState extends State<LobbyScreen> {
  int _navIndex = 0;
  int _walletTotal = 0;
  bool _bonusBusy = false;

  @override
  void initState() {
    super.initState();
    _refreshWallet();
  }

  Future<void> _refreshWallet() async {
    try {
      final data = await ApiClient.instance.wallet();
      if (!mounted) return;
      setState(() {
        _walletTotal = (data['total'] as num?)?.toInt() ?? 0;
      });
    } catch (_) {
      // Wallet pill stays at 0; the Wallet screen will surface the error.
    }
  }

  void _snack(String msg) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(msg)));
  }

  void _open(Widget screen) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => screen))
        .then((_) => _refreshWallet());
  }

  Future<void> _pickLevelAndPlay() async {
    List<dynamic> levels = [];
    try {
      final data = await ApiClient.instance.levels();
      levels = (data['levels'] as List?) ?? [];
    } catch (e) {
      _snack(e.toString().replaceFirst('Exception: ', ''));
      return;
    }
    if (!mounted) return;
    final picked = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.cardBg,
        title: const Text('Level বাছুন',
            style: TextStyle(color: AppTheme.gold)),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: levels.length,
            itemBuilder: (_, i) {
              final lv = levels[i] as Map<String, dynamic>;
              final level = (lv['level'] as num?)?.toInt() ?? (i + 1);
              final score = (lv['score'] as num?)?.toInt() ?? 0;
              final limit = (lv['limit'] as num?)?.toInt() ?? 0;
              return ListTile(
                title: Text('Level $level',
                    style: const TextStyle(color: AppTheme.cream)),
                subtitle: Text('Score $score • Limit $limit',
                    style: const TextStyle(color: AppTheme.muted)),
                trailing: const Icon(Icons.chevron_right,
                    color: AppTheme.gold),
                onTap: () => Navigator.pop(ctx, level),
              );
            },
          ),
        ),
      ),
    );
    if (picked != null && mounted) {
      _chooseTeenPattiMode(picked);
    }
  }

  /// Bots (existing table) vs Multiplayer (live room with real players).
  Future<void> _chooseTeenPattiMode(int level) async {
    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.cardBg,
        title: Text('Teen Patti — Level $level',
            style: const TextStyle(color: AppTheme.gold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Text('🤖', style: TextStyle(fontSize: 26)),
              title: const Text('Bots',
                  style: TextStyle(color: AppTheme.cream)),
              subtitle: const Text('Play vs 3 bots — instant hand',
                  style: TextStyle(color: AppTheme.muted)),
              onTap: () => Navigator.pop(ctx, 'bots'),
            ),
            ListTile(
              leading: const Text('👥', style: TextStyle(fontSize: 26)),
              title: const Text('Multiplayer',
                  style: TextStyle(color: AppTheme.cream)),
              subtitle: const Text(
                  'Real players, 6 seats — hand starts when a 2nd player joins',
                  style: TextStyle(color: AppTheme.muted)),
              onTap: () => Navigator.pop(ctx, 'multiplayer'),
            ),
          ],
        ),
      ),
    );
    if (choice == null || !mounted) return;
    if (choice == 'multiplayer') {
      _open(MultiplayerRoomScreen(level: level));
    } else {
      _open(TeenPattiScreen(level: level));
    }
  }

  void _onTileTap(_GameTile tile) {
    if (!tile.playable) {
      _snack('${tile.en} — Coming Soon');
      return;
    }
    switch (tile.en) {
      case 'Teen Patti':
        _pickLevelAndPlay();
        break;
      case 'Dragon VS Tiger':
        _open(const DragonTigerScreen());
        break;
      case 'Andar Bahar':
        _open(const AndarBaharScreen());
        break;
    }
  }

  Future<void> _dailyBonus() async {
    setState(() => _bonusBusy = true);
    try {
      final data = await ApiClient.instance.dailyBonus();
      final bonus = (data['bonus'] as num?)?.toInt() ?? 0;
      final streak = (data['streak'] as num?)?.toInt() ?? 0;
      _snack('ডেইলি বোনাস +$bonus! স্ট্রিক: $streak দিন 🎉');
      await _refreshWallet();
    } catch (e) {
      _snack(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _bonusBusy = false);
    }
  }

  void _onNavTap(int index) {
    setState(() => _navIndex = index);
    switch (index) {
      case 0:
        break; // Already on Lobby.
      case 1:
        _open(const WalletScreen());
        break;
      case 2:
        _open(const ProfileScreen());
        break;
    }
  }

  Widget _smallButton(String label, VoidCallback onTap) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: AppTheme.cardBg,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppTheme.goldDark),
          ),
          child: Center(
            child: Text(
              label,
              style: const TextStyle(color: AppTheme.cream, fontSize: 12),
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = ApiClient.instance.currentUser;
    final username = (user?['username'] ?? 'Guest').toString();

    return Scaffold(
      appBar: AppBar(
        title: const Text('PATTI CIRCLE'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: GestureDetector(
              onTap: () => _open(const WalletScreen()),
              child: CoinPill(amount: _walletTotal),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                AvatarCircle(name: username, goldRing: true),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        username,
                        style: const TextStyle(
                          color: AppTheme.cream,
                          fontWeight: FontWeight.bold,
                          fontSize: 17,
                        ),
                      ),
                      Text(
                        (user?['role'] ?? 'player').toString(),
                        style: const TextStyle(color: AppTheme.muted),
                      ),
                    ],
                  ),
                ),
                SizedBox(
                  width: 150,
                  child: GoldButton(
                    label: _bonusBusy ? '…' : '🎁 Daily Bonus',
                    onPressed: _bonusBusy ? null : _dailyBonus,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            // Gold promo strip.
            Container(
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppTheme.gold, AppTheme.goldDark],
                ),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Text(
                '🎉  রেজিস্ট্রেশন বোনাস ১০০০',
                style: TextStyle(
                  color: Colors.black,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: 14),
            const SectionTitle(title: 'গেমস / Games'),
            const SizedBox(height: 10),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 0.85,
              ),
              itemCount: _tiles.length,
              itemBuilder: (_, i) {
                final tile = _tiles[i];
                return InkWell(
                  onTap: () => _onTileTap(tile),
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: tile.colors,
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(14),
                      border: tile.playable
                          ? Border.all(color: AppTheme.gold, width: 2)
                          : null,
                      boxShadow: tile.playable
                          ? [
                              BoxShadow(
                                color: AppTheme.gold.withValues(alpha: 0.45),
                                blurRadius: 10,
                                spreadRadius: 1,
                              ),
                            ]
                          : null,
                    ),
                    child: Stack(
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(8),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(tile.icon,
                                  style: const TextStyle(fontSize: 30)),
                              const SizedBox(height: 6),
                              Text(
                                tile.en,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                                textAlign: TextAlign.center,
                                maxLines: 2,
                              ),
                              Text(
                                tile.bn,
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 11,
                                ),
                                textAlign: TextAlign.center,
                              ),
                              if (tile.playable)
                                const Padding(
                                  padding: EdgeInsets.only(top: 4),
                                  child: Text(
                                    '▶ খেলুন',
                                    style: TextStyle(
                                      color: AppTheme.gold,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        if (!tile.playable)
                          Positioned(
                            top: 6,
                            right: 6,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: Colors.black54,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Text(
                                'SOON',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 9,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                _smallButton('E-mail', () => _snack('E-mail: support@patticircle.example')),
                const SizedBox(width: 8),
                _smallButton('Support', () => _snack('Support: শীঘ্রই আসছে')),
                const SizedBox(width: 8),
                _smallButton('Setting', () => _open(const ProfileScreen())),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                _smallButton('Rules', () => _snack('Rules: প্রতিটি গেমের নিয়ম গেমের ভেতরে দেখুন')),
                const SizedBox(width: 8),
                _smallButton('Refer & Earn', () => _open(const ProfileScreen())),
                const SizedBox(width: 8),
                _smallButton('Get Chips', () => _open(const WalletScreen())),
              ],
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _navIndex,
        onTap: _onNavTap,
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home), label: 'Lobby'),
          BottomNavigationBarItem(
              icon: Icon(Icons.account_balance_wallet), label: 'Wallet'),
          BottomNavigationBarItem(
              icon: Icon(Icons.person), label: 'Referral/Profile'),
        ],
      ),
    );
  }
}
