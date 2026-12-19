import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import 'toy_state.dart';

class Orb extends StatefulWidget {
  const Orb({super.key});

  @override
  State<Orb> createState() => _OrbState();
}

/// Breathes while held, with a pulse that can be followed with eyes closed.
class _OrbState extends ToyState<Orb> {
  static const _in = 4.0;
  static const _out = 6.0;

  final _pointers = <int>{};
  double _time = 0;
  double _full = 0;
  double _untilPulse = 0;

  bool get _held => _pointers.isNotEmpty;
  bool get _breathingIn => _time < _in;

  @override
  String get semanticLabel =>
      'A breathing orb. Hold it and breathe along with the pulses.';

  @override
  void down(int pointer, Offset at) {
    _pointers.add(pointer);
    if (_pointers.length > 1) return;
    _time = 0;
    _untilPulse = .3;
    feel.play(Sfx.thud, pitch: .8, volume: .3);
    wake();
  }

  @override
  void up(int pointer) {
    _pointers.remove(pointer);
    wake();
  }

  @override
  bool step(double dt) {
    if (_held) {
      final wasIn = _breathingIn;
      _time = (_time + dt) % (_in + _out);
      if (wasIn != _breathingIn) {
        feel.play(
          Sfx.clink,
          buzz: Buzz.medium,
          pitch: _breathingIn ? .5 : .4,
          volume: .25,
        );
      }
      // Pulses quicken while filling and slow down while emptying.
      _untilPulse -= dt;
      if (_untilPulse <= 0) {
        _untilPulse = _breathingIn
            ? .5 - .32 * _time / _in
            : .22 + .6 * (_time - _in) / _out;
        feel.play(
          Sfx.thud,
          buzz: _breathingIn ? Buzz.light : Buzz.tick,
          pitch: .6 + _full * .3,
          volume: .12,
        );
      }
    }
    final target = !_held
        ? 0.0
        : _breathingIn
        ? (1 - cos(_time / _in * pi)) / 2
        : (1 + cos((_time - _in) / _out * pi)) / 2;
    _full += (target - _full) * (1 - exp(-6 * dt));
    if (!_held && _full < .002) _full = 0;
    return _held || _full > 0;
  }

  @override
  void draw(Canvas canvas) {
    final center = size.center(Offset.zero);
    final unit = size.shortestSide * .24;
    for (var ring = 3; ring > 0; ring--) {
      canvas.drawCircle(
        center,
        unit * (1 + _full * .55) * (1 + ring * (.08 + _full * .13)),
        Paint()..color = look.color(5 - ring).withValues(alpha: .16),
      );
    }
    final radius = unit * (1 + _full * .55);
    look.circle(canvas, center, radius, look.color(4), lift: 12);
    look.label(
      canvas,
      !_held
          ? 'Hold me'
          : _breathingIn
          ? 'In'
          : 'Out',
      center,
      unit * .28,
      color: Colors.white,
    );
  }
}
