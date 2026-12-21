import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import 'toy_state.dart';

class GearStick extends StatefulWidget {
  const GearStick({super.key});

  @override
  State<GearStick> createState() => _GearStickState();
}

/// Clunk the stick through an H-shaped gate, from first to reverse.
class _GearStickState extends ToyState<GearStick> {
  static const _names = ['1', '2', '3', '4', '5', 'R'];

  /// Where the knob is in the gate: across from -1 to 1, along from -1 to 1.
  Offset _at = Offset.zero;
  Offset _speed = Offset.zero;
  int? _finger;
  int? _gear;
  double _needle = 0;
  double _shake = 0;

  Offset _center = Offset.zero;
  double _half = 100;

  @override
  String get semanticLabel => 'Drag the stick through the gears.';

  @override
  void layout() {
    final tall = size.height >= size.width;
    _half = min(size.width * .34, size.height * (tall ? .22 : .34));
    _center = tall
        ? Offset(size.width / 2, size.height * .6)
        : Offset(size.width * .38, size.height * .52);
  }

  /// Which gear sits at the end of each slot.
  int? _gearAt(Offset at) {
    if (at.dy.abs() < .9) return null;
    final column = (at.dx.round() + 1).clamp(0, 2);
    return column * 2 + (at.dy > 0 ? 1 : 0);
  }

  /// Moves the knob from [from] towards [to], keeping it in the gate.
  Offset _inGate(Offset from, Offset to) {
    final column = from.dx.roundToDouble().clamp(-1.0, 1.0);
    // In a slot, it can only move along it.
    if (from.dy.abs() > .02) return Offset(column, to.dy.clamp(-1.0, 1.0));
    final move = to - from;
    if (move.dy.abs() <= move.dx.abs()) {
      return Offset(to.dx.clamp(-1.0, 1.0), 0);
    }
    // Pushed up or down: the gate's edges guide it into the nearest slot, so
    // a wobbly sideways drag still gets there.
    final off = column - from.dx;
    if (off.abs() < .1) return Offset(column, to.dy.clamp(-1.0, 1.0));
    return Offset(from.dx + off.sign * min(off.abs(), move.dy.abs()), 0);
  }

  Offset get _knob => _center + _at * _half;

  @override
  void down(int pointer, Offset at) {
    if (_finger != null) return;
    _finger = pointer;
    _speed = Offset.zero;
    feel.play(Sfx.tick, buzz: Buzz.medium);
    wake();
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    if (pointer != _finger) return;
    _slide(_at + delta / _half);
    wake();
  }

  void _slide(Offset to) {
    final before = _at;
    // Short steps, so a quick swipe can't jump between slots.
    final step = (to - before) / 6;
    for (var i = 0; i < 6; i++) {
      _at = _inGate(_at, _at + step);
    }
    final crossed = (before.dx * 2).round() != (_at.dx * 2).round();
    if (crossed && _at.dy == 0) {
      feel.play(Sfx.tick, buzz: Buzz.tick, pitch: 1.2, volume: .5);
    }
    final gear = _gearAt(_at);
    if (gear != _gear) {
      if (gear != null) {
        _shake = 1;
        feel.play(Sfx.clack, buzz: Buzz.heavy, pitch: .7 + gear * .06);
        feel.play(Sfx.thud, buzz: Buzz.none, volume: .5);
      } else if (_gear != null) {
        feel.play(Sfx.click, buzz: Buzz.light, pitch: .8);
      }
      _gear = gear;
    }
  }

  @override
  void up(int pointer) {
    if (pointer != _finger) return;
    _finger = null;
    wake();
  }

