import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import 'toy_state.dart';

class Tape extends StatefulWidget {
  const Tape({super.key});

  @override
  State<Tape> createState() => _TapeState();
}

class _Scrap {
  _Scrap(this.at, this.length, this.color);

  Offset at;
  final double length;
  final int color;
  double speed = 0;
  double angle = 0;
}

/// A roll of tape. Pull a strip down, then snap it off sideways.
class _TapeState extends ToyState<Tape> {
  Offset _hub = Offset.zero;
  double _radius = 90;
  double _width = 80;
  double _out = 50;
  double _turn = 0;
  double _lean = 0;
  double _travel = 0;
  int _color = 1;
  int? _pointer;
  final _scraps = <_Scrap>[];

  double get _teeth => _hub.dy + _radius * 1.25;
  double get _reach => max(80, size.height - _teeth - 24);

  @override
  String get semanticLabel => 'Pull the tape down, then yank it sideways.';

  @override
  void layout() {
    _radius = min(size.width * .25, size.height * .19).clamp(34.0, 150.0);
    _width = _radius * .95;
    _hub = Offset(size.width / 2, _radius + 18);
    _out = min(_out, _reach);
    _scraps.clear();
  }

  @override
  void down(int pointer, Offset at) {
    if (_pointer != null) return;
    _pointer = pointer;
    _lean = 0;
    feel.play(Sfx.tick, buzz: Buzz.medium);
    wake();
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    if (pointer != _pointer) return;
    final pulled = min(_reach - _out, max(0.0, delta.dy));
    _out += pulled;
    _turn += pulled / _radius;
    _travel += pulled;
    if (_travel > 9) {
      _travel = 0;
      feel.play(
        Sfx.peel,
        buzz: Buzz.medium,
        // Faster pulls squeal.
        pitch: .7 + (pulled / 40).clamp(0, .7) + random.nextDouble() * .12,
        volume: .85,
      );
    }
    _lean = (_lean + delta.dx).clamp(-90, 90);
    if (_lean.abs() > 62 && _out > 70 && delta.dx.abs() > delta.dy.abs()) {
      _snap();
    }
    wake();
  }

  void _snap() {
    _scraps.add(
      _Scrap(Offset(_hub.dx, _teeth), _out, _color)..angle = -_lean / 400,
    );
    if (_scraps.length > 4) _scraps.removeAt(0);
    _out = 18;
    _lean = 0;
    _color++;
    _pointer = null;
    feel.play(Sfx.peel, buzz: Buzz.heavy, pitch: 1.5);
    feel.play(Sfx.clack, buzz: Buzz.none, pitch: 1.1, volume: .8);
  }

  @override
  void up(int pointer) {
    if (pointer != _pointer) return;
    _pointer = null;
    wake();
  }

  @override
  bool step(double dt) {
    if (_pointer == null) {
      _lean *= exp(-12 * dt);
      if (_lean.abs() < .4) _lean = 0;
    }
    for (final scrap in _scraps) {
      // Tape flutters, so it falls slowly.
      scrap
        ..speed = min(700, scrap.speed + 1500 * dt)
        ..angle += sin(scrap.at.dy / 60) * dt * 1.6
        ..at += Offset(
          sin(scrap.at.dy / 70) * (calm ? 30 : 130) * dt,
          scrap.speed * dt,
        );
    }
    _scraps.removeWhere((scrap) => scrap.at.dy > size.height + 30);
    return _scraps.isNotEmpty || _pointer == null && _lean != 0;
  }

  Path _strip(double length) {
    final half = _width / 2;
    final path = Path()
      ..moveTo(-half, 0)
      ..lineTo(half, 0)
      ..lineTo(half, length);
    const teeth = 9;
    for (var i = 1; i <= teeth * 2; i++) {
      path.lineTo(
        half - _width * i / (teeth * 2),
        length - (i.isOdd ? _width * .07 : 0),
      );
    }
    return path..close();
  }

  @override
  void draw(Canvas canvas) {
    for (final scrap in _scraps) {
      canvas.save();
      canvas.translate(scrap.at.dx, scrap.at.dy);
      canvas.rotate(scrap.angle);
      look.solid(
        canvas,
        _strip(scrap.length),
        look.color(scrap.color),
        lift: 3,
        light: true,
      );
      canvas.restore();
    }
    look.circle(canvas, _hub, _radius, look.color(_color), lift: 9);
    for (final ring in [.86, .74, .62]) {
      canvas.drawCircle(
        _hub,
        _radius * ring,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = shade(
            look.color(_color),
            look.dark ? .4 : -.25,
          ).withValues(alpha: .5),
      );
    }
    look.circle(canvas, _hub, _radius * .46, look.color(_color + 3), lift: 2);
    for (var i = 0; i < 3; i++) {
      look.circle(
        canvas,
        _hub + Offset.fromDirection(_turn + i * 2 * pi / 3, _radius * .26),
        _radius * .08,
        look.color(_color + 1),
        lift: 0,
        light: true,
      );
    }
    canvas.save();
    canvas.translate(_hub.dx, _hub.dy + _radius * .9);
    canvas.rotate(-_lean / 400);
    look.solid(
      canvas,
      _strip(_teeth - _hub.dy - _radius * .9 + _out),
      look.color(_color),
      lift: 4,
    );
    canvas.restore();
    // The cutter.
    look.solid(
      canvas,
      pill(
        Rect.fromCenter(
          center: Offset(_hub.dx, _teeth),
          width: _width * 1.5,
          height: 18,
        ),
        6,
      ),
      look.color(_color + 4),
      lift: 4,
    );
  }
}
