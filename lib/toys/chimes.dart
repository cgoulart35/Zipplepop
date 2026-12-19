import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/motion.dart';
import '../core/look.dart';
import 'toy_state.dart';

class Chimes extends StatefulWidget {
  const Chimes({super.key});

  @override
  State<Chimes> createState() => _ChimesState();
}

class _ChimesState extends ToyState<Chimes> {
  static const _count = 7;

  /// A pentatonic scale, so any order of notes sounds pleasant.
  static const _notes = [.42, .47, .53, .63, .71, .84, .94];

  final _angles = List.filled(_count, 0.0);
  final _speeds = List.filled(_count, 0.0);
  final _shine = List.filled(_count, 0.0);
  Vec3? _smooth;

  /// Angle the tubes hang at, which changes when the device is tilted.
  double _lean = 0;
  Offset _bar = Offset.zero;
  double _gap = 50;
  double _longest = 300;

  @override
  String get semanticLabel =>
      'Wind chimes. Brush across them, or sway your device.';

  @override
  Motion createMotion() => Motion(
    onGravity: (g) {
      final old = _smooth ?? g;
      _smooth = (
        x: old.x + (g.x - old.x) * .1,
        y: old.y + (g.y - old.y) * .1,
        z: old.z + (g.z - old.z) * .1,
      );
      final lean = (-_smooth!.x / 9.8 * .7).clamp(-.45, .45);
      final jolt = g.x - old.x;
      if (jolt.abs() > 2.5) {
        for (var i = 0; i < _count; i++) {
          _speeds[i] -= jolt * .05 * (.6 + random.nextDouble() * .8);
        }
        wake();
      }
      if ((lean - _lean).abs() > .02) {
        _lean = lean;
        wake();
      }
    },
  );

  @override
  void layout() {
    _gap = min(size.width * .86 / _count, 96);
    _longest = size.height * .68;
    _bar = Offset(size.width / 2, size.height * .1);
  }

  double get _width => _gap * .46;
  double _anchor(int i) => _bar.dx + (i - (_count - 1) / 2) * _gap;
  double _length(int i) => _longest * (1 - i * .075);

  /// The x position of tube [i] at height [y].
  double _tubeX(int i, double y) =>
      _anchor(i) + tan(_angles[i]) * (y - _bar.dy);

  bool _reaches(int i, double y) =>
      y > _bar.dy && y < _bar.dy + _length(i) * cos(_angles[i]);

  void _ring(int i, double force) {
    _shine[i] = 1;
    feel.play(
      Sfx.clink,
      buzz: force > .5 ? Buzz.medium : Buzz.light,
      pitch: _notes[i],
      volume: (.25 + force * .7).clamp(0, 1),
    );
  }

  @override
  void down(int pointer, Offset at) {
    for (var i = 0; i < _count; i++) {
      if (!_reaches(i, at.dy)) continue;
      if ((_tubeX(i, at.dy) - at.dx).abs() > _gap * .5) continue;
      _ring(i, .6);
      _speeds[i] += at.dx < _tubeX(i, at.dy) ? .8 : -.8;
    }
    wake();
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    for (var i = 0; i < _count; i++) {
      if (!_reaches(i, at.dy)) continue;
      final x = _tubeX(i, at.dy);
      final crossed = (at.dx - delta.dx - x) * (at.dx - x) <= 0;
      if (!crossed || delta.dx == 0) continue;
      final force = (delta.dx.abs() / 30).clamp(.2, 1.0);
      _speeds[i] += delta.dx.sign * force * 2.2;
      _ring(i, force);
    }
    wake();
  }

  @override
  bool step(double dt) {
    var energy = 0.0;
    for (var i = 0; i < _count; i++) {
      final pull = 9 * _longest / _length(i);
      _speeds[i] += -pull * sin(_angles[i] - _lean) * dt;
      _speeds[i] *= exp(-.75 * dt);
      _angles[i] = (_angles[i] + _speeds[i] * dt).clamp(-.8, .8);
      _shine[i] = max(0, _shine[i] - dt * 1.8);
      energy = max(
        energy,
        _speeds[i].abs() + (_angles[i] - _lean).abs() + _shine[i],
      );
    }
    for (var i = 0; i < _count - 1; i++) {
      final y = _bar.dy + _length(i + 1) * .95;
      final overlap = _tubeX(i, y) + _width - _tubeX(i + 1, y);
      if (overlap <= 0) continue;
      final share = overlap / (y - _bar.dy) / 2;
      _angles[i] -= share;
      _angles[i + 1] += share;
      final closing = _speeds[i] - _speeds[i + 1];
      if (closing <= 0) continue;
      final speed = _speeds[i];
      _speeds[i] = _speeds[i + 1] * .9;
      _speeds[i + 1] = speed * .9;
      if (closing > .35) {
        _ring(i, (closing / 4).clamp(0, 1));
        _shine[i + 1] = 1;
      }
    }
    return energy > .012;
  }

  @override
  void draw(Canvas canvas) {
    final string = Paint()
      ..color = look.ink.withValues(alpha: .5)
      ..strokeWidth = 2;
    for (var i = 0; i < _count; i++) {
      canvas.save();
      canvas.translate(_anchor(i), _bar.dy);
      canvas.rotate(-_angles[i]);
      final top = _longest * .1;
      canvas.drawLine(Offset.zero, Offset(0, top), string);
      final tube = Rect.fromLTRB(-_width / 2, top, _width / 2, _length(i));
      if (_shine[i] > 0) {
        canvas.drawPath(
          pill(tube.inflate(7)),
          Paint()..color = look.color(i).withValues(alpha: .35 * _shine[i]),
        );
      }
      look.solid(
        canvas,
        pill(tube),
        Color.lerp(look.color(i), Colors.white, _shine[i] * .35)!,
        lift: 4,
      );
      canvas.restore();
    }
    look.solid(
      canvas,
      pill(
        Rect.fromCenter(
          center: _bar,
          width: min(_gap * (_count + .4), size.width - 16),
          height: 26,
        ),
      ),
      look.color(1),
    );
  }
}
