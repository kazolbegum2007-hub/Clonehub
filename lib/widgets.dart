import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'i18n.dart';
import 'theme.dart';

/// Original Flutter-drawn widgets — no image assets, no copied art.

/// A playing card. `card` is `{rank, suit, label, red}` from the API, or
/// null for an empty slot. Face-down shows a red/gold patterned back.
class PlayingCard extends StatelessWidget {
  const PlayingCard({
    super.key,
    this.card,
    this.faceDown = false,
    this.width = 54,
    this.height = 78,
  });

  final Map<String, dynamic>? card;
  final bool faceDown;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    if (faceDown || card == null) {
      return Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFFB71C1C), Color(0xFF7F0000)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppTheme.gold, width: 1.5),
        ),
        child: Center(
          child: Text(
            '♠',
            style: TextStyle(
              color: AppTheme.gold.withValues(alpha: 0.85),
              fontSize: height * 0.42,
            ),
          ),
        ),
      );
    }

    final isRed = card!['red'] == true;
    final rank = (card!['rank'] ?? card!['label'] ?? '?').toString();
    final suit = (card!['suit'] ?? '').toString();
    final color = isRed ? AppTheme.red : Colors.black87;

    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey.shade300),
        boxShadow: const [
          BoxShadow(color: Colors.black26, blurRadius: 3, offset: Offset(0, 2)),
        ],
      ),
      padding: const EdgeInsets.all(4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            rank,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.bold,
              fontSize: 15,
              height: 1,
            ),
          ),
          Expanded(
            child: Center(
              child: Text(
                suit,
                style: TextStyle(color: color, fontSize: height * 0.32),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Circular poker chip with a dashed white edge and a value label.
class PokerChip extends StatelessWidget {
  const PokerChip({
    super.key,
    required this.value,
    this.selected = false,
    this.onTap,
  });

  final int value;
  final bool selected;
  final VoidCallback? onTap;

  Color get _color {
    if (value >= 1000) return Colors.black87;
    if (value >= 500) return const Color(0xFF6A1B9A);
    if (value >= 100) return AppTheme.red;
    if (value >= 50) return AppTheme.blue;
    return const Color(0xFF2E7D32);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 56,
        height: 56,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: _color,
          border: Border.all(
            color: selected ? AppTheme.gold : Colors.white,
            width: selected ? 3 : 2,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: AppTheme.gold.withValues(alpha: 0.7),
                    blurRadius: 10,
                    spreadRadius: 1,
                  ),
                ]
              : null,
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.85),
                  width: 1.5,
                  style: BorderStyle.solid,
                ),
              ),
            ),
            // Dashed-edge effect: 6 small white ticks around the rim.
            ...List.generate(6, (i) {
              final angle = i * 60 * math.pi / 180;
              return Transform.translate(
                offset: Offset(23 * math.cos(angle), 23 * math.sin(angle)),
                child: Container(width: 5, height: 5, color: Colors.white),
              );
            }),
            Text(
              '$value',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Circle avatar with the user's initials on a gold gradient.
class AvatarCircle extends StatelessWidget {
  const AvatarCircle({
    super.key,
    required this.name,
    this.size = 44,
    this.goldRing = false,
    this.purpleRing = false,
  });

  final String name;
  final double size;
  final bool goldRing;
  final bool purpleRing;

  String get _initials {
    final parts =
        name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) {
      final p = parts.first;
      return p.substring(0, p.length >= 2 ? 2 : 1).toUpperCase();
    }
    return (parts[0][0] + parts[1][0]).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const LinearGradient(
          colors: [AppTheme.gold, AppTheme.goldDark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: goldRing || purpleRing
            ? Border.all(
                color: purpleRing ? AppTheme.purpleRing : AppTheme.gold,
                width: 2)
            : null,
        boxShadow: goldRing
            ? [
                BoxShadow(
                  color: AppTheme.gold.withValues(alpha: 0.5),
                  blurRadius: 8,
                ),
              ]
            : null,
      ),
      alignment: Alignment.center,
      child: Text(
        _initials,
        style: TextStyle(
          color: Colors.black,
          fontWeight: FontWeight.bold,
          fontSize: size * 0.36,
        ),
      ),
    );
  }
}

/// Primary gold button (or a dark secondary variant).
class GoldButton extends StatelessWidget {
  const GoldButton({
    super.key,
    required this.label,
    this.onPressed,
    this.secondary = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool secondary;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor:
              secondary ? AppTheme.cardBg : AppTheme.gold,
          foregroundColor:
              secondary ? AppTheme.gold : Colors.black,
          side: secondary
              ? const BorderSide(color: AppTheme.gold)
              : null,
        ),
        child: Text(label),
      ),
    );
  }
}

