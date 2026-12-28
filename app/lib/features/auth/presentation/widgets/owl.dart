import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'art.dart';
import 'entry_theme.dart';

/// All coordinates in the illustration are in a 320 x 232 stage.
class OwlFlight extends StatefulWidget {
  const OwlFlight({super.key});
  @override
  State<OwlFlight> createState() => _OwlFlightState();
}

class _OwlFlightState extends State<OwlFlight>
    with SingleTickerProviderStateMixin {
  late final AnimationController clock = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2560),
  );
  bool started = false;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      clock.value = 1;
      started = true;
    } else if (!started) {
      started = true;
      clock.forward();
    }
  }

  @override
  void dispose() {
    clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: FittedBox(
      child: SizedBox(
        width: 320,
        height: 232,
        child: RepaintBoundary(
          child: AnimatedBuilder(
            animation: clock,
            builder: (context, _) {
              final t = clock.value;
              double span(double a, double b) =>
                  ((t - a) / (b - a)).clamp(0.0, 1.0);
              final enter = Curves.easeOutCubic.transform(span(0, .32));
              final orbit = Curves.easeInOutSine.transform(span(.13, .77));
              final a = orbit * math.pi * 2;
              final settle = Curves.easeOutBack.transform(span(.65, .95));
              final p = Offset(
                -76 + enter * 236 + math.sin(a) * 99,
                119 -
                    51 * math.sin(a / 2) * math.cos(a - .8) -
                    23 * (1 - enter) -
                    settle * 7,
              );
              final scale =
                  .54 + .12 * enter + .28 * settle - .13 * math.sin(a);
              final tilt = .12 * math.sin(a) - .15 * (1 - enter);
              final spread = Curves.easeOut.transform(span(.13, .22));
              final finish = Curves.easeInOut.transform(span(.655, .74));
              final flap =
                  (.4 + .6 * math.sin(t * math.pi * 13)) * (1 - span(.60, .76));
              final sparkle = Curves.easeOutBack.transform(span(.68, .93));
              Widget layer(Widget bird, double opacity) =>
                  Opacity(opacity: opacity, child: bird);
              return Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  Positioned.fill(
                    child: CustomPaint(painter: _Orbit(sparkle, orbit)),
                  ),
                  Transform.translate(
                    offset: p - const Offset(160, 116),
                    child: Transform.rotate(
                      angle: tilt,
                      child: Transform.scale(
                        scale: scale,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            if (spread < 1)
                              layer(
                                Image.asset(
                                  'assets/mascot/flight.png',
                                  width: 222,
                                ),
                                1 - spread,
                              ),
                            if (finish < 1)
                              layer(_FlyingBird(flap), spread * (1 - finish)),
                            layer(
                              Transform.rotate(
                                angle:
                                    -.10 *
                                    math.sin(span(.70, 1) * math.pi * 2) *
                                    (1 - span(.7, 1)),
                                child: Image.asset(
                                  'assets/mascot/cheer.png',
                                  height: 205,
                                ),
                              ),
                              finish,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    ),
  );
}

/// Pivot the flight feathers independently around the two shoulders.
/// The chest stays in front of the roots throughout the downstroke.
class _FlyingBird extends StatelessWidget {
  const _FlyingBird(this.flap);
  final double flap;
  @override
  Widget build(BuildContext context) {
    Widget part(int index) => ClipPath(
      clipper: _Feathers(index),
      child: Image.asset(
        'assets/mascot/wings.png',
        width: 300,
        height: 300 * 555 / 799,
        fit: BoxFit.fill,
      ),
    );
    return SizedBox(
      width: 300,
      height: 300 * 555 / 799,
      child: Stack(
        children: [
          Positioned(
            left: 110,
            top: 106,
            width: 100,
            height: 35,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(36),
                color: const Color(0xff96562b),
              ),
            ),
          ),
          Transform.rotate(
            alignment: const Alignment(.38, .18),
            angle: .62 * flap,
            child: part(1),
          ),
          Transform.rotate(
            alignment: const Alignment(-.23, .13),
            angle: -.66 * flap,
            child: part(-1),
          ),
          part(0),
        ],
      ),
    );
  }
}

class _Feathers extends CustomClipper<Path> {
  const _Feathers(this.index);
  final int index;
  @override
  Path getClip(Size size) {
    final left = Path()
      ..moveTo(0, 0)
      ..lineTo(280, 0)
      ..lineTo(303, 247)
      ..cubicTo(425, 317, 299, 380, 242, 395)
      ..lineTo(0, 395)
      ..close();
    final right = Path()
      ..moveTo(620, 0)
      ..lineTo(597, 223)
      ..quadraticBezierTo(596, 280, 523, 316)
      ..lineTo(498, 420)
      ..lineTo(799, 420)
      ..lineTo(799, 0)
      ..close();
    final whole = Path()..addRect(const Rect.fromLTWH(0, 0, 799, 555));
    final shape = switch (index) {
      -1 => left,
      1 => right,
      _ => Path.combine(
        PathOperation.difference,
        Path.combine(PathOperation.difference, whole, left),
        right,
      ),
    };
    return shape.transform(
      Matrix4.diagonal3Values(size.width / 799, size.height / 555, 1).storage,
    );
  }

  @override
  bool shouldReclip(_Feathers old) => index != old.index;
}

class _Orbit extends CustomPainter {
  const _Orbit(this.burst, this.turn);
  final double burst, turn;
  // The dashed ellipse is identical throughout the flight.
  static final _track = _dashes();

  static Path _dashes() {
    final path = Path();
    final oval = Path()
      ..addOval(Rect.fromCenter(center: Offset.zero, width: 292, height: 131));
    for (final metric in oval.computeMetrics()) {
      for (double i = 0; i < metric.length; i += 10) {
        path.addPath(metric.extractPath(i, i + 4), Offset.zero);
      }
    }
    return path;
  }

  @override
  void paint(Canvas c, Size size) {
    c.save();
    c.translate(160, 120);
    c.rotate(-.27);
    final line = Paint()
      ..color = EntryInk.electric.withValues(alpha: .55)
      ..strokeWidth = 1.7
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    c.drawPath(_track, line);
    c.drawCircle(
      Offset(
        146 * math.cos(math.pi * 2 * turn),
        65 * math.sin(math.pi * 2 * turn),
      ),
      5,
      Paint()..color = EntryInk.red,
    );
    c.restore();
    for (final (x, y, r, color) in [
      (35.0, 80.0, 14.0, EntryInk.gold),
      (68.0, 36.0, 9.0, EntryInk.red),
      (251.0, 32.0, 12.0, EntryInk.electric),
      (276.0, 166.0, 16.0, EntryInk.gold),
      (85.0, 197.0, 9.0, EntryInk.electric),
      (220.0, 196.0, 6.0, EntryInk.red),
    ]) {
      glint(c, Offset(x, y), r * burst, color);
    }
  }

  @override
  bool shouldRepaint(_Orbit old) => old.burst != burst || old.turn != turn;
}
