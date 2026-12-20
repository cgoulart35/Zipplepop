import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import 'toy_state.dart';

class Belt extends StatefulWidget {
  const Belt({super.key});

  @override
  State<Belt> createState() => _BeltState();
}

/// A seat belt: pull the strap down, click it in, press to release.
class _BeltState extends ToyState<Belt> {
  double _out = 0;
  double _speed = 0;
  double _side = 0;
  bool _locked = false;
  int? _pointer;
  bool _pressing = false;
  double _travel = 0;
  double _unit = 60;
  Offset _reel = Offset.zero;
  Rect _buckle = Rect.zero;
  Rect _button = Rect.zero;

  /// How far the strap must come out for the tongue to reach the buckle.
  double get _reach => _buckle.top - _reel.dy + _unit * .12;

  Offset get _tongue => Offset(_reel.dx + _side, _reel.dy + _unit * .9 + _out);

  double get _full => _reach - _unit * .9;

  @override
  String get semanticLabel =>
      'Pull the strap down until it clicks. Press the button to let go.';

  @override
  void layout() {
    _unit = min(size.width * .2, size.height * .13).clamp(34.0, 120.0);
    _reel = Offset(size.width / 2, _unit * .55);
    _buckle = Rect.fromCenter(
      center: Offset(size.width / 2, size.height - _unit * 1.75),
      width: _unit * 1.7,
      height: _unit * 1.9,
    );
    _button = Rect.fromCenter(
      center: _buckle.center.translate(0, _unit * .35),
      width: _unit * 1.15,
      height: _unit * .7,
    );
    _out = _locked ? _full : 0;
    _speed = 0;
  }

  @override
  void down(int pointer, Offset at) {
    if (_pointer != null) return;
    if (_locked) {
      if (_buckle.inflate(16).contains(at)) {
        _pressing = true;
        _pointer = pointer;
        feel.play(Sfx.click, buzz: Buzz.heavy);
      } else {
        // A locked belt only tugs.
        _speed = 0;
        feel.play(Sfx.clack, buzz: Buzz.medium, pitch: .7, volume: .5);
      }
    } else {
      _pointer = pointer;
      feel.play(Sfx.tick, buzz: Buzz.light);
    }
    wake();
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    if (pointer != _pointer || _locked || _pressing) return;
    final before = _out;
    _out = (_out + delta.dy).clamp(0, _full);
    _side = (_side + delta.dx * .5).clamp(-_unit, _unit);
    _travel += (_out - before).abs();
    if (_travel > 13) {
      _travel = 0;
      feel.play(Sfx.zip, buzz: Buzz.light, pitch: .7 + _out / _full * .5);
    }
    // The tongue finds the slot by itself when it is close.
    if (_out >= _full - _unit * .12) {
      _locked = true;
      _out = _full;
      _side = 0;
      _pointer = null;
      feel.play(Sfx.clack, buzz: Buzz.heavy);
      feel.play(Sfx.click, buzz: Buzz.none, pitch: .8);
    }
    wake();
  }

  @override
  void up(int pointer) {
    if (pointer != _pointer) return;
    _pointer = null;
    if (_pressing) {
      _pressing = false;
      _locked = false;
      _speed = 500;
      feel.play(Sfx.clack, buzz: Buzz.heavy, pitch: 1.3);
    }
    wake();
  }

  @override
  bool step(double dt) {
    if (_pointer != null || _locked) return false;
    _side *= exp(-8 * dt);
    if (_out == 0) return _side.abs() > .3;
    _speed = min(_speed + 2400 * dt, calm ? 900 : 1900);
    _out -= _speed * dt;
    _travel += _speed * dt;
    if (_travel > 26) {
      _travel = 0;
      feel.play(Sfx.zip, buzz: Buzz.light, pitch: 1.4 - _out / _full * .6);
    }
    if (_out <= 0) {
      _out = _speed = 0;
      feel.play(Sfx.thud, buzz: Buzz.heavy, pitch: 1.3);
    }
    return true;
  }

  @override
  void draw(Canvas canvas) {
    final tip = _tongue;
    final wide = _unit * .46;
    final strap = Path()
      ..addPolygon([
        _reel.translate(-wide, 0),
        _reel.translate(wide, 0),
        tip.translate(wide, -_unit * .3),
        tip.translate(-wide, -_unit * .3),
      ], true);
    look.solid(canvas, strap, look.color(5), lift: 3);
    // Ribs woven into the strap, which move with it.
    final rib = Paint()
      ..strokeWidth = 2
      ..color = Colors.black.withValues(alpha: .16);
    canvas.save();
    canvas.clipPath(strap);
    for (var y = tip.dy - _unit * .3; y > _reel.dy; y -= _unit * .16) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), rib);
    }
    canvas.restore();
    // The metal tongue, with the strap looped through it.
    final metal = look.dark ? const Color(0xFFB4B9CC) : const Color(0xFFA9AEBF);
    final tongue = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: tip.translate(0, -_unit * .25),
            width: _unit * 1.36,
            height: _unit * .42,
          ),
          Radius.circular(_unit * .12),
        ),
      );
    final blade = pill(
      Rect.fromCenter(
        center: tip.translate(0, _unit * .24),
        width: _unit * .74,
        height: _unit * .68,
      ),
      _unit * .1,
    );
    look.solid(canvas, blade, metal, lift: _locked ? 0 : 3);
    canvas.drawPath(
      pill(
        Rect.fromCenter(
          center: tip.translate(0, _unit * .3),
          width: _unit * .34,
          height: _unit * .2,
        ),
        4,
      ),
      Paint()..color = Colors.black.withValues(alpha: .4),
    );
    look.solid(canvas, tongue, metal, lift: 3);
    look.solid(
      canvas,
      pill(
        Rect.fromCenter(center: _reel, width: _unit * 1.7, height: _unit * .8),
        _unit * .2,
      ),
      look.color(4),
    );
    // The buckle hides the end of the tongue.
    look.solid(
      canvas,
      pill(
        Rect.fromCenter(
          center: Offset(_buckle.center.dx, _buckle.bottom + _unit * .5),
          width: wide * 2,
          height: _unit * 1.6,
        ),
        6,
      ),
      look.color(5),
      lift: 0,
    );
    look.solid(canvas, pill(_buckle, _unit * .24), look.color(4));
    canvas.drawPath(
      pill(
        Rect.fromCenter(
          center: Offset(_buckle.center.dx, _buckle.top + _unit * .2),
          width: _unit * .95,
          height: _unit * .14,
        ),
      ),
      Paint()..color = Colors.black.withValues(alpha: .45),
    );
    final button = _button.shift(Offset(0, _pressing ? 4 : 0));
    look.recess(canvas, pill(_button.inflate(5), _unit * .18));
    look.solid(
      canvas,
      pill(button, _unit * .14),
      look.color(0),
      lift: _pressing ? 0 : 4,
    );
    look.label(
      canvas,
      'PRESS',
      button.center,
      _unit * .24,
      color: look.on(look.color(0)),
    );
  }
}
