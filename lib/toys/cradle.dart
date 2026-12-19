import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import 'toy_state.dart';

class Cradle extends StatefulWidget {
  const Cradle({super.key});

  @override
  State<Cradle> createState() => _CradleState();
}

class _CradleState extends ToyState<Cradle> {
  static const _count = 5;

  final _angles = List.filled(_count, 0.0);
  final _speeds = List.filled(_count, 0.0);
  int? _pointer;
  int _held = 0;
  double _radius = 30;
  double _string = 200;
  Offset _hang = Offset.zero;

  @override
  String get semanticLabel =>
      "A Newton's cradle. Pull back a ball and let it swing.";

  @override
  void layout() {
    _radius = min(size.width * .07, size.height * .085).clamp(14.0, 52.0);
    _string = min(size.height * .55, size.width * .62);
    _hang = Offset(size.width / 2, (size.height - _string - _radius) / 2);
  }

  double _anchor(int i) => _hang.dx + (i - (_count - 1) / 2) * _radius * 2;

  Offset _ball(int i) =>
      Offset(_anchor(i), _hang.dy) +
      Offset(sin(_angles[i]), cos(_angles[i])) * _string;

  @override
  void down(int pointer, Offset at) {
    if (_pointer != null) return;
    final nearest = List.generate(_count, (i) => i).reduce(
      (a, b) => (_ball(a) - at).distance < (_ball(b) - at).distance ? a : b,
    );
    if ((_ball(nearest) - at).distance > _radius * 2) return;
    _pointer = pointer;
    _held = nearest;
    _speeds.fillRange(0, _count, 0);
    feel.play(Sfx.tick, buzz: Buzz.light);
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    if (pointer != _pointer) return;
    final from = at - Offset(_anchor(_held), _hang.dy);
    final angle = atan2(from.dx, max(from.dy, 1)).clamp(-1.15, 1.15);
    // Pulling a ball outwards carries the ones beyond it along too.
    for (var i = 0; i < _count; i++) {
      _speeds[i] = 0;
      _angles[i] = i == _held
          ? angle
          : i > _held
          ? max(0, angle)
          : min(0, angle);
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
    if (_pointer != null) return false;
    const passes = 8;
    final h = dt / passes;
    for (var pass = 0; pass < passes; pass++) {
      for (var i = 0; i < _count; i++) {
        _speeds[i] += -24 * sin(_angles[i]) * h;
        _speeds[i] *= exp(-.09 * h);
        _angles[i] += _speeds[i] * h;
      }
      // Equal masses trade speeds. Repeating carries the hit down the line.
      var impact = 0.0;
      for (var pair = 0; pair < _count; pair++) {
        for (var i = 0; i < _count - 1; i++) {
          if (_angles[i] < _angles[i + 1]) continue;
          final closing = _speeds[i] - _speeds[i + 1];
          if (closing > 0) {
            impact = max(impact, closing);
            final speed = _speeds[i];
            _speeds[i] = _speeds[i + 1];
            _speeds[i + 1] = speed;
          }
          final middle = (_angles[i] + _angles[i + 1]) / 2;
          _angles[i] = middle;
          _angles[i + 1] = middle;
        }
      }
      if (impact > .25) {
        feel.play(
          Sfx.clink,
          buzz: impact > 2 ? Buzz.medium : Buzz.light,
          volume: (impact / 5).clamp(.1, 1),
          pitch: .8,
        );
      }
    }
    var energy = 0.0;
    for (var i = 0; i < _count; i++) {
      energy = max(energy, _speeds[i].abs() + _angles[i].abs());
    }
    if (energy > .015) return true;
    _angles.fillRange(0, _count, 0);
    _speeds.fillRange(0, _count, 0);
    return false;
  }

  @override
  void draw(Canvas canvas) {
    final half = _radius * _count + _radius * 1.5;
    final string = Paint()
      ..color = look.ink.withValues(alpha: .55)
      ..strokeWidth = 2.5;
    for (var i = 0; i < _count; i++) {
      canvas.drawLine(Offset(_anchor(i), _hang.dy), _ball(i), string);
    }
    look.solid(
      canvas,
      pill(
        Rect.fromCenter(
          center: _hang,
          width: min(half * 2, size.width - 24),
          height: _radius * .7,
        ),
      ),
      look.color(5),
    );
    for (var i = 0; i < _count; i++) {
      look.circle(canvas, _ball(i), _radius, look.color(i), lift: 5);
    }
  }
}
