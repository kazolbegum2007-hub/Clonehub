import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../api.dart';
import '../i18n.dart';
import '../theme.dart';
import '../widgets.dart';
import 'andar_bahar_screen.dart';
import 'board_selection_screen.dart';
import 'dragon_tiger_screen.dart';
import 'profile_screen.dart';
import 'wallet_screen.dart';

/// Game tile definition for the lobby grid. Categories match the demo:
/// Card Games / Casino / Fun Games.
class _GameTile {
  const _GameTile({
    required this.en,
    required this.bn,
    required this.icon,
    required this.colors,
    required this.cat,
    this.playable = false,
  });

  final String en;
  final String bn;
  final String icon;
  final List<Color> colors;
  final String cat; // 'card' | 'casino' | 'fun'
  final bool playable;
}

const List<_GameTile> _tiles = [
  _GameTile(
      en: 'Teen Patti',
      bn: 'তিন পাত্তি',
      icon: '♠',
      colors: [Color(0xFF0B6B3A), Color(0xFF084E2B)],
      cat: 'card',
      playable: true),
  _GameTile(
      en: 'Dragon VS Tiger',
      bn: 'ড্রাগন বনাম টাইগার',
      icon: '🐉',
      colors: [Color(0xFFB71C1C), Color(0xFF7F0000)],
      cat: 'casino',
      playable: true),
  _GameTile(
      en: 'Andar Bahar',
      bn: 'আন্দার বাহার',
      icon: '♥',
      colors: [Color(0xFF6A1B9A), Color(0xFF4A148C)],
      cat: 'casino',
      playable: true),
  _GameTile(
      en: 'Rummy',
      bn: 'রামি',
      icon: '🃏',
      colors: [Color(0xFF2E7D32), Color(0xFF1B5E20)],
      cat: 'card'),
  _GameTile(
      en: 'Poker',
      bn: 'পোকার',
      icon: '♣',
      colors: [Color(0xFF1565C0), Color(0xFF0D47A1)],
      cat: 'card'),
  _GameTile(
      en: 'Zoo Roulette',
      bn: 'জু রুলেট',
      icon: '🦁',
      colors: [Color(0xFFF9A825), Color(0xFFF57F17)],
      cat: 'casino'),
  _GameTile(
      en: 'Fruit Line',
      bn: 'ফ্রুট লাইন',
      icon: '🍒',
      colors: [Color(0xFFC62828), Color(0xFF7F0000)],
      cat: 'fun'),
  _GameTile(
      en: '7 Up Down',
      bn: '৭ আপ ডাউন',
      icon: '🎲',
      colors: [Color(0xFFEF6C00), Color(0xFFE65100)],
      cat: 'card'),
  _GameTile(
      en: 'Baccarat',
      bn: 'ব্যাকারাট',
      icon: '♦',
      colors: [Color(0xFF00838F), Color(0xFF006064)],
      cat: 'card'),
  _GameTile(
      en: 'Roulette',
      bn: 'রুলেট',
      icon: '🎡',
      colors: [Color(0xFF37474F), Color(0xFF263238)],
      cat: 'casino'),
  _GameTile(
      en: 'Slots 777',
      bn: 'স্লট ৭৭৭',
      icon: '🎰',
      colors: [Color(0xFF6A1B9A), Color(0xFF4A148C)],
      cat: 'casino'),
  _GameTile(
      en: 'Crash',
      bn: 'ক্র্যাশ',
      icon: '🚀',
      colors: [Color(0xFF1565C0), Color(0xFF0D47A1)],
      cat: 'casino'),
  _GameTile(
      en: 'Mines',
      bn: 'মাইনস',
      icon: '💣',
      colors: [Color(0xFF5D4037), Color(0xFF3E2723)],
      cat: 'casino'),
  _GameTile(
      en: 'Hi-Lo',
      bn: 'হাই-লো',
      icon: '🔼',
      colors: [Color(0xFFAD1457), Color(0xFF880E4F)],
      cat: 'card'),
  _GameTile(
      en: 'Fishing War',
      bn: 'ফিশিং ওয়ার',
      icon: '🎣',
      colors: [Color(0xFF00838F), Color(0xFF004D40)],
      cat: 'fun'),
  _GameTile(
      en: 'Ludo',
      bn: 'লুডু',
      icon: '🎯',
      colors: [Color(0xFF0277BD), Color(0xFF01579B)],
      cat: 'fun'),
  _GameTile(
      en: 'Cricket Bet',
      bn: 'ক্রিকেট বেট',
      icon: '🏏',
      colors: [Color(0xFF2E7D32), Color(0xFF1B5E20)],
      cat: 'fun'),
];