/// Gold section heading with a small underline bar.
class SectionTitle extends StatelessWidget {
  const SectionTitle({super.key, required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: AppTheme.gold,
            fontWeight: FontWeight.bold,
            fontSize: 17,
          ),
        ),
        const SizedBox(height: 4),
        Container(width: 42, height: 3, color: AppTheme.gold),
      ],
    );
  }
}

/// Gold coin pill showing a balance amount (tap target in the AppBar).
class CoinPill extends StatelessWidget {
  const CoinPill({super.key, required this.amount});

  final int amount;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: AppTheme.cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.gold),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('🪙', style: TextStyle(fontSize: 14)),
          const SizedBox(width: 6),
          Text(
            fmtNum(amount),
            style: const TextStyle(
              color: AppTheme.gold,
              fontWeight: FontWeight.bold,
              fontSize: 15,
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// v2 cyan-table pieces (SellAnyCode-style look, all art drawn in Flutter
// or the generated casino-bg.jpg asset — no copied screenshots).
// ---------------------------------------------------------------------------

/// Casino-hall background: the generated `assets/casino-bg.jpg` under a
/// dark blue-black gradient overlay (60% top → 82% bottom, fallback
/// #04121c) so the image stays dim and the table dominates.
class CasinoBackground extends StatelessWidget {
  const CasinoBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Container(color: AppTheme.hallBg),
        Image.asset(
          'assets/casino-bg.jpg',
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) =>
              const SizedBox.shrink(),
        ),
        Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0x9904121C), Color(0xD104121C)],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
          ),
        ),
        child,
      ],
    );
  }
}

/// Large cyan/blue oval felt: radial gradient light sky → dark cyan,
/// 12px dark rim + cyan outline, faint rotated "TEEN PATTI" watermark.
class FeltTable extends StatelessWidget {
  const FeltTable({super.key, this.child, this.watermark = 'TEEN PATTI'});

  final Widget? child;
  final String watermark;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        borderRadius: BorderRadius.all(Radius.elliptical(220, 160)),
        border: Border.fromBorderSide(
            BorderSide(color: AppTheme.feltCyanOutline, width: 2)),
        boxShadow: [
          BoxShadow(color: Colors.black54, blurRadius: 18, spreadRadius: 2),
        ],
      ),
      child: Container(
        decoration: const BoxDecoration(
          borderRadius: BorderRadius.all(Radius.elliptical(220, 160)),
          gradient: RadialGradient(
            colors: [
              AppTheme.feltCyanLight,
              AppTheme.feltCyanMid,
              AppTheme.feltCyan,
              AppTheme.feltCyanDark,
              AppTheme.feltCyanDeep,
            ],
            center: Alignment.center,
            radius: 0.9,
          ),
          border: Border.fromBorderSide(
              BorderSide(color: AppTheme.feltRim, width: 12)),
        ),
        child: Stack(
          children: [
            Center(
              child: Transform.rotate(
                angle: -9 * math.pi / 180,
                child: Text(
                  watermark,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.17),
                    fontSize: 32,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 6,
                  ),
                ),
              ),
            ),
            if (child != null) child!,
          ],
        ),
      ),
    );
  }
}

/// Drawn dealer figure (dark suit, white shirt, red bow-tie) with a
/// gold TIP tag to its right. No photo, no copied art.
class DealerFigure extends StatelessWidget {
  const DealerFigure({super.key, this.onTip, this.size = 92});

  final VoidCallback? onTip;
  final double size;

