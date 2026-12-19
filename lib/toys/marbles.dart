import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/motion.dart';
import 'toy_state.dart';

class Marbles extends StatefulWidget {
  const Marbles({super.key});

  @override
  State<Marbles> createState() => _MarblesState();
}

class _Marble {
  _Marble(this.at, this.radius, this.color);

  Offset at;
  Offset velocity = Offset.zero;
  final double radius;
  final int color;
}

class _MarblesState extends ToyState<Marbles> {
  var _marbles = <_Marble>[];
  final _held = <int, _Marble>{};
  final _fingers = <int, Offset>{};
  Offset _gravity = Offset.zero;
  Offset _wokenAt = Offset.zero;
  double _still = 0;

  @override
  String get semanticLabel =>
      'A tray of marbles. Tilt your device to roll them, or drag them.';

  @override
  Motion createMotion() => Motion(
    onGravity: (g) {
      _gravity = Offset(-g.x, g.y) * 170;
      // Sensors never stop reporting, so only wake for a real tilt.
      if ((_gravity - _wokenAt).distance > 30) {
        _wokenAt = _gravity;
        _still = 0;
        wake();
      }
    },
  );

  @override
  void layout() {
    final base = sqrt(size.width * size.height) * .058;
    _marbles = [
      for (var i = 0; i < 14; i++)
        _Marble(
          Offset(
            size.width * (.2 + .2 * (i % 4)),
            size.height * (.2 + .18 * (i ~/ 4)),
          ),
          base * (.8 + (i * 7 % 5) * .13),
          i,
        ),
    ];
    _held.clear();
    _still = 0;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) wake();
    });
  }

  @override
  void down(int pointer, Offset at) {
    for (final marble in _marbles) {
      if ((marble.at - at).distance < marble.radius * 1.3) {
        _held[pointer] = marble;
        _fingers[pointer] = at;
        feel.play(Sfx.tick, buzz: Buzz.light);
        break;
      }
    }
    _still = 0;
    wake();
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) =>
      _fingers[pointer] = at;

  @override
  void up(int pointer) {
    _held.remove(pointer);
    _fingers.remove(pointer);
    _still = 0;
  }

  void _clink(double impact, Sfx sound, double radius) {
    if (impact < 70) return;
    final strength = (impact / 900).clamp(0.0, 1.0);
    feel.play(
      sound,
      buzz: strength > .5 ? Buzz.medium : Buzz.tick,
      volume: .15 + strength * .85,
      pitch: (40 / radius).clamp(.6, 1.6),
    );
  }

  @override
  bool step(double dt) {
    const passes = 3;
    final h = dt / passes;
    for (var pass = 0; pass < passes; pass++) {
      for (final marble in _marbles) {
        marble.velocity = (marble.velocity + _gravity * h) * exp(-.55 * h);
      }
      _held.forEach((pointer, marble) {
        marble.velocity = (_fingers[pointer]! - marble.at) * 18;
      });
      for (final marble in _marbles) {
        marble.at += marble.velocity * h;
      }
      for (var i = 0; i < _marbles.length; i++) {
        for (var j = i + 1; j < _marbles.length; j++) {
          _collide(_marbles[i], _marbles[j]);
        }
      }
      _marbles.forEach(_bounce);
    }
    final fastest = _marbles.fold(0.0, (m, b) => max(m, b.velocity.distance));
    _still = fastest < 14 && _held.isEmpty ? _still + dt : 0;
    return _still < .4;
  }

  void _collide(_Marble a, _Marble b) {
    final gap = b.at - a.at;
    final distance = gap.distance;
    final reach = a.radius + b.radius;
    if (distance >= reach || distance == 0) return;
    final normal = gap / distance;
    final massA = a.radius * a.radius;
    final massB = b.radius * b.radius;
    final share = massB / (massA + massB);
    a.at -= normal * (reach - distance) * share;
    b.at += normal * (reach - distance) * (1 - share);
    final relative = b.velocity - a.velocity;
    final closing = -(relative.dx * normal.dx + relative.dy * normal.dy);
    if (closing <= 0) return;
    final bounce = closing > 40 ? 1.75 : 1.0;
    a.velocity -= normal * closing * bounce * share;
    b.velocity += normal * closing * bounce * (1 - share);
    _clink(closing, Sfx.clink, (a.radius + b.radius) / 2);
  }

  void _bounce(_Marble marble) {
    final r = marble.radius;
    final kept = Offset(
      marble.at.dx.clamp(r, max(r, size.width - r)),
      marble.at.dy.clamp(r, max(r, size.height - r)),
    );
    double rebound(double v) => v.abs() > 60 ? -v * .5 : 0;
    var Offset(:dx, :dy) = marble.velocity;
    if (kept.dx != marble.at.dx && (kept.dx - marble.at.dx) * dx < 0) {
      _clink(dx.abs(), Sfx.thud, r);
      dx = rebound(dx);
    }
    if (kept.dy != marble.at.dy && (kept.dy - marble.at.dy) * dy < 0) {
      _clink(dy.abs(), Sfx.thud, r);
      dy = rebound(dy);
    }
    marble
      ..at = kept
      ..velocity = Offset(dx, dy);
  }

  @override
  void draw(Canvas canvas) {
    for (final marble in _marbles) {
      look.circle(
        canvas,
        marble.at,
        marble.radius,
        look.color(marble.color),
        lift: 5,
        light: true,
      );
    }
  }
}
