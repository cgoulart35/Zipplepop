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

/// Pull a number round to the stop, and listen to it click back. Ten numbers
/// make a call: it rings at the other end, picks up, and plays the number
/// back as a tune. A few numbers do something else.
class _RotaryPhoneState extends ToyState<RotaryPhone> {
  /// Where the finger stop is, clockwise from the right.
  static const _stop = pi / 3;
  static const _gap = pi / 6.4;

  /// The phone's own number, printed in the middle of the dial. Calling it
  /// gets a busy line.
  static const _own = '5555550123';

  /// A note for each number, from 0 to 9, on a scale that always sounds kind.
  static const _scale = [
    .749, .841, 1.0, 1.1225, 1.26, 1.498, 1.682, 2.0, 2.245, 2.52, //
  ];

  /// Twinkle, Twinkle, Little Star, for dialing every hole in order: (note,
  /// beats).
  static const _song = [
    (1.0, 1), (1.0, 1), (1.498, 1), (1.498, 1), (1.682, 1), (1.682, 1), //
    (1.498, 2), (1.335, 1), (1.335, 1), (1.26, 1), (1.26, 1), (1.1225, 1),
    (1.1225, 1), (1.0, 2),
  ];

  double _turn = 0;
  int? _digit;
  int? _finger;
  double _grabbed = 0;
  double _pulled = 0;
  String _number = '';

  /// Clicks still to come as the dial runs back.
  int _pulses = 0;

  /// What happens on the line after dialing: (seconds from now, what).
  final _line = <(double, void Function())>[];
  double _lineTime = 0;
  String _status = '';

  /// The handset hops with each ring and note.
  double _hop = 0;

  Offset _center = Offset.zero;
  double _radius = 120;

  @override
  String get semanticLabel =>
      'Pull a number round to the stop and let go; dial ten to call.';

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
    // Dialing again hangs up a call, or starts a new number.
    if (_line.isNotEmpty || _status.isNotEmpty || _number.length >= 10) {
      _hangUp(quiet: true);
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
        _dialed();
      }
      moving = true;
    }
    if (_line.isNotEmpty) {
      _lineTime += dt;
      while (_line.isNotEmpty && _line.first.$1 <= _lineTime) {
        _line.removeAt(0).$2();
      }
      moving = true;
    }
    if (_hop > .01) {
      _hop *= exp(-settle(9) * dt);
      moving = true;
    } else {
      _hop = 0;
    }
    return moving;
  }

  /// Once a number is complete, the call goes through.
  void _dialed() {
    if (_number == '0') {
      _status = 'Operator';
      _ringOut(1);
      // A friendly three-note hello.
      for (final (i, pitch) in const [1.0, 1.26, 1.498].indexed) {
        _at(1.6 + i * .25, () => _tone(Sfx.chime, pitch, .5));
      }
      return _at(3, _hangUp);
    }
    if (_number.length < 10) return;
    if (_number == _own) {
      _status = 'Busy';
      for (var i = 0; i < 6; i++) {
        _at(.3 + i * .5, () => _tone(Sfx.note, .62, .3, buzz: Buzz.tick));
      }
      return _at(3.3, _hangUp);
    }
    final song = _number == '1234567890';
    var at = _ringOut(2) + .4;
    if (song) {
      for (final (pitch, beats) in _song) {
        _at(at, () => _tone(Sfx.note, pitch, .55));
        at += beats * .32;
      }
    } else {
      // Read out the way people say numbers: three, three, then four.
      for (var i = 0; i < _number.length; i++) {
        final pitch = _scale[int.parse(_number[i])];
        _at(at, () => _tone(Sfx.note, pitch, .55));
        at += i == 2 || i == 5 ? .44 : .26;
      }
    }
    _at(at + .5, _hangUp);
  }

  /// It rings [times] at the other end, then picks up. Returns when.
  double _ringOut(int times) {
    for (var i = 0; i < times; i++) {
      for (final gap in const [0, .16]) {
        _at(.4 + i * 1.1 + gap, () => _tone(Sfx.chime, 1.2, .3));
      }
    }
    final pickUp = .4 + times * 1.1;
    _at(pickUp, () {
      feel.play(Sfx.clack, buzz: Buzz.medium, pitch: 1.4, volume: .5);
      _hop = 1.4;
    });
    return pickUp;
  }

  void _at(double seconds, void Function() what) {
    if (_line.isEmpty) _lineTime = 0;
    _line
      ..add((_lineTime + seconds, what))
      ..sort((a, b) => a.$1.compareTo(b.$1));
  }

  void _tone(Sfx sfx, double pitch, double volume, {Buzz buzz = Buzz.light}) {
    feel.play(sfx, buzz: buzz, pitch: pitch, volume: volume);
    _hop = 1;
  }

  void _hangUp({bool quiet = false}) {
    _line.clear();
    _status = '';
    _number = '';
    if (!quiet) feel.play(Sfx.click, buzz: Buzz.light, pitch: .8, volume: .4);
  }

  @override
  void draw(Canvas canvas) {
    final r = _radius;
    final hop = calm ? _hop * .4 : _hop;
    final body = Rect.fromCenter(
      center: _center.translate(0, -r * .05),
      width: r * 2.5,
      height: r * 2.55,
    );
    look.solid(canvas, pill(body, r * .5), look.color(0), lift: 10);
    // The handset rests on top.
    canvas.save();
    canvas.translate(_center.dx, body.top);
    canvas.rotate(sin(hop * 9) * hop * .02);
    canvas.translate(0, -r * .02 - hop * 6);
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
      width: tall ? r * 2.3 : min(r * 2.3, (size.width - body.right) * .8),
      height: r * .42,
    );
    if (card.top > 4) {
      look.solid(canvas, pill(card, 10), const Color(0xFFFFFBF0), lift: 3);
      look.label(
        canvas,
        _status.isNotEmpty
            ? _status
            : _number.isEmpty
            ? '...'
            : _spaced(_number),
        card.center,
        min(r * .2, card.width / 8),
        color: const Color(0xFF3A2F45),
      );
    }
    _drawDial(canvas);
  }

  /// Shows a number the way it's written: (555) 555-0123.
  String _spaced(String n) => switch (n.length) {
    <= 3 => n,
    <= 6 => '(${n.substring(0, 3)}) ${n.substring(3)}',
    _ => '(${n.substring(0, 3)}) ${n.substring(3, 6)}-${n.substring(6)}',
  };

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
      'Zipple\n555-555-0123',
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
