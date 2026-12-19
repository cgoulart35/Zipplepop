import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import 'toy_state.dart';

class Spinner extends StatefulWidget {
  const Spinner({super.key});

  @override
  State<Spinner> createState() => _SpinnerState();
}

class _SpinnerState extends ToyState<Spinner> {
  static const _topSpeed = 45.0;

  double _angle = 0;
  double _speed = 0;
  int _clicks = 0;
  int? _pointer;
  final _fling = Fling();
  Offset _center = Offset.zero;
  double _arm = 100;

  @override
  String get semanticLabel =>
      'A three-armed spinner. Flick to spin it, hold it to stop.';

  @override
  void layout() {
    _center = size.center(Offset.zero);
    _arm = min(size.shortestSide * .27, 210);
  }

  @override
  void down(int pointer, Offset at) {
    if (_pointer != null) return;
    _pointer = pointer;
    _fling.reset();
    if (_speed.abs() > 2) feel.play(Sfx.thud, buzz: Buzz.heavy, volume: .6);
    _speed = 0;
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    if (pointer != _pointer) return;
    final from = at - delta - _center;
    final to = at - _center;
    if (min(from.distance, to.distance) < _arm * .2) return;
    final turn = wrapAngle(to.direction - from.direction);
    _angle += turn;
    _fling.add(turn, time);
    _click();
    wake();
  }

  @override
  void up(int pointer) {
    if (pointer != _pointer) return;
    _pointer = null;
    _speed = (_fling.velocity * 1.4).clamp(-_topSpeed, _topSpeed);
    wake();
  }

  void _click() {
    final clicks = (_angle / (2 * pi / 3)).floor();
    if (clicks == _clicks) return;
    _clicks = clicks;
    final pace = (_speed.abs() / _topSpeed).clamp(0.0, 1.0);
    feel.play(
      Sfx.tick,
      buzz: Buzz.tick,
      pitch: .8 + pace,
      volume: .9 - pace * .5,
    );
  }

  @override
  bool step(double dt) {
    if (_pointer != null) return false;
    _angle += _speed * dt;
    // Bearing drag plus a little constant friction so it truly stops.
    _speed *= exp(-.28 * dt);
    _speed -= _speed.sign * min(_speed.abs(), .35 * dt);
    _click();
    return _speed != 0;
  }

  Path _body(double angle) {
    final lobes = [
      for (var i = 0; i < 3; i++)
        _center + Offset.fromDirection(angle + i * 2 * pi / 3, _arm),
    ];
    var path = disc(_center, _arm * .5);
    for (final lobe in lobes) {
      final side = Offset.fromDirection(
        (lobe - _center).direction + pi / 2,
        _arm * .34,
      );
      path = Path.combine(PathOperation.union, path, disc(lobe, _arm * .5));
      path = Path.combine(
        PathOperation.union,
        path,
        Path()..addPolygon([
          _center + side,
          lobe + side,
          lobe - side,
          _center - side,
        ], true),
      );
    }
    return path;
  }

  @override
  void draw(Canvas canvas) {
    final blur = calm ? 0.0 : (_speed.abs() / _topSpeed).clamp(0.0, 1.0);
    if (blur > .08) {
      canvas.drawCircle(
        _center,
        _arm * 1.5,
        Paint()..color = look.color(4).withValues(alpha: blur * .25),
      );
      for (var i = 3; i > 0; i--) {
        canvas.drawPath(
          _body(_angle - _speed * .011 * i),
          Paint()..color = look.color(4 + i).withValues(alpha: .3 * blur),
        );
      }
    }
    look.solid(canvas, _body(_angle), look.color(4), lift: 10);
    for (var i = 0; i < 3; i++) {
      final lobe =
          _center + Offset.fromDirection(_angle + i * 2 * pi / 3, _arm);
      look.circle(canvas, lobe, _arm * .32, look.color(i), lift: 0);
    }
    look.circle(canvas, _center, _arm * .3, look.color(5), lift: 4);
  }
}
