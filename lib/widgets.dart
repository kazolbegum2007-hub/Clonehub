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
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppTheme.gold.withValues(alpha: .8), width: 1.2),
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
        borderRadius: BorderRadius.circular(12),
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
        width: 54,
        height: 54,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: _color,
          border: Border.all(
            color: selected ? AppTheme.gold : Colors.white.withValues(alpha: .72),
            width: selected ? 2.5 : 1.4,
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
  });

  final String name;
  final double size;
  final bool goldRing;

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
          colors: [Color(0xFFBBA7FF), Color(0xFF7657D8)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: goldRing
            ? Border.all(color: AppTheme.gold, width: 2)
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
              secondary ? AppTheme.cardBg : AppTheme.goldDark,
          foregroundColor:
              secondary ? AppTheme.gold : Colors.white,
          side: secondary
              ? BorderSide(color: AppTheme.gold.withValues(alpha: .65))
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
        Container(
          width: 34,
          height: 4,
          decoration: BoxDecoration(
            color: AppTheme.goldDark,
            borderRadius: BorderRadius.circular(99),
          ),
        ),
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
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.gold.withValues(alpha: .45)),
        boxShadow: [
          BoxShadow(color: AppTheme.goldDark.withValues(alpha: .12), blurRadius: 16, offset: const Offset(0, 5)),
        ],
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
