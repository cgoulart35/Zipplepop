import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import 'toy_state.dart';

class Wheels extends StatefulWidget {
  const Wheels({super.key});

  @override
  State<Wheels> createState() => _WheelsState();
}

class _Wheel {
  _Wheel({
    required this.ridges,
    required this.drag,
    required this.pitch,
    required this.sound,
  });

  final int ridges;

  /// How quickly the wheel slows down. Lower means heavier.
  final double drag;
  final double pitch;
  final Sfx sound;
  final fling = Fling();
  Rect rect = Rect.zero;
  double angle = 0;
  double speed = 0;
  int ridge = 0;
  int? pointer;
}

class _WheelsState extends ToyState<Wheels> {
  final _wheels = [
    _Wheel(ridges: 22, drag: .35, pitch: .7, sound: Sfx.click),
    _Wheel(ridges: 34, drag: .8, pitch: 1, sound: Sfx.tick),
    _Wheel(ridges: 14, drag: .18, pitch: .55, sound: Sfx.clack),
  ];

  @override
  String get semanticLabel =>
      'Three heavy wheels with different weights. Flick them and they coast.';

  @override
  void layout() {
    final gap = size.width * .05;
    final width = min((size.width - gap * 4) / 3, 190.0);
    final height = min(size.height * .8, 560.0);
    final left = (size.width - width * 3 - gap * 2) / 2;
    for (var i = 0; i < _wheels.length; i++) {
      _wheels[i].rect = Rect.fromLTWH(
        left + i * (width + gap),
        (size.height - height) / 2,
        width,
        height,
      );
    }
  }

  @override
  void down(int pointer, Offset at) {
    for (final wheel in _wheels) {
      if (wheel.pointer != null || !wheel.rect.inflate(8).contains(at)) {
        continue;
      }
      wheel
        ..pointer = pointer
        ..fling.reset();
      if (wheel.speed.abs() > 2) {
        feel.play(Sfx.thud, buzz: Buzz.heavy, pitch: wheel.pitch + .4);
      }
      wheel.speed = 0;
      return;
    }
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    for (final wheel in _wheels) {
      if (wheel.pointer != pointer) continue;
      final turn = delta.dy / (wheel.rect.height / 2);
      wheel.angle += turn;
      wheel.fling.add(turn, time);
      _click(wheel);
      wake();
    }
  }

  @override
  void up(int pointer) {
    for (final wheel in _wheels) {
      if (wheel.pointer != pointer) continue;
      wheel
        ..pointer = null
        ..speed = wheel.fling.velocity.clamp(-30, 30);
      wake();
    }
  }

  void _click(_Wheel wheel) {
    final ridge = (wheel.angle / (2 * pi) * wheel.ridges).floor();
    if (ridge == wheel.ridge) return;
    wheel.ridge = ridge;
    final pace = (wheel.speed.abs() / 30).clamp(0.0, 1.0);
    feel.play(
      wheel.sound,
      buzz: Buzz.tick,
      pitch: wheel.pitch * (1 + pace * .5),
      volume: .75 - pace * .35,
    );
  }

  @override
  bool step(double dt) {
    var busy = false;
    for (final wheel in _wheels) {
      if (wheel.pointer != null || wheel.speed == 0) continue;
      wheel.angle += wheel.speed * dt;
      wheel.speed *= exp(-wheel.drag * dt);
      wheel.speed -= wheel.speed.sign * min(wheel.speed.abs(), .3 * dt);
      _click(wheel);
      busy = true;
    }
    return busy;
  }

  @override
  void draw(Canvas canvas) {
    for (var w = 0; w < _wheels.length; w++) {
      final wheel = _wheels[w];
      final rect = wheel.rect;
      final radius = rect.height / 2;
      final shell = pill(rect, rect.width * .22);
      look.recess(canvas, pill(rect.inflate(9), rect.width * .28));
      look.solid(canvas, shell, look.color(w * 2), lift: 0);
      canvas.save();
      canvas.clipPath(shell);
      for (var i = 0; i < wheel.ridges; i++) {
        final angle = wheel.angle + i / wheel.ridges * 2 * pi;
        final facing = cos(angle);
        if (facing <= .05) continue;
        final y = rect.center.dy + sin(angle) * radius;
        final height = radius * 2.6 / wheel.ridges * facing;
        final marked = i == 0;
        look.solid(
          canvas,
          pill(
            Rect.fromCenter(
              center: Offset(rect.center.dx, y),
              width: rect.width * .8,
              height: max(height, 2),
            ),
          ),
          marked ? look.color(w * 2 + 3) : shade(look.color(w * 2), .18),
          lift: 2 * facing,
          light: true,
        );
      }
      // Darken the edges so the flat drawing reads as a cylinder.
      canvas.drawRect(
        rect,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0x59000000),
              Color(0x00000000),
              Color(0x00000000),
              Color(0x59000000),
            ],
            stops: [0, .3, .7, 1],
          ).createShader(rect),
      );
      canvas.restore();
    }
  }
}
