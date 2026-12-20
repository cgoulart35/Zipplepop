import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import 'toy_state.dart';

class Strings extends StatefulWidget {
  const Strings({super.key});

  @override
  State<Strings> createState() => _StringsState();
}

class _StringsState extends ToyState<Strings> {
  static const _count = 9;

  /// Two octaves of a pentatonic scale, so any strum sounds pleasant.
  static const _notes = [.5, .5625, .625, .75, .833, 1.0, 1.125, 1.25, 1.5];

  final _swing = List.filled(_count, 0.0);
  final _phase = List.filled(_count, 0.0);

  /// Where along each string it was plucked, from 0 to 1.
  final _where = List.filled(_count, .5);
  bool _wide = false;

  @override
  String get semanticLabel => 'Strum the strings, slow or fast.';

  @override
  void layout() => _wide = size.width > size.height;

  // Strings run across the short side, so there's a long way to strum.
  double get _span => size.longestSide;
  double _line(int i) => _span * (.1 + .8 * i / (_count - 1));
  double _across(Offset at) => _wide ? at.dx : at.dy;
  double _along(Offset at) =>
      (_wide ? at.dy : at.dx) / max(1, size.shortestSide);

  void _pluck(int i, double force, Offset at) {
    _swing[i] = max(_swing[i], force);
    _where[i] = _along(at).clamp(.12, .88);
    feel.play(
      Sfx.pluck,
      buzz: force > .6 ? Buzz.heavy : Buzz.medium,
      pitch: _notes[i],
      volume: .35 + force * .6,
    );
    wake();
  }

  @override
  void down(int pointer, Offset at) {
    for (var i = 0; i < _count; i++) {
      if ((_line(i) - _across(at)).abs() < _span * .035) _pluck(i, .7, at);
    }
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    final to = _across(at);
    final from = to - _across(delta);
    for (var i = 0; i < _count; i++) {
      if ((from - _line(i)) * (to - _line(i)) > 0 || from == to) continue;
      _pluck(i, ((to - from).abs() / 35).clamp(.3, 1), at);
    }
  }

  @override
  bool step(double dt) {
    var busy = false;
    for (var i = 0; i < _count; i++) {
      if (_swing[i] == 0) continue;
      busy = true;
      _phase[i] += dt * (calm ? 22 : 48);
      _swing[i] *= exp(-settle(2.6) * dt);
      if (_swing[i] < .01) _swing[i] = 0;
    }
    return busy;
  }

  @override
  void draw(Canvas canvas) {
    Offset place(double along, double across) =>
        _wide ? Offset(across, along) : Offset(along, across);
    final width = size.shortestSide;
    for (var i = 0; i < _count; i++) {
      final line = _line(i);
      final thick = 12.0 - i * .9;
      final bend = cos(_phase[i]) * _swing[i] * _span * .03;
      final start = place(width * .06, line);
      final end = place(width * .94, line);
      final peak = place(width * _where[i], line + bend * 2);
      final path = Path()
        ..moveTo(start.dx, start.dy)
        ..quadraticBezierTo(peak.dx, peak.dy, end.dx, end.dy);
      Paint stroke(double width, Color color) => Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = width
        ..color = color;
      if (_swing[i] > .02) {
        canvas.drawPath(
          path,
          stroke(thick * 3, look.color(i).withValues(alpha: .4 * _swing[i])),
        );
      }
      if (look.finish == Finish.chunky) {
        canvas.drawPath(path, stroke(thick + 5, look.ink));
      }
      canvas.drawPath(path, stroke(thick, look.color(i)));
      canvas.drawPath(
        path,
        stroke(thick * .25, Colors.white.withValues(alpha: .55)),
      );
      for (final peg in [start, end]) {
        look.circle(canvas, peg, 13, look.color(i + 3), lift: 3, light: true);
      }
    }
  }
}
