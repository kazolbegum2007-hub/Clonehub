import 'package:flutter/material.dart';

/// A visual-only, non-wagering preview of a modern three-card table.
/// It intentionally has no wallet, stake, pot, or server action hooks.
class ModernThreeCardPreview extends StatelessWidget {
  const ModernThreeCardPreview({super.key});

  static const _purple = Color(0xFF7B19FF);
  static const _deep = Color(0xFF17002F);
  static const _gold = Color(0xFFFFC642);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _deep,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth;
          final h = constraints.maxHeight;
          final compact = w < 380;
          return Stack(
            fit: StackFit.expand,
            children: [
              const _LoungeBackground(),
              Positioned(
                top: h * .285,
                left: w * .015,
                width: w * .97,
                height: h * .535,
                child: const _PurpleTable(),
              ),
              SafeArea(
                child: Column(
                  children: [
                    _topBar(compact),
                    SizedBox(height: h * .025),
                    _brand(compact),
                    const Spacer(),
                    _bottomActions(compact),
                    const SizedBox(height: 12),
                    _socialBar(compact),
                    const SizedBox(height: 10),
                  ],
                ),
              ),
              _seat(w * .5 - 70, h * .285, 'Rafiq007', '1,250', true, compact),
              _seat(w * .035, h * .455, 'Mitu123', '980', false, compact),
              _seat(w - (compact ? 118 : 142), h * .455, 'ArifKing', '1,100', false, compact),
              _seat(w * .5 - 73, h * .665, 'You', '1,500', true, compact),
              Positioned(
                left: w * .23,
                right: w * .23,
                top: h * .485,
                child: _centreArea(compact),
              ),
              Positioned(
                left: w * .5 - (compact ? 94 : 112),
                top: h * .695,
                child: _playingCards(compact),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _topBar(bool compact) => Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
        child: Row(
          children: [
            _roundIcon(Icons.menu, 44),
            const SizedBox(width: 8),
            Expanded(child: _topPill(Icons.people_alt_rounded, 'Players', '4')),
            const SizedBox(width: 6),
            Expanded(child: _topPill(Icons.stars_rounded, 'Points', '240')),
            const SizedBox(width: 6),
            _roundIcon(Icons.volume_up_rounded, 42),
            const SizedBox(width: 6),
            _roundIcon(Icons.settings_rounded, 42),
          ],
        ),
      );

  Widget _topPill(IconData icon, String title, String value) => Container(
        height: 43,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          color: const Color(0xDD16052F),
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: _purple, width: 1.5),
          boxShadow: const [BoxShadow(color: Color(0x887A19FF), blurRadius: 12)],
        ),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(icon, color: Colors.white, size: 20),
          const SizedBox(width: 5),
          Flexible(child: Text('$title: $value', maxLines: 1, overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700))),
        ]),
      );

  Widget _roundIcon(IconData icon, double size) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: const Color(0xDD200044),
          shape: BoxShape.circle,
          border: Border.all(color: _purple, width: 2),
          boxShadow: const [BoxShadow(color: Color(0x887A19FF), blurRadius: 12)],
        ),
        child: Icon(icon, color: Colors.white, size: size * .55),
      );

  Widget _brand(bool compact) => Column(
        children: [
          Row(mainAxisAlignment: MainAxisAlignment.center, children: const [
            _MiniCardFace(rank: 'A', suit: '♥', red: true, tilt: -.18),
            SizedBox(width: 3),
            _MiniCardFace(rank: 'A', suit: '♠', red: false, tilt: 0),
            SizedBox(width: 3),
            _MiniCardFace(rank: 'A', suit: '♣', red: false, tilt: .18),
          ]),
          const SizedBox(height: 1),
          Container(
            padding: EdgeInsets.symmetric(horizontal: compact ? 24 : 34, vertical: 5),
            decoration: BoxDecoration(
              color: const Color(0xEE19002F),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: const Color(0xFFFF3B9D), width: 2),
              boxShadow: const [BoxShadow(color: Color(0xFFFF168C), blurRadius: 16)],
            ),
            child: Text('THREE  •  CLUB', style: TextStyle(
              color: _gold, fontSize: compact ? 19 : 23, fontWeight: FontWeight.w900,
              letterSpacing: 1.4, shadows: const [Shadow(color: Colors.black, blurRadius: 5, offset: Offset(2, 3))],
            )),
          ),
        ],
      );

  Widget _seat(double left, double top, String name, String points, bool active, bool compact) =>
      Positioned(
        left: left,
        top: top,
        width: compact ? 118 : 142,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(colors: [_gold, _purple, Color(0xFFFF43C8)]),
                boxShadow: [BoxShadow(color: active ? _gold : _purple, blurRadius: 13)],
              ),
              child: CircleAvatar(
                radius: compact ? 22 : 27,
                backgroundColor: const Color(0xFF39205D),
                child: Icon(name == 'You' ? Icons.person : Icons.face_rounded,
                    size: compact ? 27 : 32, color: Colors.white),
              ),
            ),
            const SizedBox(height: 3),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xE916032D),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: active ? _gold : _purple, width: 1.2),
              ),
              child: Column(children: [
                Text(name, maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
                Text('✦ $points pts', style: const TextStyle(color: _gold, fontSize: 10, fontWeight: FontWeight.w800)),
              ]),
            ),
            const SizedBox(height: 3),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: List.generate(3, (_) =>
              Padding(padding: const EdgeInsets.symmetric(horizontal: 1), child: _CardBack(width: compact ? 24 : 29, height: compact ? 36 : 43)))),
          ],
        ),
      );

  Widget _centreArea(bool compact) => Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
            decoration: BoxDecoration(color: const Color(0xCC18002D), borderRadius: BorderRadius.circular(18),
              border: Border.all(color: _gold.withOpacity(.8))),
            child: const Text('ROUND  04  •  PRACTICE', style: TextStyle(color: _gold, fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1)),
          ),
          const SizedBox(height: 13),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Column(children: [const _CardBack(width: 66, height: 92), const SizedBox(height: 5), _smallLabel('CARD DECK')]),
            SizedBox(width: compact ? 22 : 36),
            Column(children: [const _MiniCardFace(rank: 'Q', suit: '♥', red: true, tilt: 0, large: true), const SizedBox(height: 5), _smallLabel('OPEN CARD')]),
          ]),
        ],
      );

  Widget _smallLabel(String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration: BoxDecoration(color: const Color(0xCC16002C), borderRadius: BorderRadius.circular(12)),
        child: Text(text, style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold, letterSpacing: .5)),
      );

  Widget _playingCards(bool compact) => Row(children: const [
    _MiniCardFace(rank: 'A', suit: '♠', red: false, tilt: -.08, large: true),
    _MiniCardFace(rank: 'K', suit: '♥', red: true, tilt: 0, large: true),
    _MiniCardFace(rank: 'Q', suit: '♣', red: false, tilt: .08, large: true),
  ]);

  Widget _bottomActions(bool compact) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Row(children: [
          _action('Arrange', Icons.auto_awesome, const Color(0xFF7619FF)),
          const SizedBox(width: 8),
          _action('Reveal', Icons.visibility_rounded, const Color(0xFF087BFF)),
          const SizedBox(width: 8),
          _action('Next', Icons.arrow_forward_rounded, const Color(0xFF00A96B)),
        ]),
      );

  Widget _action(String label, IconData icon, Color color) => Expanded(
        child: Container(
          height: 54,
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: [color, color.withOpacity(.72)]),
            borderRadius: BorderRadius.circular(17),
            border: Border.all(color: Colors.white.withOpacity(.6), width: 1.2),
            boxShadow: [BoxShadow(color: color.withOpacity(.55), blurRadius: 13, offset: const Offset(0, 4))],
          ),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, color: Colors.white, size: 19),
            Text(label, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w900)),
          ]),
        ),
      );

  Widget _socialBar(bool compact) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          _socialPill(Icons.chat_bubble_rounded, 'Chat'),
          _socialPill(Icons.emoji_emotions_rounded, 'Emoji'),
        ]),
      );

  Widget _socialPill(IconData icon, String label) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        decoration: BoxDecoration(color: const Color(0xE916032D), borderRadius: BorderRadius.circular(25),
          border: Border.all(color: _purple, width: 1.5), boxShadow: const [BoxShadow(color: Color(0x887A19FF), blurRadius: 12)]),
        child: Row(children: [Icon(icon, color: Colors.white, size: 19), const SizedBox(width: 7),
          Text(label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12))]),
      );
}

