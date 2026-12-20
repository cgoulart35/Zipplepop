import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import 'toy_state.dart';

class Roulette extends StatefulWidget {
  const Roulette({super.key});

  @override
  State<Roulette> createState() => _RouletteState();
}

enum _Ball { resting, circling, falling }

/// A colorful wheel with a ball that circles, rattles and settles.
class _RouletteState extends ToyState<Roulette> {
  static const _pockets = 18;
  static const _slice = 2 * pi / _pockets;

  double _wheel = 0;
  double _wheelSpeed = 0;
  var _state = _Ball.resting;

  /// The ball's angle: on the wheel while resting, otherwise on the table.
  double _angle = _slice / 2;
  double _speed = 0;

  /// 1 on the outer track, 0 down in the pockets.
  double _high = 0;
  double _rise = 0;
  int _cell = 0;
  int _ridge = 0;
  Offset _center = Offset.zero;
  double _radius = 160;
  final _fling = Fling();
  double _moved = 0;
  Offset _last = Offset.zero;

  @override
  String get semanticLabel => 'Flick the wheel, or tap to send the ball round.';

  @override
  void layout() {
    _center = size.center(Offset.zero);
    _radius = min(size.shortestSide * .45, 340);
  }

  @override
  void down(int pointer, Offset at) {
    _fling.reset();
    _moved = 0;
    _last = at;
    feel.play(Sfx.tick, buzz: Buzz.light);
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    if ((at - _center).distance < 20) return;
    final turned = wrapAngle(
      (at - _center).direction - (_last - _center).direction,
    );
    _last = at;
    _moved += delta.distance;
    _fling.add(turned, time);
    _wheel += turned;
    _click();
    wake();
  }

  @override
  void up(int pointer) {
    final flick = _fling.velocity;
    if (flick.abs() > .6) _wheelSpeed = flick.clamp(-9.0, 9.0);
    if (_moved < 12 || flick.abs() > 2.5) _launch();
    wake();
  }

  void _launch() {
    if (_state == _Ball.resting) _angle += _wheel;
    if (_wheelSpeed.abs() < 1) _wheelSpeed = random.nextBool() ? 2.2 : -2.2;
    _state = _Ball.circling;
    // Against the wheel, as real ones are thrown.
    _speed = -_wheelSpeed.sign * (9 + random.nextDouble() * 3);
    _high = 1;
    _rise = 0;
    feel.play(Sfx.click, buzz: Buzz.heavy);
  }

  /// Ticks as the ridges between pockets pass the top.
  void _click() {
    final cell = (_wheel / _slice).floor();
    if (cell == _cell) return;
    _cell = cell;
    feel.play(Sfx.tick, buzz: Buzz.tick, pitch: .7, volume: .4);
  }

  @override
  bool step(double dt) {
    _wheel += _wheelSpeed * dt;
    _wheelSpeed *= exp(-.28 * dt);
    _wheelSpeed -= _wheelSpeed.sign * min(_wheelSpeed.abs(), .12 * dt);
    _click();
    switch (_state) {
      case _Ball.resting:
        break;
      case _Ball.circling:
        _angle += _speed * dt;
        _speed *= exp(-.42 * dt);
        final ridge = (_angle / (pi / 4)).floor();
        if (ridge != _ridge) {
          _ridge = ridge;
          feel.play(
            Sfx.tick,
            buzz: Buzz.tick,
            pitch: 1 + _speed.abs() / 16,
            volume: .5,
          );
        }
        if (_speed.abs() < 3.4) _state = _Ball.falling;
      case _Ball.falling:
        _rise -= 5.5 * dt;
        _high += _rise * dt;
        _angle += _speed * dt;
        if (_high > 0) break;
        _high = 0;
        // Each landing kicks it up again, a little less every time.
        final relative = _speed - _wheelSpeed;
        final kick = min(_rise.abs(), 2.2) * .62;
        if (kick > .28) {
          _rise = kick;
          _speed =
              _wheelSpeed +
              relative * .45 +
              (random.nextDouble() - .5) * 3.2 * kick;
          feel.play(
            Sfx.clack,
            buzz: kick > .8 ? Buzz.heavy : Buzz.medium,
            pitch: 1.1 + random.nextDouble() * .4,
            volume: (.3 + kick * .5).clamp(0, 1),
          );
        } else {
          _state = _Ball.resting;
          _rise = _speed = 0;
          final on = _angle - _wheel;
          _angle = ((on / _slice).floor() + .5) * _slice;
          feel.play(Sfx.thud, buzz: Buzz.heavy, pitch: 1.2, volume: .8);
        }
    }
    return _wheelSpeed != 0 || _state != _Ball.resting;
  }

  @override
  void draw(Canvas canvas) {
    final r = _radius;
    look.circle(canvas, _center, r, look.color(5), lift: 8);
    canvas.drawCircle(
      _center,
      r * .89,
      Paint()..color = Colors.black.withValues(alpha: .28),
    );
    final pocket = Rect.fromCircle(center: _center, radius: r * .76);
    for (var i = 0; i < _pockets; i++) {
      canvas.drawArc(
        pocket,
        _wheel + i * _slice,
        _slice,
        true,
        Paint()..color = look.color(const [0, 2, 4, 1, 3, 5][i % 6]),
      );
    }
    final ridge = Paint()
      ..strokeWidth = 3
      ..color = look.background[1];
    for (var i = 0; i < _pockets; i++) {
      final way = Offset.fromDirection(_wheel + i * _slice, r);
      canvas.drawLine(_center + way * .5, _center + way * .76, ridge);
    }
    look.circle(canvas, _center, r * .5, look.color(1), lift: 4);
    for (var i = 0; i < 4; i++) {
      look.circle(
        canvas,
        _center + Offset.fromDirection(_wheel + i * pi / 2, r * .3),
        r * .055,
        look.color(2),
        lift: 2,
      );
    }
    look.circle(canvas, _center, r * .14, look.color(2), lift: 4);
    final resting = _state == _Ball.resting;
    final out = r * (.65 + .18 * Curves.easeOut.transform(_high.clamp(0, 1)));
    look.circle(
      canvas,
      _center + Offset.fromDirection(resting ? _wheel + _angle : _angle, out),
      r * .058,
      const Color(0xFFF3F3F8),
      lift: 3,
    );
  }
}
