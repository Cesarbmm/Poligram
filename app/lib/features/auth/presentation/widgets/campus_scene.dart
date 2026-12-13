import 'package:material_ui/material_ui.dart';

import 'entry_ui.dart';

/// The original prototype contains a 3 × 2 atlas of illustrated students.
class Portrait extends StatelessWidget {
  const Portrait(this.index, this.size, {super.key});
  final int index;
  final double size;
  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: ClipRect(
      child: OverflowBox(
        minWidth: 3 * size,
        maxWidth: 3 * size,
        minHeight: 2 * size,
        maxHeight: 2 * size,
        alignment: Alignment((index % 3) - 1.0, index < 3 ? -1 : 1),
        child: Image.asset(
          'assets/brand/student-portraits.png',
          cacheWidth: 1050,
          fit: BoxFit.cover,
          excludeFromSemantics: true,
        ),
      ),
    ),
  );
}

class CampusScene extends StatelessWidget {
  const CampusScene({super.key});
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    const bg = Color(0xff0047ff);
    Widget face(int id, double x, double y, double size, double tilt) =>
        Positioned(
          left: x,
          top: y,
          child: Transform.rotate(
            angle: tilt,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(size * .32),
                boxShadow: [
                  BoxShadow(
                    color: c.shadow.withValues(alpha: .14),
                    blurRadius: 12,
                    offset: const Offset(0, 5),
                  ),
                ],
              ),
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(size * .28),
                  child: Portrait(id, size),
                ),
              ),
            ),
          ),
        );
    Widget badge(
      IconData icon,
      double x,
      double y,
      double angle,
      Color color,
      Color ink,
    ) => Positioned(
      left: x,
      top: y,
      child: Transform.rotate(
        angle: angle,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: bg, width: 3),
          ),
          child: SizedBox.square(
            dimension: 48,
            child: Icon(icon, size: 24, color: ink),
          ),
        ),
      ),
    );
    return ExcludeSemantics(
      child: Rise(
        duration: 540,
        child: FittedBox(
          fit: BoxFit.contain,
          child: SizedBox(
            width: 320,
            height: 224,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(child: CustomPaint(painter: _Trail(c))),
                face(0, 8, 72, 102, -.17),
                face(4, 201, 33, 104, .16),
                face(3, 89, 40, 127, -.045),
                badge(
                  Icons.headphones_rounded,
                  57,
                  24,
                  -.20,
                  const Color(0xff83dcff),
                  const Color(0xff0c162d),
                ),
                badge(
                  Icons.favorite_rounded,
                  190,
                  146,
                  .21,
                  c.secondary,
                  Colors.white,
                ),
                badge(
                  Icons.bolt_rounded,
                  265,
                  130,
                  -.13,
                  c.tertiary,
                  c.onTertiary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Trail extends CustomPainter {
  _Trail(this.c);
  final ColorScheme c;
  @override
  void paint(Canvas canvas, Size size) {
    final orbit = Path()
      ..moveTo(13, 123)
      ..cubicTo(-34, 272, 333, 186, 302, 63)
      ..cubicTo(280, -49, 56, 72, 13, 123);
    final line = Paint()
      ..color = Colors.white.withValues(alpha: .72)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round;
    for (final m in orbit.computeMetrics()) {
      for (double i = 0; i < m.length; i += 10) {
        canvas.drawPath(m.extractPath(i, i + 4), line);
      }
    }
    for (final (x, y, r, color) in [
      (28.0, 48.0, 10.0, c.tertiary),
      (185.0, 18.0, 13.0, Colors.white),
      (84.0, 191.0, 10.0, c.tertiary),
    ]) {
      canvas.drawPath(
        Path()
          ..moveTo(x, y - r)
          ..quadraticBezierTo(x, y, x + r, y)
          ..quadraticBezierTo(x, y, x, y + r)
          ..quadraticBezierTo(x, y, x - r, y)
          ..quadraticBezierTo(x, y, x, y - r),
        Paint()..color = color,
      );
    }
    canvas.drawCircle(const Offset(127, 25), 4, Paint()..color = c.secondary);
    canvas.drawCircle(const Offset(257, 175), 5, Paint()..color = c.primary);
  }

  @override
  bool shouldRepaint(_Trail oldDelegate) => c != oldDelegate.c;
}