class _PurpleTable extends StatelessWidget {
  const _PurpleTable();
  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      borderRadius: const BorderRadius.all(Radius.elliptical(240, 180)),
      gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
        colors: [Color(0xFFFFD45B), Color(0xFF8E3DFF), Color(0xFFFFC342), Color(0xFF4D147F)]),
      boxShadow: const [BoxShadow(color: Color(0xFFFFB52E), blurRadius: 23, spreadRadius: 2), BoxShadow(color: Colors.black87, blurRadius: 20, offset: Offset(0, 15))],
    ),
    padding: const EdgeInsets.all(7),
    child: Container(
      decoration: BoxDecoration(
        borderRadius: const BorderRadius.all(Radius.elliptical(230, 170)),
        gradient: const RadialGradient(center: Alignment(.0, -.1), radius: 1.1,
          colors: [Color(0xFF5E13A7), Color(0xFF31045D), Color(0xFF17002D)]),
        border: Border.all(color: const Color(0xFFFFD56C), width: 2),
        boxShadow: const [BoxShadow(color: Color(0xAA9E25FF), blurRadius: 20, spreadRadius: -4)],
      ),
      child: Center(child: Opacity(opacity: .13, child: Icon(Icons.spa_rounded, size: 112, color: Colors.white))),
    ),
  );
}