  @override
  Widget build(BuildContext context) {
    final head = size * 0.34;
    final bodyW = size * 0.72;
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Head: skin-tone circle, dark hair cap, two eyes.
            SizedBox(
              width: head,
              height: head,
              child: Stack(
                children: [
                  Container(
                    decoration: const BoxDecoration(
                      color: Color(0xFFF1C27D),
                      shape: BoxShape.circle,
                    ),
                  ),
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    height: head * 0.42,
                    child: Container(
                      decoration: const BoxDecoration(
                        color: Color(0xFF1B2436),
                        borderRadius: BorderRadius.only(
                          topLeft: Radius.circular(40),
                          topRight: Radius.circular(40),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: head * 0.52,
                    left: head * 0.24,
                    child: Container(
                        width: 3, height: 3, color: Colors.black87),
                  ),
                  Positioned(
                    top: head * 0.52,
                    right: head * 0.24,
                    child: Container(
                        width: 3, height: 3, color: Colors.black87),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 2),
            // Body: dark suit, white shirt triangle, red bow-tie.
            SizedBox(
              width: bodyW,
              height: size * 0.42,
              child: Stack(
                alignment: Alignment.topCenter,
                children: [
                  Container(
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF232F45), Color(0xFF131A29)],
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                      ),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.white24),
                    ),
                  ),
                  ClipPath(
                    clipper: _TriangleClipper(),
                    child: Container(
                      width: 22,
                      height: 20,
                      color: Colors.white,
                    ),
                  ),
                  Positioned(
                    top: 16,
                    child: Container(
                      width: 18,
                      height: 8,
                      decoration: BoxDecoration(
                        color: AppTheme.red,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(width: 4),
        GestureDetector(
          onTap: onTip,
          child: Container(
            margin: const EdgeInsets.only(top: 6),
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [AppTheme.gold, AppTheme.goldDark],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.white70),
            ),
            child: Text(
              tr('tip'),
              style: const TextStyle(
                color: Colors.black,
                fontSize: 10,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _TriangleClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    return Path()
      ..moveTo(size.width / 2, size.height)
      ..lineTo(0, 0)
      ..lineTo(size.width, 0)
      ..close();
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

/// Empty seat: gold radial-gradient circle with a white "+" and an
/// orange gradient INVITE pill below it.
class InviteSeat extends StatelessWidget {
  const InviteSeat({super.key, this.onTap, this.size = 46});

  final VoidCallback? onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const RadialGradient(
                colors: [Color(0xFFFFE082), AppTheme.gold, AppTheme.goldDark],
                center: Alignment.center,
                radius: 0.85,
              ),
              border: Border.all(color: Colors.white, width: 2),
              boxShadow: const [
                BoxShadow(color: Colors.black45, blurRadius: 6),
              ],
            ),
            child: const Icon(Icons.add, color: Colors.white, size: 26),
          ),
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [AppTheme.inviteOrange, AppTheme.inviteOrangeDark],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              tr('invite'),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// One small dark chip with a white dashed-style rim.
class _MiniChip extends StatelessWidget {
  const _MiniChip({this.size = 34});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: const Color(0xFF1B2A4A),
        border: Border.all(color: Colors.white, width: 2),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: size * 0.62,
            height: size * 0.62,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                  color: Colors.white.withValues(alpha: 0.85), width: 1.5),
            ),
          ),
          ...List.generate(6, (i) {
            final angle = i * 60 * math.pi / 180;
            return Transform.translate(
              offset: Offset(
                  (size / 2 - 2) * math.cos(angle),
                  (size / 2 - 2) * math.sin(angle)),
              child: Container(width: 4, height: 4, color: Colors.white),
            );
          }),
        ],
      ),
    );
  }
}

/// Stack of 3 overlapping dark chips (table centre).
class ChipStack extends StatelessWidget {
  const ChipStack({super.key, this.size = 34});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size + 12,
      height: size + 14,
      child: Stack(
        children: [
          Positioned(top: 14, left: 0, child: _MiniChip(size: size)),
          Positioned(top: 7, left: 6, child: _MiniChip(size: size)),
          Positioned(top: 0, left: 12, child: _MiniChip(size: size)),
        ],
      ),
    );
  }
}

/// Centre cluster: chip stack beside a dark-navy pot pill with a cyan
/// border and the ৳ amount.
class PotCluster extends StatelessWidget {
  const PotCluster({super.key, required this.pot});

  final int pot;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const ChipStack(),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: const Color(0xFF0B1E33),
            borderRadius: BorderRadius.circular(20),
            border:
                Border.all(color: AppTheme.feltCyanOutline, width: 1.5),
          ),
          child: Text(
            '৳${fmtNum(pot)}',
            style: const TextStyle(
              color: AppTheme.cream,
              fontSize: 17,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }
}

/// Gold gradient Buy pill (৳ icon + Buy label). In the real app Buy
/// NEVER adds free coins — it opens the Wallet / dealer-buy screen.
class BuyPill extends StatelessWidget {
  const BuyPill({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [AppTheme.gold, AppTheme.goldDark],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white70),
          boxShadow: const [
            BoxShadow(color: Colors.black45, blurRadius: 5),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              '৳',
              style: TextStyle(
                  color: Colors.black,
                  fontSize: 14,
                  fontWeight: FontWeight.w900),
            ),
            const SizedBox(width: 4),
            Text(
              tr('buy'),
              style: const TextStyle(
                  color: Colors.black,
                  fontSize: 13,
                  fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ),
    );
  }
}

