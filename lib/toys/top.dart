import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import 'toy_state.dart';

class Top extends StatefulWidget {
  const Top({super.key});

  @override
  State<Top> createState() => _TopState();
}

/// A spinning top. Its spin holds it up, and it wobbles wider as it slows.
class _TopState extends ToyState<Top> {
  static const _fallen = 1.28;

  double _spin = 0;
  double _angle = 0;
  double _lean = _fallen;
  double _swing = 0;
  double _roll = 0;
  double _height = 260;
  Offset _tip = Offset.zero;
  int _turn = 0;
  double _moved = 0;
  final _fling = Fling();

  @override
  String get semanticLabel => 'Flick sideways to spin it. Tap to steady it.';

  @override
  void layout() {
    _height = min(size.height * .5, size.width * .78).clamp(90.0, 440.0);
    _tip = Offset(size.width / 2, size.height / 2 + _height * .55);
  }

  @override
  void down(int pointer, Offset at) {
    _fling.reset();
    _moved = 0;
    feel.play(Sfx.tick, buzz: Buzz.light);
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    _fling.add(delta.dx, time);
    _moved += delta.distance;
  }

  @override
  void up(int pointer) {
    final flick = _fling.velocity;
    if (flick.abs() > 120) {
      if (_spin == 0) _roll = 0;
      _spin = (_spin + flick / 26).clamp(-75.0, 75.0);
      feel.play(Sfx.zip, buzz: Buzz.heavy, pitch: 1.2);
    } else if (_moved < 12) {
      // A tap gives it a nudge the way it is already going.
      _spin += (_spin < 0 ? -1 : 1) * 14;
      _spin = _spin.clamp(-75.0, 75.0);
      feel.play(Sfx.click, buzz: Buzz.medium);
    }
    wake();
  }

  @override
  bool step(double dt) {
    final speed = _spin.abs();
    if (speed == 0) {
      // It has toppled, and rocks from side to side until it settles.
      _roll *= exp(-2.4 * dt);
      _swing += dt * 5;
      if (_roll < .01) _roll = 0;
      return _roll > 0;
    }
    _angle += _spin * dt;
    _spin *= exp(-.085 * dt);
    _spin -= _spin.sign * min(speed, .7 * dt);
    // Fast tops stand up straight, slow ones sway in wider circles.
    final sway = 1 - ((speed - 5) / 22).clamp(0.0, 1.0);
    final target = .02 + sway * sway * (calm ? .3 : .55);
    _lean += (target - _lean) * (1 - exp(-3.5 * dt));
    _swing += _spin.sign * (2.2 + speed * .05) * dt;
    final turn = _angle ~/ pi;
    if (turn != _turn) {
      _turn = turn;
      feel.play(
        Sfx.tick,
        buzz: Buzz.tick,
        pitch: .6 + speed / 70,
        volume: .25 + sway * .4,
      );
    }
    if (speed < 4.2) {
      _spin = 0;
      _lean = _fallen;
      _roll = .25;
      _swing = 0;
      feel.play(Sfx.thud, buzz: Buzz.heavy);
      feel.play(Sfx.clack, buzz: Buzz.none, pitch: .7, volume: .7);
    }
    return true;
  }

  @override
  void draw(Canvas canvas) {
    final up = _lean < _fallen - .01 || _spin != 0;
    final h = _height;
    canvas.drawOval(
      Rect.fromCenter(
        center: _tip.translate(up ? sin(_swing) * _lean * h * .2 : 0, h * .02),
        width: h * (up ? .5 : .95),
        height: h * .1,
      ),
      Paint()..color = look.well,
    );
    // Leaning away from or toward the player looks like getting shorter.
    final side = up ? sin(_swing) * _lean : _fallen + sin(_swing) * _roll;
    final depth = up ? 1 - .12 * _lean * cos(_swing).abs() : 1.0;
    canvas.save();
    canvas.translate(
      _tip.dx - (up ? 0 : h * .42),
      _tip.dy - (up ? 0 : h * .05),
    );
    canvas.rotate(side);
    canvas.scale(1, depth);
    final r = h * .37;
    look.solid(
      canvas,
      pill(Rect.fromLTRB(-h * .035, -h, h * .035, -h * .6), h * .03),
      look.color(1),
      lift: 2,
    );
    final body = Path()
      ..moveTo(0, 0)
      ..cubicTo(h * .05, -h * .16, r, -h * .22, r, -h * .46)
      ..cubicTo(r, -h * .62, h * .1, -h * .66, 0, -h * .68)
      ..cubicTo(-h * .1, -h * .66, -r, -h * .62, -r, -h * .46)
      ..cubicTo(-r, -h * .22, -h * .05, -h * .16, 0, 0);
    look.solid(canvas, body, look.color(4));
    // Panels sweep across the front as it turns.
    canvas.save();
    canvas.clipPath(body);
    final blur = calm ? 1.0 : 1 - (_spin.abs() / 90).clamp(0.0, .6);
    for (var i = 0; i < 6; i++) {
      final from = wrapAngle(_angle + i * pi / 3);
      final to = from + pi / 6;
      if (cos(from) < 0 && cos(to) < 0) continue;
      final left = r * sin(from.clamp(-pi / 2, pi / 2));
      final right = r * sin(to.clamp(-pi / 2, pi / 2));
      final panel = Path()
        ..moveTo(0, 0)
        ..quadraticBezierTo(left * 1.25, -h * .34, left * .5, -h * .68)
        ..lineTo(right * .5, -h * .68)
        ..quadraticBezierTo(right * 1.25, -h * .34, 0, 0);
      canvas.drawPath(
        panel,
        Paint()..color = look.color(i.isEven ? 0 : 2).withValues(alpha: blur),
      );
    }
    canvas.restore();
    look.solid(
      canvas,
      pill(
        Rect.fromCenter(
          center: Offset(0, -h * .47),
          width: r * 2.12,
          height: h * .08,
        ),
      ),
      look.color(5),
      lift: 2,
    );
    look.circle(canvas, Offset(0, -h), h * .055, look.color(0), lift: 2);
    canvas.restore();
  }
}
