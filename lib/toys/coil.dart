import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import 'toy_state.dart';

class Coil extends StatefulWidget {
  const Coil({super.key});

  @override
  State<Coil> createState() => _CoilState();
}

/// A chunky hanging spring.
class _CoilState extends ToyState<Coil> {
  static const _turns = 13;

  Offset _pull = Offset.zero;
  Offset _speed = Offset.zero;
  int? _pointer;
  int _notch = 0;
  double _rest = 260;
  double _radius = 70;

  @override
  String get semanticLabel => 'Pull the spring, then let go.';

  @override
  void layout() {
    _rest = size.height * .4;
    _radius = min(size.width * .2, size.height * .17).clamp(26.0, 110.0);
  }

  @override
  void down(int pointer, Offset at) {
    if (_pointer != null) return;
    _pointer = pointer;
    _speed = Offset.zero;
    feel.play(Sfx.tick, buzz: Buzz.medium);
    wake();
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    if (pointer != _pointer) return;
    _pull += delta;
    _pull = Offset(
      _pull.dx.clamp(-size.width * .42, size.width * .42),
      _pull.dy.clamp(-_rest * .7, size.height * .46),
    );
    final notch = (_pull.distance / 16).floor();
    if (notch != _notch) {
      _notch = notch;
      // Higher and firmer as the tension builds.
      feel.play(
        Sfx.click,
        buzz: notch > 12 ? Buzz.heavy : Buzz.light,
        pitch: .6 + notch * .04,
        volume: .5,
      );
    }
    wake();
  }

  @override
  void up(int pointer) {
    if (pointer != _pointer) return;
    _pointer = null;
    final strength = _pull.distance / (size.height * .4);
    if (strength > .08) {
      feel.play(
        Sfx.boing,
        buzz: Buzz.heavy,
        pitch: 1.4 - strength * .5,
        volume: .4 + strength * .6,
      );
    }
    wake();
  }

  @override
  bool step(double dt) {
    if (_pointer != null) return false;
    final before = _speed.dy;
    _speed += (_pull * -150 - _speed * settle(1.5)) * dt;
    _pull += _speed * dt;
    if (before.sign != _speed.dy.sign && _pull.dy.abs() > 14) {
      feel.play(
        Sfx.thud,
        buzz: _pull.dy.abs() > 60 ? Buzz.medium : Buzz.light,
        pitch: _pull.dy > 0 ? .9 : 1.3,
        volume: (_pull.dy.abs() / 200).clamp(.08, .6),
      );
    }
    if (_pull.distance + _speed.distance * .1 > .6) return true;
    _pull = _speed = Offset.zero;
    return false;
  }

  @override
  void draw(Canvas canvas) {
    final top = Offset(size.width / 2, size.height * .06);
    final end = top + Offset(_pull.dx, max(_rest * .25, _rest + _pull.dy));
    final thick = _radius * .2;
    final flat = _radius * .28;
    // The middle lags behind the end, which gives it a lazy curve.
    Offset along(double t) => Offset(
      top.dx + (end.dx - top.dx) * t * t,
      top.dy + flat + (end.dy - top.dy - flat) * t,
    );
    // Back halves first, so the front of each turn passes over them.
    for (final front in [false, true]) {
      for (var i = 0; i < _turns; i++) {
        final from = along(i / _turns);
        final to = along((i + (front ? 1 : .5)) / _turns);
        final start = front ? along((i + .5) / _turns) : from;
        final side = front ? 1.0 : -1.0;
        final path = Path()
          ..moveTo(start.dx - _radius * side, start.dy)
          ..cubicTo(
            start.dx - _radius * side,
            start.dy + flat * side * 1.3,
            to.dx + _radius * side,
            to.dy + flat * side * 1.3,
            to.dx + _radius * side,
            to.dy,
          );
        final color = look.color(i);
        Paint stroke(double width, Color color) => Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = width
          ..color = color;
        if (look.finish == Finish.chunky) {
          canvas.drawPath(path, stroke(thick + 5, look.ink));
        }
        canvas.drawPath(
          path,
          stroke(thick, front ? color : shade(color, -.35)),
        );
        if (front) {
          canvas.drawPath(
            path.shift(Offset(0, -thick * .2)),
            stroke(thick * .25, Colors.white.withValues(alpha: .5)),
          );
        }
      }
    }
    look.solid(
      canvas,
      pill(
        Rect.fromCenter(center: top, width: _radius * 3, height: thick * 1.7),
      ),
      look.color(5),
    );
    look.circle(
      canvas,
      end + Offset(0, _radius * .75),
      _radius * .78,
      look.color(0),
      lift: 8,
    );
  }
}