  @override
  bool step(double dt) {
    var moving = false;
    if (_finger == null) {
      // Half-way along a slot, the springs pull it home: into the gear or back to
      // the middle line, where it centers on the third and fourth gears.
      final target = _at.dy.abs() > .55
          ? Offset(_at.dx, _at.dy.sign)
          : Offset(_at.dy.abs() <= .02 ? 0 : _at.dx, 0);
      final pull = (target - _at) * 260 - _speed * 22;
      _speed += pull * dt;
      final next = _at + _speed * dt;
      if ((next - target).distance < .004 && _speed.distance < .05) {
        _at = target;
        _speed = Offset.zero;
        _slide(target);
      } else {
        _slide(next);
        moving = true;
      }
    }
    final aim = switch (_gear) {
      null => .05,
      5 => .12,
      final gear => .2 + gear * .16,
    };
    if ((_needle - aim).abs() > .002) {
      _needle += (aim - _needle) * (1 - exp(-5 * dt));
      moving = true;
    }
    if (_shake > .01) {
      _shake *= exp(-settle(10) * dt);
      moving = true;
    } else {
      _shake = 0;
    }
    return moving;
  }

  @override
  void draw(Canvas canvas) {
    final plate = Rect.fromCenter(
      center: _center,
      width: _half * 2.9,
      height: _half * 2.9,
    );
    look.solid(canvas, pill(plate, _half * .4), look.color(5), lift: 8);
    // The gate.
    final gate = Path();
    final wide = _half * .17;
    gate.addRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(
          _center.dx - _half - wide,
          _center.dy - wide,
          _center.dx + _half + wide,
          _center.dy + wide,
        ),
        Radius.circular(wide),
      ),
    );
    for (var x = -1; x <= 1; x++) {
      gate.addRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(
            _center.dx + x * _half - wide,
            _center.dy - _half - wide,
            _center.dx + x * _half + wide,
            _center.dy + _half + wide,
          ),
          Radius.circular(wide),
        ),
      );
    }
    look.recess(canvas, gate);
    for (var i = 0; i < 6; i++) {
      final at =
          _center +
          Offset((i ~/ 2 - 1) * _half, (i.isEven ? -1 : 1) * _half * 1.32);
      look.label(
        canvas,
        _names[i],
        at,
        _half * .22,
        color: i == _gear ? look.color(2) : look.on(look.color(5)),
      );
    }
    _drawDial(canvas, plate);
    // The boot and stick lean towards the knob.
    final knob = _knob + Offset(sin(_shake * 30) * _shake * 4, 0);
    final foot = _center + _at * _half * .35;
    canvas.drawLine(foot, knob, stroke(_half * .16, const Color(0xFF8C96A6)));
    canvas.drawLine(
      foot.translate(-_half * .03, 0),
      knob.translate(-_half * .03, 0),
      stroke(_half * .04, Colors.white.withValues(alpha: .55)),
    );
    look.circle(canvas, foot, _half * .3, const Color(0xFF3A3F4C), lift: 2);
    look.circle(canvas, knob, _half * .3, look.color(0), lift: 10);
    look.label(
      canvas,
      _gear == null ? 'N' : _names[_gear!],
      knob,
      _half * .26,
      color: look.on(look.color(0)),
    );
  }

  /// A big dial shows how fast the gear would go.
  void _drawDial(Canvas canvas, Rect plate) {
    final tall = size.height >= size.width;
    final r = _half * (tall ? .62 : .78);
    final at = tall
        ? Offset(_center.dx, plate.top - r * 1.15)
        : Offset(plate.right + (size.width - plate.right) / 2, _center.dy);
    if (tall && at.dy - r < 4) return;
    look.circle(canvas, at, r, const Color(0xFFFFFBF0), lift: 6);
    for (var i = 0; i <= 10; i++) {
      final way = Offset.fromDirection(pi * .8 + i / 10 * pi * 1.4);
      canvas.drawLine(
        at + way * r * .72,
        at + way * r * (i.isEven ? .88 : .82),
        stroke(r * .05, const Color(0xFF3A2F45)),
      );
    }
    final needle = Offset.fromDirection(pi * .8 + _needle * pi * 1.4);
    canvas.drawLine(at, at + needle * r * .8, stroke(r * .07, look.color(0)));
    look.circle(canvas, at, r * .1, const Color(0xFF3A2F45), lift: 1);
  }
}
