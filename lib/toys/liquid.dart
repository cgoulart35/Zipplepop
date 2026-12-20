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

class _Float {
  _Float(this.color, this.scale);

  final int color;
  final double scale;

  /// Position from the middle of the screen.
  Offset at = Offset.zero;
  Offset velocity = Offset.zero;
  double radius = 20;
  bool wet = true;
}

/// Half-fills the screen. The surface is a line through the middle that swings
/// to stay level, with ripples running along it.
class _LiquidState extends ToyState<Liquid> {
  static const _count = 64;

  final _heights = List.filled(_count, 0.0);
  final _speeds = List.filled(_count, 0.0);
  final _floats = [_Float(0, .062), _Float(2, .082), _Float(3, .1)];
  final _held = <int, _Float>{};
  final _fingers = <int, Offset>{};

  /// Which way is down, in radians away from the bottom of the screen.
  double _down = 0;
  double _angle = 0;
  double _swing = 0;
  double _peak = 0;

  double get _length => size.longestSide * 1.5;

  @override
  String get semanticLabel =>
      'Tilt to slosh, tap to splash, or grab a ball and throw it.';

  @override
  void layout() {
    for (final (i, float) in _floats.indexed) {
      float
        ..radius = size.shortestSide * float.scale
        ..at = Offset(size.width * (i - 1) * .27, -float.radius * .3)
        ..velocity = Offset.zero;
    }
    _held.clear();
  }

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

  /// Shoves the floating balls near a finger.
  void _toss(Offset from, Offset push) {
    for (final float in _floats) {
      final gap = float.at - from;
      final along = gap.dx * cos(_angle) + gap.dy * sin(_angle);
      final near = exp(-pow(along / (size.shortestSide * .28), 2));
      if (float.wet) {
        float.velocity += push * near * (1.25 - float.scale * 4);
      }
    }
  }

  @override
  void down(int pointer, Offset at) {
    final local = at - size.center(Offset.zero);
    for (final float in _floats) {
      if ((float.at - local).distance > float.radius * 1.4) continue;
      _held[pointer] = float;
      _fingers[pointer] = local;
      feel.play(Sfx.tick, buzz: Buzz.medium);
      return wake();
    }
    _splash(at, 600);
    _toss(local, Offset(sin(_angle), -cos(_angle)) * 620);
    feel.play(
      Sfx.splash,
      buzz: Buzz.medium,
      pitch: .85 + random.nextDouble() * .3,
      volume: .7,
    );
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    if (_held.containsKey(pointer)) {
      _fingers[pointer] = at - size.center(Offset.zero);
      return wake();
    }
    _swing -= delta.dx * .012;
    _splash(at, delta.dy * 9);
    _toss(at - size.center(Offset.zero), delta * 7);
  }

  @override
  void up(int pointer) {
    _held.remove(pointer);
    _fingers.remove(pointer);
  }

