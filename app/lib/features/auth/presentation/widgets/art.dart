import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'entry_theme.dart';

void glint(Canvas canvas, Offset at, double r, Color ink) {
  canvas.save();
  canvas.translate(at.dx, at.dy);
  canvas.drawPath(
    Path()
      ..moveTo(0, -r)
      ..quadraticBezierTo(1, -1, r, 0)
      ..quadraticBezierTo(1, 1, 0, r)
      ..quadraticBezierTo(-1, 1, -r, 0)
      ..quadraticBezierTo(-1, -1, 0, -r),
    Paint()..color = ink,
  );
  canvas.restore();
}

enum Scene { campus, login, join, mail, key, identity, studies, topics }

extension SceneColors on Scene {
  Color get color => switch (this) {
    Scene.studies => EntryInk.gold,
    Scene.topics || Scene.key => EntryInk.purple,
    Scene.join => const Color(0xff133ce3),
    _ => EntryInk.royal,
  };
  Color get ink => this == Scene.studies ? EntryInk.night : Colors.white;
}

/// Curved lines repeat the upper eyelid in the brand mark.
class Sky extends CustomPainter {
  const Sky(this.scene);
  final Scene scene;
  @override
  void paint(Canvas c, Size s) {
    final w = s.width, h = s.height;
    c.drawColor(scene.color, BlendMode.srcOver);
    final light = scene == Scene.studies;
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.25
      ..color = scene.ink.withValues(alpha: .17);
    final sweep = Path()
      ..moveTo(-12, h * .34)
      ..cubicTo(w * .28, h * .93, w * .63, h * .13, w + 16, h * .42)
      ..lineTo(w + 16, h + 1)
      ..lineTo(-12, h + 1)
      ..close();
    c.drawPath(
      sweep,
      Paint()
        ..color = (light ? Colors.white : EntryInk.night).withValues(
          alpha: .13,
        ),
    );
    for (final (x, y, r) in [(-.1, .10, .37), (1.05, .83, .36)]) {
      for (var i = 0; i < 3; i++) {
        c.drawCircle(Offset(w * x, h * y), w * r + 20 * i, line);
      }
    }
    if (h < 169 || scene == Scene.topics) return;
    glint(
      c,
      Offset(w * .17, h * .64),
      10,
      light ? EntryInk.royal : EntryInk.gold,
    );
    final setup = scene == Scene.studies || scene == Scene.identity;
    glint(c, Offset(w * .78, setup ? h * .6 : h * .45), 6, scene.ink);
    c.drawCircle(Offset(w * .86, h * .66), 4.5, Paint()..color = EntryInk.red);
    c.drawCircle(
      Offset(w * .24, setup ? h * .23 : h * .41),
      2.5,
      Paint()..color = scene.ink,
    );
  }

  @override
  bool shouldRepaint(Sky old) => old.scene != scene;
}

