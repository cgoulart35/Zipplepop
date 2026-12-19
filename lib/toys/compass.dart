import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import '../core/motion.dart';
import 'toy_state.dart';

class Compass extends StatefulWidget {
  const Compass({super.key});

  @override
  State<Compass> createState() => _CompassState();
}

class _CompassState extends ToyState<Compass> {
  static const _notches = 36;

  Vec3? _gravity;

  /// Direction the dial wants to face, or null until the sensor reports one.
  double? _target;
  double _angle = 0;
  double _speed = 0;
  int _notch = 0;
  int? _pointer;
  final _fling = Fling();
  Offset _center = Offset.zero;
  double _radius = 120;

  @override
  String get semanticLabel =>
      'A compass dial that clicks as you turn around. Drag to spin it.';

  @override
  Motion createMotion() => Motion(
    onGravity: (g) => _gravity = g,
    onField: (field) {
      final gravity = _gravity;
      final heading = gravity == null ? null : headingFrom(gravity, field);
      if (heading == null) return;
      final previous = _target ?? -heading;
      // Magnetometers are noisy, so ease towards each new reading.
      _target = previous + wrapAngle(-heading - previous) * .2;
      if (wrapAngle(_target! - _angle).abs() > .012) wake();
    },
  );

  @override
  void layout() {
    _center = size.center(Offset.zero);
    _radius = min(size.shortestSide * .4, 280);
  }

  @override
  void down(int pointer, Offset at) {
    if (_pointer != null) return;
    _pointer = pointer;
    _fling.reset();
    _speed = 0;
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    if (pointer != _pointer) return;
    final from = at - delta - _center;
    final to = at - _center;
    if (min(from.distance, to.distance) < _radius * .12) return;
    final turn = wrapAngle(to.direction - from.direction);
    _fling.add(turn, time);
    _angle += turn;
    _click();
    wake();
  }

  @override
  void up(int pointer) {
    if (pointer != _pointer) return;
    _pointer = null;
    _speed = _fling.velocity.clamp(-25, 25);
    wake();
  }

  void _click() {
    final notch = (_angle / (2 * pi) * _notches).round();
    if (notch == _notch) return;
    _notch = notch;
    if (notch % _notches == 0) {
      feel.play(Sfx.chime, buzz: Buzz.heavy, volume: .6);
    } else if (notch % (_notches ~/ 4) == 0) {
      feel.play(Sfx.clack, buzz: Buzz.medium);
    } else {
      feel.play(Sfx.click, buzz: Buzz.tick, volume: .6);
    }
  }

  @override
  bool step(double dt) {
    if (_pointer != null) return false;
    final target = _target;
    final off = target == null ? 0.0 : wrapAngle(target - _angle);
    _speed += off * 60 * dt;
    _speed *= exp(-(target == null ? 1.2 : 6) * dt);
    _angle += _speed * dt;
    _click();
    if (_speed.abs() < .02 && off.abs() < .01) {
      _speed = 0;
      return false;
    }
    return true;
  }

  @override
  void draw(Canvas canvas) {
    look.circle(canvas, _center, _radius, look.color(4), lift: 12);
    look.circle(
      canvas,
      _center,
      _radius * .8,
      look.finish == Finish.glow
          ? look.background[1]
          : shade(look.background.first, .4),
      lift: 0,
    );
    final ink = look.ink;
    canvas.save();
    canvas.translate(_center.dx, _center.dy);
    canvas.rotate(_angle);
    for (var i = 0; i < _notches; i++) {
      final major = i % 9 == 0;
      canvas.drawLine(
        Offset(0, -_radius * .95),
        Offset(0, -_radius * (major ? .83 : .87)),
        Paint()
          ..strokeWidth = major ? 5 : 2.5
          ..strokeCap = StrokeCap.round
          ..color = major ? Colors.white : Colors.white70,
      );
      canvas.rotate(2 * pi / _notches);
    }
    const letters = ['N', 'E', 'S', 'W'];
    for (var i = 0; i < 4; i++) {
      look.label(
        canvas,
        letters[i],
        Offset(0, -_radius * .65),
        _radius * .19,
        color: i == 0 && look.finish != Finish.soft ? look.color(0) : ink,
      );
      canvas.rotate(pi / 2);
    }
    for (final (tip, color) in [(-1.0, 0), (1.0, 5)]) {
      look.solid(
        canvas,
        Path()..addPolygon([
          Offset(0, tip * _radius * .48),
          Offset(_radius * .13, 0),
          Offset(-_radius * .13, 0),
        ], true),
        look.color(color),
        lift: 0,
      );
    }
    canvas.restore();
    look.circle(canvas, _center, _radius * .1, look.color(2), lift: 3);
    look.solid(
      canvas,
      Path()..addPolygon([
        _center + Offset(0, -_radius * .99),
        _center + Offset(-_radius * .07, -_radius * 1.13),
        _center + Offset(_radius * .07, -_radius * 1.13),
      ], true),
      look.color(0),
      lift: 2,
    );
  }
}