  /// Moves the balls: they fall, float, ride the waves and bump around.
  /// Returns how fast the quickest one is going.
  double _moveFloats(double dt) {
    const passes = 4;
    const gravity = 1500.0;
    final h = dt / passes;
    final fall = Offset(-sin(_down), cos(_down)) * gravity;
    var fastest = 0.0;
    for (var pass = 0; pass < passes; pass++) {
      for (final float in _floats) {
        final along = float.at.dx * cos(_angle) + float.at.dy * sin(_angle);
        final below = -float.at.dx * sin(_angle) + float.at.dy * cos(_angle);
        final r = float.radius;
        final sunk = ((below - _height(along) + r) / (2 * r)).clamp(0.0, 1.0);
        final slope = (_height(along + 14) - _height(along - 14)) / 28;
        final level = Offset(cos(_angle), sin(_angle));
        final deeper = Offset(-sin(_angle), cos(_angle));
        // Water pushes away from its surface, so balls slide down waves.
        final lift = (level * slope - deeper) * gravity * 2.4 * sunk;
        final i = ((along / _length + .5) * (_count - 1)).round();
        final current =
            deeper * (_speeds[i.clamp(0, _count - 1)] + along * _swing);
        float.velocity += (fall + lift) * h;
        final grip = 1 - exp(-5 * sunk * h);
        float.velocity += (current - float.velocity) * grip;
        if (sunk > .2 && !float.wet) {
          final hit = float.velocity.distance;
          if (hit > 160) {
            _splash(
              float.at + size.center(Offset.zero),
              min(hit * .5, 420) * (.5 + float.scale * 5),
            );
            feel.play(
              Sfx.splash,
              buzz: hit > 500 ? Buzz.heavy : Buzz.medium,
              pitch: 1.5 - float.scale * 6,
              volume: (hit / 900).clamp(.2, .9),
            );
          }
          float.wet = true;
        } else if (sunk == 0) {
          float.wet = false;
        }
      }
      _held.forEach((pointer, float) {
        float.velocity = (_fingers[pointer]! - float.at) * 18;
      });
      for (final float in _floats) {
        float.at += float.velocity * h;
        _bounce(float);
        fastest = max(fastest, float.velocity.distance);
      }
      for (var i = 0; i < _floats.length; i++) {
        for (var j = i + 1; j < _floats.length; j++) {
          _bump(_floats[i], _floats[j]);
        }
      }
    }
    return fastest;
  }

  void _bounce(_Float float) {
    final wide = max(0.0, size.width / 2 - float.radius);
    final tall = max(0.0, size.height / 2 - float.radius);
    final kept = Offset(
      float.at.dx.clamp(-wide, wide),
      float.at.dy.clamp(-tall, tall),
    );
    if (kept == float.at) return;
    var Offset(:dx, :dy) = float.velocity;
    var hit = 0.0;
    if (kept.dx != float.at.dx && dx.sign == float.at.dx.sign) {
      hit = dx.abs();
      dx *= -.55;
    }
    if (kept.dy != float.at.dy && dy.sign == float.at.dy.sign) {
      hit = max(hit, dy.abs());
      dy *= -.55;
    }
    float
      ..at = kept
      ..velocity = Offset(dx, dy);
    if (hit > 110) {
      feel.play(
        Sfx.click,
        buzz: hit > 500 ? Buzz.heavy : Buzz.light,
        pitch: .7,
        volume: (hit / 900).clamp(.1, .8),
      );
    }
  }

  void _bump(_Float a, _Float b) {
    final gap = b.at - a.at;
    final reach = a.radius + b.radius;
    if (gap.distance >= reach || gap.distance == 0) return;
    final way = gap / gap.distance;
    a.at -= way * (reach - gap.distance) / 2;
    b.at += way * (reach - gap.distance) / 2;
    final relative = a.velocity - b.velocity;
    final closing = relative.dx * way.dx + relative.dy * way.dy;
    if (closing <= 0) return;
    a.velocity -= way * closing * .8;
    b.velocity += way * closing * .8;
    if (closing > 90) {
      feel.play(
        Sfx.clack,
        buzz: Buzz.medium,
        pitch: 1.2,
        volume: (closing / 700).clamp(.1, .8),
      );
    }
  }

  @override
  bool step(double dt) {
    final off = wrapAngle(_angle - _down);
    final before = _swing;
    _swing += (-26 * sin(off) - settle(1.5) * _swing) * dt;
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
        _speeds[i] *= exp(-settle(1.6) * h);
        _heights[i] = (old[i] + _speeds[i] * h).clamp(-90, 90);
        busiest = max(busiest, _speeds[i].abs() + _heights[i].abs());
      }
    }
    final fastest = _moveFloats(dt);
    return _held.isNotEmpty ||
        fastest > 6 ||
        busiest > 1.5 ||
        _swing.abs() > .01 ||
        off.abs() > .01;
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
    for (final float in _floats) {
      look.circle(
        canvas,
        size.center(float.at),
        float.radius,
        look.color(float.color),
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