class Sticker extends CustomPainter {
  const Sticker(this.scene);
  final Scene scene;
  @override
  void paint(Canvas c, Size s) {
    c.save();
    c.translate((s.width - s.height * 2) / 2, 0);
    c.scale(s.height / 100);
    final fill = Paint()..isAntiAlias = true;
    void rect(double x, double y, double w, double h, double r, Color color) {
      c.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r)),
        fill..color = color,
      );
    }

    void disc(double x, double y, double radius, Color color) =>
        c.drawCircle(Offset(x, y), radius, fill..color = color);
    void line(Path p, Color color, double weight) => c.drawPath(
      p,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = weight
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );
    void polygon(List<double> xy, Color color) {
      final path = Path()..moveTo(xy[0], xy[1]);
      for (var i = 2; i < xy.length; i += 2) {
        path.lineTo(xy[i], xy[i + 1]);
      }
      c.drawPath(path..close(), fill..color = color);
    }

    void turn(double t) {
      c.translate(100, 50);
      c.rotate(t);
      c.translate(-100, -50);
    }

    const snow = Colors.white,
        blue = EntryInk.royal,
        yellow = EntryInk.gold,
        red = EntryInk.red,
        navy = EntryInk.night;
    const frost = Color(0xffb2daff);
    final track = Path()
      ..moveTo(6, 74)
      ..cubicTo(34, 98, 72, 4, 155, 22)
      ..quadraticBezierTo(195, 27, 176, 68);
    for (final m in track.computeMetrics()) {
      for (double i = 0; i < m.length; i += 8) {
        line(m.extractPath(i, i + 3.6), scene.ink.withValues(alpha: .72), 1.8);
      }
    }
    switch (scene) {
      case Scene.studies:
        turn(-.1);
        rect(51, 61, 98, 25, 7, blue);
        rect(59, 65, 90, 16, 5, snow);
        rect(46, 42, 92, 21, 5, red);
        rect(46, 46, 82, 13, 4, snow);
        rect(73, 24, 57, 26, 9, EntryInk.deep);
        polygon([41, 23, 98, 3, 158, 24, 98, 41], navy);
        line(
          Path()
            ..moveTo(98, 22)
            ..lineTo(141, 28)
            ..lineTo(141, 51),
          yellow,
          3,
        );
        disc(141, 51, 5, navy);
        glint(c, const Offset(40, 44), 11, snow);
      case Scene.identity:
        turn(-.12);
        rect(51, 13, 99, 73, 15, EntryInk.deep);
        rect(48, 9, 99, 73, 15, snow);
        rect(88, 14, 22, 5, 3, frost);
        disc(79, 42, 12, blue);
        c.drawPath(
          Path()
            ..moveTo(59, 68)
            ..quadraticBezierTo(79, 39, 99, 68)
            ..close(),
          fill..color = blue,
        );
        rect(103, 36, 29, 6, 3, navy);
        rect(103, 48, 20, 6, 3, frost);
        disc(140, 74, 18, red);
        line(
          Path()
            ..moveTo(133, 74)
            ..lineTo(138, 79)
            ..lineTo(148, 69),
          snow,
          4,
        );
        glint(c, const Offset(50, 15), 14, yellow);
      case Scene.mail:
        turn(-.12);
        rect(52, 26, 96, 58, 9, EntryInk.deep);
        polygon([52, 32, 100, 3, 148, 32, 100, 73], yellow);
        rect(66, 10, 68, 59, 7, snow);
        for (var i = 0; i < 6; i++) {
          disc(77 + i * 9.0, 31, 2.6, blue);
        }
        polygon([52, 32, 100, 62, 148, 32, 148, 80, 52, 80], frost);
        polygon([52, 80, 100, 51, 148, 80], snow);
        disc(143, 21, 12, red);
        glint(c, const Offset(143, 21), 8, snow);
      case Scene.key:
        turn(-.17);
        line(
          Path()
            ..moveTo(80, 44)
            ..lineTo(80, 29)
            ..arcTo(const Rect.fromLTWH(80, 6, 40, 40), math.pi, math.pi, false)
            ..lineTo(120, 33),
          snow,
          10,
        );
        rect(62, 33, 76, 56, 13, yellow);
        disc(100, 55, 8, navy);
        rect(96, 57, 8, 16, 4, navy);
        glint(c, const Offset(137, 31), 14, snow);
      case Scene.login:
        turn(-.12);
        polygon([42, 35, 154, 9, 107, 90, 87, 57], snow);
        polygon([87, 57, 144, 16, 97, 65, 85, 83], frost);
        polygon([85, 83, 97, 65, 103, 77], EntryInk.electric);
        glint(c, const Offset(69, 20), 10, yellow);
        disc(148, 67, 10, red);
      case Scene.join:
        turn(-.12);
        rect(81, 33, 74, 45, 19, yellow);
        polygon([122, 73, 145, 89, 141, 68], yellow);
        rect(44, 10, 83, 56, 23, snow);
        polygon([57, 53, 49, 78, 84, 59], snow);
        disc(79, 33, 9, red);
        disc(91, 33, 9, red);
        polygon([69.9, 34, 100, 34, 85, 53], red);
        glint(c, const Offset(144, 15), 11, snow);
      default:
        break;
    }
    c.restore();
  }

  @override
  bool shouldRepaint(Sticker old) => old.scene != scene;
}
