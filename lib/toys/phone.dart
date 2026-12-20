import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import 'toy_state.dart';

class RotaryPhone extends StatefulWidget {
  const RotaryPhone({super.key});

  @override
  State<RotaryPhone> createState() => _RotaryPhoneState();
}

/// Pull a number round to the stop, and listen to it click back.
class _RotaryPhoneState extends ToyState<RotaryPhone> {
  /// Where the finger stop is, clockwise from the right.
  static const _stop = pi / 3;
  static const _gap = pi / 6.4;

  double _turn = 0;
  int? _digit;
  int? _finger;
  double _grabbed = 0;
  double _pulled = 0;
  String _number = '';

  /// Clicks still to come as the dial runs back.
  int _pulses = 0;
  double _ring = 0;

  Offset _center = Offset.zero;
  double _radius = 120;

  @override
  String get semanticLabel =>
      'Put a finger in a hole, pull it round to the stop, and let go.';

  @override
  void layout() {
    final tall = size.height >= size.width;
    _radius = tall
        ? min(size.width * .4, size.height * .3)
        : min(size.width * .25, size.height * .3);
    _center = Offset(
      tall ? size.width / 2 : size.width * .38,
      tall ? size.height * .58 : size.height * .56,
    );
  }

  /// The hole for [digit] (1 to 9, then 0) before the dial is turned.
  double _home(int digit) => _stop - (digit == 0 ? 10 : digit) * _gap - _gap;

  /// How far [digit] can be pulled.
  double _reach(int digit) => _stop - _home(digit);

  @override
  void down(int pointer, Offset at) {
    if (_finger != null || _pulses > 0 && _turn > .05) return;
    final from = at - _center;
    if (from.distance > _radius * 1.08 || from.distance < _radius * .42) {
      feel.play(Sfx.tick, buzz: Buzz.light, pitch: .8);
      return wake();
    }
    var best = 1;
    for (var digit = 0; digit < 10; digit++) {
      final gap = wrapAngle(from.direction - _home(digit) - _turn).abs();
      if (gap < wrapAngle(from.direction - _home(best) - _turn).abs()) {
        best = digit;
      }
    }
    _finger = pointer;
    _digit = best;
    _grabbed = from.direction;
    _pulled = _turn;
    feel.play(Sfx.click, buzz: Buzz.medium, pitch: 1.2);
    wake();
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    if (pointer != _finger) return;
    final digit = _digit!;
    final now = (at - _center).direction;
    _pulled += wrapAngle(now - _grabbed);
    _grabbed = now;
    final before = _turn;
    _turn = _pulled.clamp(0, _reach(digit));
    // The spring inside winds up with soft ticks.
    if ((before / .2).floor() != (_turn / .2).floor()) {
      feel.play(Sfx.tick, buzz: Buzz.tick, volume: .4, pitch: 1.4);
    }
    if (_turn == _reach(digit) && before < _turn) {
      feel.play(Sfx.clack, buzz: Buzz.heavy, pitch: .9);
    }
    wake();
  }

  @override
  void up(int pointer) {
    if (pointer != _finger) return;
    _finger = null;
    final digit = _digit!;
    if (_turn >= _reach(digit) - .05) {
      _pulses = digit == 0 ? 10 : digit;
      if (_number.length >= 7) _number = '';
      _number += '$digit';
    }
    wake();
  }

  @override
  bool step(double dt) {
    var moving = false;
    if (_finger == null && _turn > 0) {
      // It runs back at a steady speed, clicking once per number.
      final before = _turn;
      _turn = max(0, _turn - dt * 5.2);
      final digit = _digit ?? 1;
      final first = _reach(digit) - _gap * .5;
      for (var n = 0; n < _pulses; n++) {
        final at = first - n * _gap;
        if (before > at && _turn <= at) {
          feel.play(Sfx.tick, buzz: Buzz.light, pitch: .95);
        }
      }
      if (_turn == 0) {
        _pulses = 0;
        feel.play(Sfx.clack, buzz: Buzz.medium, volume: .5, pitch: 1.3);
        if (_number.length == 7) {
          _ring = 1.6;
        }
      }
      moving = true;
    }
    if (_ring > 0) {
      final before = _ring;
      _ring = max(0, _ring - dt);
      // Two short rings, the way old phones did.
      for (final at in const [1.5, 1.2, .7, .4]) {
        if (before > at && _ring <= at) {
          feel.play(Sfx.chime, buzz: Buzz.medium, pitch: 1.6, volume: .6);
        }
      }
      if (_ring == 0) _number = '';
      moving = true;
    }
    return moving;
  }

