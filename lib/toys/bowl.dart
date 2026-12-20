import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import 'toy_state.dart';

class Bowl extends StatefulWidget {
  const Bowl({super.key});

  @override
  State<Bowl> createState() => _BowlState();
}

class _BowlState extends ToyState<Bowl> {
  double _energy = 0;
  double _untilHum = 0;
  double _untilRing = 0;
  double _radius = 130;
  double _mallet = -pi / 2;
  bool _touching = false;
  final _rings = <double>[];

  Offset get _center => size.center(Offset.zero);

  @override
  String get semanticLabel => 'Circle the rim until it sings, or tap it.';

  @override
  void layout() => _radius = size.shortestSide * .34;

  void _sing(double volume, Buzz buzz) => feel.play(
    Sfx.bowl,
    buzz: buzz,
    // Barely rises, like a real one being pushed harder.
    pitch: 1 + _energy * .025,
    volume: volume,
  );

  @override
  void down(int pointer, Offset at) {
    _touching = true;
    _mallet = (at - _center).direction;
    _energy = min(1, _energy + .22);
    _sing(.45, Buzz.heavy);
    feel.play(Sfx.clink, buzz: Buzz.none, pitch: .5, volume: .35);
    _rings.add(0);
    wake();
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    final from = at - _center;
    if (from.distance < _radius * .25) return;
    final turn = wrapAngle(from.direction - _mallet);
    _mallet = from.direction;
    // Slow, steady circles work just as well as fast ones.
    _energy = min(1, _energy + min(turn.abs(), .16) * .045);
    wake();
  }

  @override
  void up(int pointer) => _touching = false;

  @override
  bool step(double dt) {
    _energy *= exp(-(_touching ? .1 : .3) * dt);
    if (_energy < .03) _energy = 0;
    if (_energy > 0) {
      _untilHum -= dt;
      if (_untilHum <= 0) {
        _untilHum = .55;
        _sing(
          _energy * _energy * .8 + .04,
          _energy > .7
              ? Buzz.medium
              : _energy > .3
              ? Buzz.light
              : Buzz.tick,
        );
      }
      _untilRing -= dt * _energy;
      if (_untilRing <= 0) {
        _untilRing = calm ? .7 : .3;
        _rings.add(0);
      }
    }
    for (var i = _rings.length - 1; i >= 0; i--) {
      _rings[i] += dt * .45;
      if (_rings[i] > 1) _rings.removeAt(i);
    }
    return _energy > 0 || _rings.isNotEmpty;
  }

  @override
  void draw(Canvas canvas) {
    final c = _center;
    for (final age in _rings) {
      canvas.drawCircle(
        c,
        _radius * (1 + age * .8),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 7 * (1 - age) + 1
          ..color = look
              .color(2)
              .withValues(alpha: (1 - age) * (.15 + _energy * .5)),
      );
    }
    look.circle(canvas, c, _radius, look.color(1), lift: 14);
    final inside = look.color(1);
    look.circle(canvas, c, _radius * .84, shade(inside, -.3), lift: 0);
    // Water inside shivers as the bowl sings.
    for (var i = 1; i < 5; i++) {
      final path = Path();
      for (var step = 0; step <= 72; step++) {
        final angle = step / 72 * 2 * pi;
        final ripple =
            _energy * _radius * .02 * sin(angle * 12 + i * 2) * (i / 4);
        final point =
            c + Offset.fromDirection(angle, _radius * .18 * i + ripple);
        step == 0
            ? path.moveTo(point.dx, point.dy)
            : path.lineTo(point.dx, point.dy);
      }
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..color = look.color(4).withValues(alpha: .25 + _energy * .6),
      );
    }
    look.circle(
      canvas,
      c + Offset.fromDirection(_mallet, _radius * .95),
      _radius * .15,
      look.color(0),
      lift: 8,
    );
  }
}