class _LoungeBackground extends StatelessWidget {
  const _LoungeBackground();
  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.expand, children: [
    const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
      colors: [Color(0xFF31005D), Color(0xFF120022), Color(0xFF260047)]))),
    Positioned(top: 70, left: -50, child: _glow(150, const Color(0xFF7523FF))),
    Positioned(top: 110, right: -45, child: _glow(150, const Color(0xFFFF3BAA))),
    Positioned(bottom: 30, left: 30, child: _glow(120, const Color(0xFF5D13FF))),
    Positioned(bottom: 10, right: 10, child: _glow(130, const Color(0xFF9A26FF))),
  ]);
  Widget _glow(double size, Color color) => Container(width: size, height: size,
    decoration: BoxDecoration(shape: BoxShape.circle, color: color.withOpacity(.16),
      boxShadow: [BoxShadow(color: color.withOpacity(.55), blurRadius: 55, spreadRadius: 22)]));
}

class _CardBack extends StatelessWidget {
  const _CardBack({required this.width, required this.height});
  final double width;
  final double height;
  @override
  Widget build(BuildContext context) => Container(
    width: width, height: height,
    decoration: BoxDecoration(borderRadius: BorderRadius.circular(6),
      gradient: const LinearGradient(colors: [Color(0xFF167BFF), Color(0xFF0735A5)]),
      border: Border.all(color: Colors.white, width: 1.4),
      boxShadow: const [BoxShadow(color: Color(0xAA168BFF), blurRadius: 5)]),
    child: Container(margin: const EdgeInsets.all(3), decoration: BoxDecoration(border: Border.all(color: Colors.white70), borderRadius: BorderRadius.circular(4)),
      child: const Center(child: Icon(Icons.diamond_rounded, color: Colors.white, size: 15))),
  );
}

class _MiniCardFace extends StatelessWidget {
  const _MiniCardFace({required this.rank, required this.suit, required this.red, required this.tilt, this.large = false});
  final String rank;
  final String suit;
  final bool red;
  final double tilt;
  final bool large;
  @override
  Widget build(BuildContext context) {
    final width = large ? 58.0 : 38.0;
    final height = large ? 88.0 : 54.0;
    return Transform.rotate(angle: tilt, child: Container(
      width: width, height: height,
      margin: const EdgeInsets.symmetric(horizontal: 1),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: const Color(0xFFFFFEFC), borderRadius: BorderRadius.circular(7),
        border: Border.all(color: Colors.white, width: 1), boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 5, offset: Offset(1, 3))]),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(rank, style: TextStyle(color: red ? Colors.red : Colors.black, fontSize: large ? 17 : 13, fontWeight: FontWeight.w900, height: .95)),
        Text(suit, style: TextStyle(color: red ? Colors.red : Colors.black, fontSize: large ? 16 : 12, height: .9)),
        Expanded(child: Center(child: Text(suit, style: TextStyle(color: red ? Colors.red : Colors.black, fontSize: large ? 34 : 21)))),
      ]),
    ));
  }
}
