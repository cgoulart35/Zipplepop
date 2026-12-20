import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import 'toy_state.dart';

class Yoyo extends StatefulWidget {
  const Yoyo({super.key});

  @override
  State<Yoyo> createState() => _YoyoState();
}

enum _Throw { held, falling, sleeping, rising }

class _YoyoState extends ToyState<Yoyo> {
  var _state = _Throw.held;
  double _out = 0;
  double _speed = 0;
  double _spin = 0;
  double _angle = 0;
  double _swing = 0;
  double _swingSpeed = 0;
  int _notch = 0;
  int _turn = 0;
  double _radius = 50;
  Offset _hand = Offset.zero;
  final _fling = Fling();
  final _sideways = Fling();
  double _moved = 0;

  double get _string => size.height - _hand.dy - _radius * 2.4;

  @override
  String get semanticLabel =>
      'Flick down to throw it. Flick up or tap to bring it back.';

  @override
  void layout() {
    _radius = min(size.width * .17, size.height * .13).clamp(24.0, 92.0);
    _hand = Offset(size.width / 2, _radius * .9);
    _out = min(_out, _string);
  }

  @override
  void down(int pointer, Offset at) {
    _fling.reset();
    _sideways.reset();
    _moved = 0;
    feel.play(Sfx.tick, buzz: Buzz.light);
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    _fling.add(delta.dy, time);
    _sideways.add(delta.dx, time);
    _moved += delta.distance;
    if (_state == _Throw.sleeping) {
      _swingSpeed += delta.dx * .012;
      wake();
    }
  }

  @override
  void up(int pointer) {
    if (_state == _Throw.held && (_fling.velocity > 250 || _moved < 12)) {
      _state = _Throw.falling;
      _speed = (_fling.velocity * .6).clamp(500, 2200);
      _swingSpeed = (_sideways.velocity / 900).clamp(-1.5, 1.5);
      feel.play(Sfx.splash, buzz: Buzz.medium, pitch: 1.4, volume: .4);
    } else if (_state == _Throw.sleeping &&
        (_fling.velocity < -250 || _moved < 12)) {
      _state = _Throw.rising;
      // A tired yo-yo climbs slowly, but it always gets home.
      _speed = 500 + _spin * 22;
      feel.play(Sfx.boing, buzz: Buzz.heavy, pitch: 1.5, volume: .4);
    }
    wake();
  }

  @override
  bool step(double dt) {
    switch (_state) {
      case _Throw.held:
        break;
      case _Throw.falling:
        _speed += 1500 * dt;
        _out += _speed * dt;
        _spin = _speed / 34;
        if (_out >= _string) {
          _out = _string;
          _state = _Throw.sleeping;
          feel.play(Sfx.thud, buzz: Buzz.heavy);
        }
      case _Throw.sleeping:
        _spin *= exp(-.28 * dt);
        _spin = max(0, _spin - .9 * dt);
      case _Throw.rising:
        _out -= _speed * dt;
        _speed = max(380, _speed - 500 * dt);
        _spin = _speed / 34;
        if (_out <= 0) {
          _out = _spin = _swing = _swingSpeed = 0;
          _state = _Throw.held;
          feel.play(Sfx.clack, buzz: Buzz.heavy, pitch: .9);
        }
    }
    _swingSpeed += (-sin(_swing) * 11 - _swingSpeed * settle(.9)) * dt;
    _swing = (_swing + _swingSpeed * dt).clamp(-.5, .5);
    if (_swing.abs() < .002 && _swingSpeed.abs() < .01) {
      _swing = _swingSpeed = 0;
    }
    _angle += _spin * dt;
    final moving = _state == _Throw.falling || _state == _Throw.rising;
    final notch = _out ~/ 28;
    final turn = _angle ~/ pi;
    if (moving && notch != _notch) {
      feel.play(Sfx.zip, buzz: Buzz.light, pitch: .7 + _out / _string * .8);
    } else if (!moving && turn != _turn) {
      feel.play(
        Sfx.tick,
        buzz: Buzz.tick,
        pitch: .6 + (_spin / 60).clamp(0, 1),
        volume: .5,
      );
    }
    _notch = notch;
    _turn = turn;
    return _spin > 0 || _swing != 0 || _swingSpeed != 0;
  }

  @override
  void draw(Canvas canvas) {
    final drop = _out + _radius * 1.25;
    final at = _hand + Offset(sin(_swing), cos(_swing)) * drop;
    canvas.drawLine(
      _hand,
      at,
      Paint()
        ..strokeWidth = 3.5
        ..color = look.ink.withValues(alpha: .7),
    );
    // The loop around a finger.
    canvas.drawCircle(
      _hand,
      _radius * .2,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..color = look.ink.withValues(alpha: .7),
    );
    look.circle(canvas, at, _radius, look.color(0), lift: 8);
    look.circle(canvas, at, _radius * .74, look.color(2), lift: 0);
    final blur = calm ? 0.0 : (_spin / 50).clamp(0.0, 1.0);
    for (var i = 0; i < 4; i++) {
      final angle = _angle + i * pi / 2;
      if (blur > .1) {
        canvas.drawArc(
          Rect.fromCircle(center: at, radius: _radius * .5),
          angle - blur * 1.3,
          blur * 1.3,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = _radius * .24
            ..color = look.color(4).withValues(alpha: .35),
        );
      }
      look.circle(
        canvas,
        at + Offset.fromDirection(angle, _radius * .5),
        _radius * .14,
        look.color(4),
        lift: 0,
        light: true,
      );
    }
    look.circle(canvas, at, _radius * .2, look.color(0), lift: 2);
  }
}
