import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import 'toy_state.dart';

class Pen extends StatefulWidget {
  const Pen({super.key});

  @override
  State<Pen> createState() => _PenState();
}

class _PenState extends ToyState<Pen> {
  /// How far the button is pushed, and how far the tip is out: 0 to 1.
  double _button = 0;
  double _tip = 0;
  double _clip = 0;
  double _clipSpeed = 0;
  bool _out = false;
  final _pressing = <int>{};
  int? _flicking;
  double _half = 40;
  double _top = 100;
  double _length = 500;

  @override
  String get semanticLabel => 'Click the pen. Pull its clip and let go.';

  @override
  void layout() {
    _length = size.height * .82;
    _top = size.height * .13;
    _half = min(size.width * .12, _length * .085).clamp(16.0, 62.0);
  }

  Rect get _clipArea => Rect.fromLTWH(
    size.width / 2 + _half * .7,
    _top + _length * .05,
    _half * 2.4,
    _length * .36,
  );

  @override
  void down(int pointer, Offset at) {
    if (_flicking == null && _clipArea.contains(at)) {
      _flicking = pointer;
      feel.play(Sfx.tick, buzz: Buzz.medium);
      return wake();
    }
    _pressing.add(pointer);
    feel.play(Sfx.click, buzz: Buzz.heavy, pitch: .9);
    wake();
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    if (pointer != _flicking) return;
    final before = (_clip * 6).floor();
    _clip = (_clip + delta.dx / (_half * 1.6)).clamp(0, 1);
    if ((_clip * 6).floor() != before) {
      feel.play(Sfx.tick, buzz: Buzz.light, pitch: .8 + _clip * .6);
    }
    wake();
  }

  @override
  void up(int pointer) {
    if (pointer == _flicking) {
      _flicking = null;
      if (_clip > .1) {
        feel.play(
          Sfx.boing,
          buzz: Buzz.heavy,
          pitch: 2 - _clip * .5,
          volume: .2 + _clip * .5,
        );
      }
      return wake();
    }
    if (!_pressing.remove(pointer) || _pressing.isNotEmpty) return;
    _out = !_out;
    feel.play(Sfx.clack, buzz: Buzz.medium, pitch: _out ? 1.35 : 1.05);
    wake();
  }

  @override
  bool step(double dt) {
    double ease(double value, double target) => (value - target).abs() < .004
        ? target
        : value + (target - value) * (1 - exp(-38 * dt));
    final pushed = _pressing.isNotEmpty ? 1.0 : (_out ? .45 : 0.0);
    final shown = _pressing.isNotEmpty ? 1.1 : (_out ? 1.0 : 0.0);
    _button = ease(_button, pushed);
    _tip = ease(_tip, shown);
    if (_flicking == null) {
      _clipSpeed += (-_clip * 2600 - _clipSpeed * settle(9)) * dt;
      _clip += _clipSpeed * dt;
      if (_clip.abs() < .004 && _clipSpeed.abs() < .2) {
        _clip = _clipSpeed = 0;
      }
    } else {
      _clipSpeed = 0;
    }
    return _button != pushed ||
        _tip != shown ||
        _flicking == null && (_clip != 0 || _clipSpeed != 0);
  }

  @override
  void draw(Canvas canvas) {
    final x = size.width / 2;
    final body = _length * .72;
    final neck = _top + body;
    final end = _top + _length * .9;
    Rect bar(double half, double top, double bottom) =>
        Rect.fromLTRB(x - half, top, x + half, bottom);
    // The ink tip, then the cone that hides it.
    final tip = end - _half * .3 + _tip * _half * .75;
    look.solid(
      canvas,
      Path()..addPolygon([
        Offset(x - _half * .2, end - _half),
        Offset(x + _half * .2, end - _half),
        Offset(x + _half * .12, tip),
        Offset(x, tip + _half * .28),
        Offset(x - _half * .12, tip),
      ], true),
      look.color(5),
      lift: 2,
    );
    look.solid(
      canvas,
      Path()..addPolygon([
        Offset(x - _half, neck - 4),
        Offset(x + _half, neck - 4),
        Offset(x + _half * .26, end),
        Offset(x - _half * .26, end),
      ], true),
      look.color(2),
    );
    final press = _length * .055 * (1 - _button);
    look.solid(
      canvas,
      pill(
        bar(_half * .5, _top - press - _half * .3, _top + _half),
        _half * .3,
      ),
      look.color(0),
      lift: 3,
    );
    look.solid(canvas, pill(bar(_half, _top, neck), _half * .4), look.color(4));
    // A soft grip with ridges.
    final grip = bar(_half * 1.08, neck - body * .32, neck - body * .03);
    look.solid(canvas, pill(grip, _half * .4), look.color(1), lift: 3);
    for (var i = 1; i < 7; i++) {
      final y = grip.top + grip.height * i / 7;
      canvas.drawLine(
        Offset(grip.left + _half * .3, y),
        Offset(grip.right - _half * .3, y),
        Paint()
          ..strokeWidth = 3.5
          ..strokeCap = StrokeCap.round
          ..color = shade(look.color(1), -.35).withValues(alpha: .6),
      );
    }
    // The clip bends from where it joins the barrel.
    canvas.save();
    canvas.translate(x + _half * .75, _top + _half * .6);
    canvas.rotate(-_clip * .3);
    look.solid(
      canvas,
      pill(Rect.fromLTWH(-_half * .2, 0, _half * .62, _length * .33)),
      look.color(0),
      lift: 5,
    );
    canvas.restore();
  }
}
