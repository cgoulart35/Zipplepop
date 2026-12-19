import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import '../core/motion.dart';
import 'toy_state.dart';

class Liquid extends StatefulWidget {
  const Liquid({super.key});

  @override
  State<Liquid> createState() => _LiquidState();
}

/// Half-fills the screen. The surface is a line through the middle that swings
/// to stay level, with ripples running along it.
class _LiquidState extends ToyState<Liquid> {
  static const _count = 64;

  final _heights = List.filled(_count, 0.0);
  final _speeds = List.filled(_count, 0.0);

  /// Which way is down, in radians away from the bottom of the screen.
  double _down = 0;
  double _angle = 0;
  double _swing = 0;
  double _peak = 0;

  double get _length => size.longestSide * 1.5;

  @override
  String get semanticLabel =>
      'A tank of liquid. Tilt to slosh it, or splash with a finger.';

  @override
  Motion createMotion() => Motion(
    onGravity: (g) {
      // Lying flat, no edge is lower than another, so leave it be.
      if (g.x * g.x + g.y * g.y < 2.5) return;
      final down = atan2(g.x, g.y);
      if (wrapAngle(down - _down).abs() < .015) return;
      _down = down;
      wake();
    },
  );

  /// Screen position [along] the surface and [below] it.
  Offset _place(double along, double below) =>
      size.center(Offset.zero) +
      Offset(
        cos(_angle) * along - sin(_angle) * below,
        sin(_angle) * along + cos(_angle) * below,
      );

  void _splash(Offset at, double force) {
    final from = at - size.center(Offset.zero);
    final along = from.dx * cos(_angle) + from.dy * sin(_angle);
    final middle = (along / _length + .5) * (_count - 1);
    for (var i = 0; i < _count; i++) {
      _speeds[i] += force * exp(-pow((i - middle) / 2.2, 2));
    }
    wake();
  }

  @override
  void down(int pointer, Offset at) {
    _splash(at, 420);
    feel.play(
      Sfx.pop,
      buzz: Buzz.medium,
      pitch: .45 + random.nextDouble() * .25,
      volume: .7,
    );
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    _swing -= delta.dx * .012;
    _splash(at, delta.dy * 9);
  }

  @override
  bool step(double dt) {
    final off = wrapAngle(_angle - _down);
    final before = _swing;
    _swing += (-26 * sin(off) - 1.5 * _swing) * dt;
    _swing = _swing.clamp(-9, 9);
    _angle = wrapAngle(_angle + _swing * dt);
    _peak = max(_peak, _swing.abs());
    // It turns around at the top of each slosh. That's when it hits the side.
    if (before.sign != _swing.sign && _peak > .5) {
      final force = (_peak / 5).clamp(0.0, 1.0);
      feel.play(
        Sfx.thud,
        buzz: force > .4 ? Buzz.heavy : Buzz.medium,
        pitch: .9 - force * .25,
        volume: .2 + force * .7,
      );
      final edge = off > 0 ? 0 : _count - 1;
      for (var i = 0; i < _count; i++) {
        _speeds[i] -= 260 * force * exp(-(i - edge).abs() / 7);
      }
      _peak = 0;
    }

    const passes = 3;
    final h = dt / passes;
    var busiest = 0.0;
    for (var pass = 0; pass < passes; pass++) {
      final old = List.of(_heights);
      for (var i = 0; i < _count; i++) {
        final left = old[max(i - 1, 0)];
        final right = old[min(i + 1, _count - 1)];
        _speeds[i] += ((left + right - 2 * old[i]) * 900 - old[i] * 14) * h;
        _speeds[i] *= exp(-1.6 * h);
        _heights[i] = (old[i] + _speeds[i] * h).clamp(-90, 90);
        busiest = max(busiest, _speeds[i].abs() + _heights[i].abs());
      }
    }
    return busiest > 1.5 || _swing.abs() > .01 || off.abs() > .01;
  }

  double _height(double along) {
    final at = ((along / _length + .5) * (_count - 1)).clamp(
      0.0,
      _count - 1.001,
    );
    final i = at.floor();
    return _heights[i] + (_heights[i + 1] - _heights[i]) * (at - i);
  }

  Path _body(double extra) {
    final path = Path();
    for (var i = 0; i < _count; i++) {
      final along = (i / (_count - 1) - .5) * _length;
      final point = _place(along, _heights[i] * (extra > 0 ? .6 : 1) + extra);
      i == 0
          ? path.moveTo(point.dx, point.dy)
          : path.lineTo(point.dx, point.dy);
    }
    for (final along in [_length / 2, -_length / 2]) {
      final corner = _place(along, _length);
      path.lineTo(corner.dx, corner.dy);
    }
    return path..close();
  }

  @override
  void draw(Canvas canvas) {
    final color = look.color(4);
    for (final (along, ball) in [(-.19, 0), (.02, 2), (.2, 3)]) {
      final at = along * size.shortestSide * 1.8;
      final radius = size.shortestSide * (.06 + ball * .008);
      look.circle(
        canvas,
        _place(at, _height(at) - radius * .35),
        radius,
        look.color(ball),
        lift: 0,
      );
    }
    final box = Offset.zero & size;
    for (final (extra, deep) in [(0.0, 0.0), (26.0, .18), (70.0, .34)]) {
      canvas.drawPath(
        _body(extra),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color.lerp(color, look.color(5), deep)!.withValues(alpha: .62),
              Color.lerp(
                color,
                look.color(5),
                deep + .5,
              )!.withValues(alpha: .75),
            ],
          ).createShader(box),
      );
    }
    final surface = Path();
    for (var i = 0; i < _count; i++) {
      final point = _place((i / (_count - 1) - .5) * _length, _heights[i]);
      i == 0
          ? surface.moveTo(point.dx, point.dy)
          : surface.lineTo(point.dx, point.dy);
    }
    canvas.drawPath(
      surface,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = look.finish == Finish.chunky ? 4 : 5
        ..color = look.finish == Finish.chunky
            ? look.ink
            : Colors.white.withValues(alpha: .75),
    );
  }
}