  @override
  void draw(Canvas canvas) {
    final r = _radius;
    final ringing = _ring > 0 && !calm
        ? sin(_ring * 70) * (_ring % .5 > .2 ? 1 : 0)
        : 0.0;
    final body = Rect.fromCenter(
      center: _center.translate(0, -r * .05),
      width: r * 2.5,
      height: r * 2.55,
    );
    look.solid(canvas, pill(body, r * .5), look.color(0), lift: 10);
    // The handset rests on top.
    canvas.save();
    canvas.translate(_center.dx, body.top);
    canvas.rotate(ringing * .03);
    canvas.translate(0, -r * .02 - ringing.abs() * 5);
    final handle = Rect.fromCenter(
      center: Offset.zero,
      width: r * 1.7,
      height: r * .32,
    );
    for (final side in const [-1.0, 1.0]) {
      look.solid(
        canvas,
        pill(
          Rect.fromCenter(
            center: Offset(side * r * .95, r * .05),
            width: r * .62,
            height: r * .5,
          ),
        ),
        shade(look.color(0), -.12),
        lift: 6,
      );
    }
    look.solid(canvas, pill(handle), shade(look.color(0), -.06), lift: 6);
    canvas.restore();
    // The number so far, on a little card.
    final tall = size.height >= size.width;
    final card = Rect.fromCenter(
      center: tall
          ? Offset(_center.dx, body.top - r * .65)
          : Offset(body.right + (size.width - body.right) / 2, _center.dy),
      width: tall ? r * 1.8 : min(r * 1.8, (size.width - body.right) * .8),
      height: r * .42,
    );
    if (card.top > 4) {
      look.solid(canvas, pill(card, 10), const Color(0xFFFFFBF0), lift: 3);
      look.label(
        canvas,
        _number.isEmpty ? '...' : _spaced(_number),
        card.center,
        r * .22,
        color: const Color(0xFF3A2F45),
      );
    }
    _drawDial(canvas);
  }

  String _spaced(String number) => number.length > 3
      ? '${number.substring(0, 3)} ${number.substring(3)}'
      : number;

  void _drawDial(Canvas canvas) {
    final r = _radius;
    final hole = r * .135;
    final ring = r * .78;
    final plate = look.color(4);
    look.circle(canvas, _center, r, const Color(0xFFF7F1E3), lift: 4);
    // Numbers sit on the plate underneath, and show through the holes.
    for (var digit = 0; digit < 10; digit++) {
      final at = _center + Offset.fromDirection(_home(digit), ring);
      look.label(
        canvas,
        '$digit',
        at,
        hole * 1.05,
        color: const Color(0xFF3A2F45),
      );
    }
    final holes = Path();
    for (var digit = 0; digit < 10; digit++) {
      holes.addOval(
        Rect.fromCircle(
          center: _center + Offset.fromDirection(_home(digit) + _turn, ring),
          radius: hole,
        ),
      );
    }
    final wheel = Path.combine(
      PathOperation.difference,
      disc(_center, r * .97),
      holes,
    );
    look.solid(canvas, wheel, plate, lift: 3);
    for (var digit = 0; digit < 10; digit++) {
      canvas.drawCircle(
        _center + Offset.fromDirection(_home(digit) + _turn, ring),
        hole,
        stroke(r * .02, shade(plate, -.3)),
      );
    }
    look.circle(canvas, _center, r * .42, const Color(0xFFFFFBF0), lift: 2);
    look.label(
      canvas,
      'Zipple\n0 1 2 3',
      _center,
      r * .1,
      color: const Color(0xFF6A5F75),
    );
    // The finger stop.
    final stop = Offset.fromDirection(_stop + .03);
    canvas.drawLine(
      _center + stop * r * .9,
      _center + stop * r * 1.1,
      stroke(r * .07, const Color(0xFFB9C2CF)),
    );
  }
}