/// Round 32px semi-transparent dark button with a cyan border/icon
/// (camera / gear / chat at the top-right of the felt).
class TableRoundButton extends StatelessWidget {
  const TableRoundButton(
      {super.key, required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.black45,
          border: Border.all(color: AppTheme.feltCyanOutline, width: 1.2),
        ),
        child: Icon(icon, color: Colors.white, size: 17),
      ),
    );
  }
}

/// Table-info popup: dark teal card, cyan border, rounded 16px,
/// red-bordered ✕ close top-right, yellow title, 4 rows with cyan
/// values (Boot Value, Current Chaal, Pot, Players Seated x/6).
/// Closes on outside tap too (barrierDismissible).
class TableInfoPopup {
  static Future<void> show(
    BuildContext context, {
    required int boot,
    required int chaal,
    required int pot,
    required int seated,
  }) {
    return showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 28),
          child: Container(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
            decoration: BoxDecoration(
              color: const Color(0xFF07303F),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppTheme.feltCyanOutline, width: 1.5),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        tr('good_luck_cards'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: AppTheme.gold,
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    GestureDetector(
                      onTap: () => Navigator.of(dialogContext).pop(),
                      child: Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          border: Border.all(color: AppTheme.red, width: 1.5),
                          borderRadius: BorderRadius.circular(7),
                        ),
                        child: const Icon(Icons.close,
                            color: AppTheme.red, size: 16),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _row(tr('boot_value'), fmtCoins(boot)),
                _row(tr('current_chaal'), fmtCoins(chaal)),
                _row(tr('pot_label'), fmtCoins(pot)),
                _row(tr('seated'), '${fmtNum(seated)}/6'),
              ],
            ),
          ),
        );
      },
    );
  }

  static Widget _row(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: const TextStyle(color: Colors.white70, fontSize: 14)),
          Text(value,
              style: const TextStyle(
                color: AppTheme.feltCyanLight,
                fontSize: 14,
                fontWeight: FontWeight.bold,
              )),
        ],
      ),
    );
  }
}

/// Silver-gradient action button (dark text). Tones: silver (default),
/// red (Pack), green (Show), teal (Chaal — dark teal, white text).
/// A null onPressed renders at 38% opacity (insufficient coins).
enum SilverTone { silver, red, green, teal }

class SilverButton extends StatelessWidget {
  const SilverButton({
    super.key,
    required this.label,
    this.onPressed,
    this.tone = SilverTone.silver,
  });

  final String label;
  final VoidCallback? onPressed;
  final SilverTone tone;

  @override
  Widget build(BuildContext context) {
    final List<Color> colors;
    final Color textColor;
    switch (tone) {
      case SilverTone.red:
        colors = const [Color(0xFFEF5350), Color(0xFFC62828)];
        textColor = Colors.white;
      case SilverTone.green:
        colors = const [Color(0xFF66BB6A), Color(0xFF2E7D32)];
        textColor = Colors.white;
      case SilverTone.teal:
        colors = const [AppTheme.tealButton, AppTheme.tealDark];
        textColor = Colors.white;
      case SilverTone.silver:
        colors = const [AppTheme.silverLight, AppTheme.silverDark];
        textColor = const Color(0xFF1A2530);
    }
    return Opacity(
      opacity: onPressed == null ? 0.38 : 1.0,
      child: GestureDetector(
        onTap: onPressed,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: colors,
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: Colors.white54),
            boxShadow: const [
              BoxShadow(color: Colors.black45, blurRadius: 4),
            ],
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: textColor,
              fontSize: 13,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
    );
  }
}

/// Dark-teal CHAAL/Blind main button + silver "+" raise (×2) beside it.
/// Pass null onRaise to hide the raise button (bot table has no raise).
class ChaalCluster extends StatelessWidget {
  const ChaalCluster({
    super.key,
    required this.label,
    this.onChaal,
    this.onRaise,
  });

  final String label;
  final VoidCallback? onChaal;
  final VoidCallback? onRaise;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: SilverButton(
            label: label,
            tone: SilverTone.teal,
            onPressed: onChaal,
          ),
        ),
        if (onRaise != null) ...[
          const SizedBox(width: 6),
          SizedBox(
            width: 40,
            child: SilverButton(label: '+', onPressed: onRaise),
          ),
        ],
      ],
    );
  }
}
