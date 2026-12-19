import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import 'toy_state.dart';

class Cord extends StatefulWidget {
  const Cord({super.key});

  @override
  State<Cord> createState() => _CordState();
}

/// Yanking the cord spins up a heavy flywheel, like starting a mower.
class _CordState extends ToyState<Cord> {
  static const _topSpeed = 42.0;
  static const _spokes = 6;

  double _out = 0;
  double _sway = 0;
  double _angle = 0;
  double _speed = 0;
  int _notch = 0;
  int _spoke = 0;
  int? _pointer;
  Offset _hub = Offset.zero;
  double _radius = 100;

  double get _reach => max(60, size.height - _hub.dy - _radius - 110);

  @override
  String get semanticLabel =>
      'A pull cord. Yank it down to spin the heavy wheel.';

  @override
  void layout() {
    _radius = min(size.width * .34, size.height * .24).clamp(40.0, 190.0);
    _hub = Offset(size.width / 2, _radius + 18);
    _out = min(_out, _reach);
  }

  @override
  void down(int pointer, Offset at) {
    if (_pointer != null) return;
    _pointer = pointer;
    feel.play(Sfx.click, buzz: Buzz.medium);
    wake();
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    if (pointer != _pointer) return;
    final before = _out;
    _out = (_out + delta.dy).clamp(0, _reach);
    _sway = (_sway + delta.dx * .4).clamp(-40, 40);
    final pulled = _out - before;
    // The cord only grips the wheel on the way out.
    if (pulled > 0) _speed = min(_topSpeed, _speed + pulled * .035);
    final notch = _out ~/ 13;
    if (notch != _notch) {
      _notch = notch;
      feel.play(
        Sfx.zip,
        buzz: pulled > 0 ? Buzz.medium : Buzz.tick,
        pitch: .6 + _out / _reach,
      );
    }
    if (_out == _reach && before < _reach) {
      feel.play(Sfx.clack, buzz: Buzz.heavy, pitch: .7);
    }
    wake();
  }

  @override
  void up(int pointer) {
    if (pointer != _pointer) return;
    _pointer = null;
    wake();
  }

  @override
  bool step(double dt) {
    if (_pointer == null && _out > 0) {
      _out = max(0, _out - (500 + _out * 5) * dt);
      final notch = _out ~/ 26;
      if (notch != _notch) {
        _notch = notch;
        feel.play(Sfx.tick, buzz: Buzz.tick, pitch: 1.2, volume: .4);
      }
      if (_out == 0) feel.play(Sfx.clack, buzz: Buzz.heavy, pitch: 1.1);
    }
    _sway *= exp(-9 * dt);
    if (_sway.abs() < .3) _sway = 0;
    _angle += _speed * dt;
    _speed *= exp(-.32 * dt);
    _speed -= min(_speed, .5 * dt);
    final spoke = (_angle / (2 * pi) * _spokes).floor();
    if (spoke != _spoke) {
      _spoke = spoke;
      final pace = _speed / _topSpeed;
      feel.play(
        Sfx.tick,
        buzz: Buzz.tick,
        pitch: .55 + pace,
        volume: .7 - pace * .3,
      );
    }
    return _speed > 0 || _out > 0 && _pointer == null || _sway != 0;
  }

  @override
  void draw(Canvas canvas) {
    final handle = Offset(_hub.dx + _sway, _hub.dy + _radius + 46 + _out);
    final cord = Path()
      ..moveTo(_hub.dx, _hub.dy + _radius * .5)
      ..quadraticBezierTo(
        _hub.dx + _sway * .3,
        (_hub.dy + handle.dy) / 2,
        handle.dx,
        handle.dy,
      );
    canvas.drawPath(
      cord,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8
        ..strokeCap = StrokeCap.round
        ..color = look.ink.withValues(alpha: .75),
    );
    look.circle(canvas, _hub, _radius, look.color(5), lift: 10);
    look.recess(canvas, disc(_hub, _radius * .84));
    final blur = calm ? 0.0 : _speed / _topSpeed;
    for (var i = 0; i < _spokes; i++) {
      final angle = _angle + i * 2 * pi / _spokes;
      if (blur > .1) {
        canvas.drawArc(
          Rect.fromCircle(center: _hub, radius: _radius * .62),
          angle - blur * .9,
          blur * .9,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = _radius * .3
            ..color = look.color(i).withValues(alpha: .35),
        );
      }
      look.circle(
        canvas,
        _hub + Offset.fromDirection(angle, _radius * .62),
        _radius * .17,
        look.color(i),
        lift: 2,
        light: true,
      );
    }
    look.circle(canvas, _hub, _radius * .24, look.color(2), lift: 4);
    look.solid(
      canvas,
      pill(
        Rect.fromCenter(
          center: handle,
          width: min(150, size.width * .4),
          height: 44,
        ),
      ),
      look.color(0),
      lift: 8,
    );
  }
}