/// Red blinking LIVE dot (demo parity on playable tiles).
class _LiveDot extends StatefulWidget {
  const _LiveDot();

  @override
  State<_LiveDot> createState() => _LiveDotState();
}

class _LiveDotState extends State<_LiveDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: Tween<double>(begin: 1, end: 0.25).animate(_ctrl),
      child: Container(
        width: 9,
        height: 9,
        decoration: const BoxDecoration(
          color: Colors.red,
          shape: BoxShape.circle,
        ),
      ),
    );
  }
}

/// Lucky-spin wheel: 8 Flutter-drawn segments that rotate, then the
/// EXISTING daily-bonus endpoint is called once — the wheel result IS
/// the daily-bonus outcome (no coins are invented here).
class _SpinWheelDialog extends StatefulWidget {
  const _SpinWheelDialog({required this.onSpin});

  /// Calls the daily-bonus endpoint once; returns the message to show.
  final Future<String> Function() onSpin;

  @override
  State<_SpinWheelDialog> createState() => _SpinWheelDialogState();
}

class _SpinWheelDialogState extends State<_SpinWheelDialog>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  bool _spinning = false;
  bool _spun = false;
  String? _result;
  String? _error;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    );
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _spin() async {
    if (_spinning || _spun) return;
    setState(() {
      _spinning = true;
      _error = null;
    });
    await _ctrl.forward(from: 0);
    try {
      final msg = await widget.onSpin();
      if (!mounted) return;
      setState(() {
        _result = msg;
        _spun = true;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        // Already claimed today (or any server error) is shown as-is.
        _error = e.toString().replaceFirst('Exception: ', '');
        _spun = true;
      });
    } finally {
      if (mounted) setState(() => _spinning = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppTheme.cardBg,
      title: Text(tr('spin_title'),
          style: const TextStyle(color: AppTheme.gold)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Stack(
            alignment: Alignment.topCenter,
            children: [
              RotationTransition(
                turns: Tween<double>(begin: 0, end: 5.25).animate(
                  CurvedAnimation(parent: _ctrl, curve: Curves.easeOut),
                ),
                child: SizedBox(
                  width: 200,
                  height: 200,
                  child: CustomPaint(painter: _WheelPainter()),
                ),
              ),
              // Pointer.
              const Icon(Icons.arrow_drop_down,
                  color: AppTheme.gold, size: 36),
              Center(
                child: Container(
                  width: 56,
                  height: 56,
                  decoration: const BoxDecoration(
                    color: AppTheme.gold,
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: const Text('🪙',
                      style: TextStyle(fontSize: 26)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (_result != null)
            Text(_result!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    color: AppTheme.gold, fontWeight: FontWeight.bold))
          else if (_error != null)
            Text(_error!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppTheme.red))
          else
            Text(tr('spin_tap'),
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppTheme.cream)),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(_spun ? tr('back') : tr('spin'),
              style: const TextStyle(color: AppTheme.muted)),
        ),
        ElevatedButton(
          onPressed: (_spinning || _spun) ? null : _spin,
          child: Text(_spinning ? '…' : tr('spin')),
        ),
      ],
    );
  }
}

class _WheelPainter extends CustomPainter {
  static const List<Color> _colors = [
    Color(0xFFF5C542),
    Color(0xFF0B6B3A),
    Color(0xFFE53935),
    Color(0xFF1E88E5),
    Color(0xFF6A1B9A),
    Color(0xFFEF6C00),
    Color(0xFF00838F),
    Color(0xFFAD1457),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;
    final paint = Paint()..style = PaintingStyle.fill;
    for (var i = 0; i < 8; i++) {
      paint.color = _colors[i];
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        i * math.pi / 4,
        math.pi / 4,
        true,
        paint,
      );
    }
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..color = const Color(0xFFF5C542)
      ..strokeWidth = 4;
    canvas.drawCircle(center, radius - 2, ring);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class LobbyScreen extends StatefulWidget {
  const LobbyScreen({super.key});

  @override
  State<LobbyScreen> createState() => _LobbyScreenState();
}

class _LobbyScreenState extends State<LobbyScreen> {
  int _navIndex = 0;
  int _walletTransferable = 0;
  bool _bonusBusy = false;
  String _category = 'all';

  /// Live player counts on the playable tiles; null = fetch failed,
  /// count is hidden instead of showing a wrong 0.
  int? _tpLive;
  int? _dtLive;
  int? _abLive;

  @override
  void initState() {
    super.initState();
    _refreshWallet();
    _refreshLive();
  }

  Future<void> _refreshWallet() async {
    try {
      final data = await ApiClient.instance.wallet();
      if (!mounted) return;
      setState(() {
        _walletTransferable =
            (data['transferable'] as num?)?.toInt() ?? 0;
      });
    } catch (_) {
      // Wallet pill stays at 0; the Wallet screen will surface the error.
    }
  }

  int? _countFrom(dynamic v) {
    if (v is List) return v.length;
    if (v is num) return v.toInt();
    return int.tryParse(v.toString());
  }

  /// Player count inside a live-table response (may be wrapped).
  int? _tablePlayers(Map<String, dynamic> data) {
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
    for (final key in ['players', 'playerCount', 'playersCount', 'livePlayers']) {
      final c = _countFrom(table[key]);
      if (c != null) return c;
    }
    return null;
  }

  Future<void> _refreshLive() async {
    // Teen Patti: total players across all tiers.
    try {
      final data = await ApiClient.instance.listTiers();
      final tiers = data['tiers'];
      if (mounted && tiers is List) {
        var total = 0;
        var sawField = false;
        for (final t in tiers) {
          if (t is! Map) continue;
          for (final key in ['players', 'playerCount', 'livePlayers', 'playing', 'totalPlayers']) {
            final c = _countFrom(t[key]);
            if (c != null) {
              total += c;
              sawField = true;
              break;
            }
          }
        }
        if (mounted) setState(() => _tpLive = sawField ? total : null);
      }
    } catch (_) {
      // Leave _tpLive as-is (null hides the count).
    }
    // Dragon Tiger + Andar Bahar live tables.
    try {
      final dt = await ApiClient.instance.dtLive();
      if (mounted) setState(() => _dtLive = _tablePlayers(dt));
    } catch (_) {}
    try {
      final ab = await ApiClient.instance.abLive();
      if (mounted) setState(() => _abLive = _tablePlayers(ab));
    } catch (_) {}
  }

  int? _liveCountFor(_GameTile tile) {
    switch (tile.en) {
      case 'Teen Patti':
        return _tpLive;
      case 'Dragon VS Tiger':
        return _dtLive;
      case 'Andar Bahar':
        return _abLive;
      default:
        return null;
    }
  }

  void _snack(String msg) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(msg)));
  }

  void _open(Widget screen) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => screen))
        .then((_) {
      _refreshWallet();
      _refreshLive();
    });
  }

  void _onTileTap(_GameTile tile) {
    if (!tile.playable) {
      _snack('${tile.en} — ${tr('coming_soon')}');
      return;
    }
    switch (tile.en) {
      case 'Teen Patti':
        // Board selection FIRST — never straight to a table.
        _open(const BoardSelectionScreen());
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
      _snack(tr('daily_bonus_got', {
        'bonus': fmtNum(bonus),
        'streak': fmtNum(streak),
      }));
      await _refreshWallet();
    } catch (e) {
      _snack(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _bonusBusy = false);
    }
  }

  /// The spin wheel's single daily-bonus call; returns the message
  /// the dialog shows.
  Future<String> _spinBonus() async {
    final data = await ApiClient.instance.dailyBonus();
    final bonus = (data['bonus'] as num?)?.toInt() ?? 0;
    final streak = (data['streak'] as num?)?.toInt() ?? 0;
    await _refreshWallet();
    return tr('daily_bonus_got', {
      'bonus': fmtNum(bonus),
      'streak': fmtNum(streak),
    });
  }

  void _showSpinDialog() {
    showDialog(
      context: context,
      builder: (_) => _SpinWheelDialog(onSpin: _spinBonus),
    );
  }

  void _onNavTap(int index) {
    if (index == 2) {
      // Tournament is not built yet — demo shows a coming-soon toast.
      _snack('${tr('tournament')} — ${tr('coming_soon')}');
      return;
    }
    setState(() => _navIndex = index);
    switch (index) {
      case 0:
        break; // Already on Lobby.
      case 1:
        _open(const WalletScreen());
        break;
      case 3:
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

  Widget _categoryChip(String id, String label) {
    final selected = _category == id;
    return ChoiceChip(
      label: Text(
        label,
        style: TextStyle(
          color: selected ? Colors.black : AppTheme.cream,
          fontWeight: FontWeight.bold,
        ),
      ),
      selected: selected,
      selectedColor: AppTheme.gold,
      backgroundColor: AppTheme.cardBg,
      side: BorderSide(
          color: selected ? AppTheme.gold : AppTheme.goldDark),
      onSelected: (_) => setState(() => _category = id),
    );
  }

  /// Gold banner card (demo parity): cards + coin stacks, "Teen Patti"
  /// heading, Bengali subtitle, gold Play Now button -> board selection.
  Widget _buildBanner() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFF5C542), Color(0xFFC9920E)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: AppTheme.gold.withValues(alpha: 0.35),
            blurRadius: 14,
            spreadRadius: 1,
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Teen Patti',
                  style: TextStyle(
                    color: Colors.black,
                    fontWeight: FontWeight.bold,
                    fontSize: 24,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  tr('banner_sub'),
                  style: const TextStyle(color: Colors.black87, fontSize: 13),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: 150,
                  child: ElevatedButton(
                    onPressed: () =>
                        _open(const BoardSelectionScreen(initialTier: 'green')),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.black,
                      foregroundColor: AppTheme.gold,
                    ),
                    child: Text(tr('play_now')),
                  ),
                ),
              ],
            ),
          ),
          const Column(
            children: [
              Text('♠♥♦♣', style: TextStyle(fontSize: 30)),
              SizedBox(height: 4),
              Text('🪙🪙🪙', style: TextStyle(fontSize: 22)),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = ApiClient.instance.currentUser;
    final username = (user?['username'] ?? 'Guest').toString();
    final userId = user?['id'];
    final visibleTiles = _category == 'all'
        ? _tiles
        : _tiles.where((t) => t.cat == _category).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(tr('lobby_title')),
        actions: [
          IconButton(
            icon: const Icon(Icons.notifications, color: AppTheme.gold),
            onPressed: () => _snack(tr('coming_soon')),
            tooltip: tr('coming_soon'),
          ),
          const Padding(
            padding: EdgeInsets.only(right: 8),
            child: Center(child: LangToggle()),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: GestureDetector(
              onTap: () => _open(const WalletScreen()),
              child: CoinPill(amount: _walletTransferable),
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
                        userId == null
                            ? (user?['role'] ?? 'player').toString()
                            : '${(user?['role'] ?? 'player')} · ID $userId',
                        style: const TextStyle(color: AppTheme.muted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: GoldButton(
                    label: _bonusBusy ? '…' : tr('daily_bonus'),
                    onPressed: _bonusBusy ? null : _dailyBonus,
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  width: 130,
                  child: GoldButton(
                    label: '🎡 ${tr('spin_title')}',
                    secondary: true,
                    onPressed: _showSpinDialog,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            _buildBanner(),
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
              child: Text(
                tr('promo'),
                style: const TextStyle(
                  color: Colors.black,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: 14),
            SectionTitle(title: tr('games')),
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _categoryChip('all', tr('cat_all')),
                  const SizedBox(width: 8),
                  _categoryChip('card', tr('cat_card')),
                  const SizedBox(width: 8),
                  _categoryChip('casino', tr('cat_casino')),
                  const SizedBox(width: 8),
                  _categoryChip('fun', tr('cat_fun')),
                ],
              ),
            ),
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
              itemCount: visibleTiles.length,
              itemBuilder: (_, i) {
                final tile = visibleTiles[i];
                final liveCount =
                    tile.playable ? _liveCountFor(tile) : null;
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
                                Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Text(
                                    tr('play'),
                                    style: const TextStyle(
                                      color: AppTheme.gold,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        if (tile.playable && liveCount != null)
                          Positioned(
                            top: 6,
                            left: 6,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: Colors.black54,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const _LiveDot(),
                                  const SizedBox(width: 4),
                                  Text(
                                    fmtNum(liveCount),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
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
                              child: Text(
                                tr('coming_soon'),
                                style: const TextStyle(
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
                _smallButton(tr('email'), () => _snack(tr('email_value'))),
                const SizedBox(width: 8),
                _smallButton(tr('support'), () => _snack(tr('support_soon'))),
                const SizedBox(width: 8),
                _smallButton(tr('setting'), () => _open(const ProfileScreen())),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                _smallButton(tr('rules'), () => _snack(tr('rules_hint'))),
                const SizedBox(width: 8),
                _smallButton(tr('refer_earn'), () => _open(const ProfileScreen())),
                const SizedBox(width: 8),
                _smallButton(tr('get_chips'), () => _open(const WalletScreen())),
              ],
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _navIndex,
        onTap: _onNavTap,
        items: [
          BottomNavigationBarItem(icon: const Icon(Icons.home), label: tr('lobby')),
          BottomNavigationBarItem(
              icon: const Icon(Icons.account_balance_wallet),
              label: tr('wallet')),
          BottomNavigationBarItem(
              icon: const Icon(Icons.emoji_events),
              label: tr('tournament')),
          BottomNavigationBarItem(
              icon: const Icon(Icons.person),
              label: tr('profile_referral')),
        ],
      ),
    );
  }
}
