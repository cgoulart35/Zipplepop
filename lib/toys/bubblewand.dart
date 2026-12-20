import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import 'toy_state.dart';

class BubbleWand extends StatefulWidget {
  const BubbleWand({super.key});

  @override
  State<BubbleWand> createState() => _BubbleWandState();
}

class _Bubble {
  _Bubble(this.at, this.radius, this.color);

  Offset at;
  double radius;
  final int color;
  Offset speed = Offset.zero;
  double phase = 0;

  /// Seconds since it popped, or null while it is whole.
  double? popped;
}

/// Drag to blow soap bubbles. Tap them to pop them.
class _BubbleWandState extends ToyState<BubbleWand> {
  static const _most = 45;

  final _bubbles = <_Bubble>[];
  final _growing = <int, _Bubble>{};

  /// Fingers that came down on a bubble. They pop, and leave the wand alone.
  final _poking = <int>{};
  Offset _wand = Offset.zero;
  double _unit = 40;
  double _time = 0;
  int _color = 0;

  @override
  String get semanticLabel => 'Drag to blow bubbles. Tap a bubble to pop it.';

  @override
  void layout() {
    _unit = (size.shortestSide * .1).clamp(26.0, 64.0);
    _wand = Offset(size.width / 2, size.height * .66);
    _growing.clear();
    _bubbles
      ..clear()
      ..addAll([
        for (final (x, y, r) in const [
          (.22, .2, 1.0),
          (.68, .14, .7),
          (.48, .34, 1.3),
          (.82, .42, .9),
          (.2, .5, .6),
        ])
          _Bubble(Offset(size.width * x, size.height * y), _unit * r, _color++),
      ]);
  }

  @override
  void down(int pointer, Offset at) {
    for (final bubble in _bubbles.reversed) {
      if (bubble.popped != null) continue;
      if ((bubble.at - at).distance > bubble.radius + 12) continue;
      _pop(bubble);
      _poking.add(pointer);
      return wake();
    }
    _wand = at;
    feel.play(Sfx.tick, buzz: Buzz.light);
    _start(pointer, at);
    wake();
  }

  void _start(int pointer, Offset at) {
    if (_bubbles.length >= _most) return;
    final bubble = _Bubble(at, _unit * .16, _color++)
      ..phase = random.nextDouble() * 2 * pi;
    _growing[pointer] = bubble;
    _bubbles.add(bubble);
  }

  void _pop(_Bubble bubble) {
    bubble.popped = 0;
    feel.play(
      Sfx.pop,
      buzz: Buzz.medium,
      pitch: (1.9 - bubble.radius / _unit * .7).clamp(.7, 1.9),
    );
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    if (!_poking.contains(pointer)) _wand = at;
    final bubble = _growing[pointer];
    if (bubble == null) {
      // Swiping through bubbles pops them too.
      for (final other in _bubbles) {
        if (other.popped == null && (other.at - at).distance < other.radius) {
          _pop(other);
        }
      }
      return wake();
    }
    bubble
      ..at = at
      ..radius += delta.distance * .13
      ..speed = delta * 9;
    if (bubble.radius > _unit * (.55 + (bubble.color * 7 % 5) * .17)) {
      _release(pointer);
      _start(pointer, at);
    }
    wake();
  }

  void _release(int pointer) {
    final bubble = _growing.remove(pointer);
    if (bubble == null) return;
    if (bubble.radius < _unit * .22) {
      _bubbles.remove(bubble);
      return;
    }
    feel.play(
      Sfx.splash,
      buzz: Buzz.light,
      pitch: 1.8 - bubble.radius / _unit * .6,
      volume: .3,
    );
  }

  @override
  void up(int pointer) {
    _poking.remove(pointer);
    _release(pointer);
    wake();
  }

  @override
  bool step(double dt) {
    _time += dt;
    for (final bubble in _bubbles) {
      if (bubble.popped case final popped?) {
        bubble.popped = popped + dt;
        continue;
      }
      if (_growing.containsValue(bubble)) continue;
      // Small ones drift up faster, and all of them wander.
      final rise = -70 - 30 * (1 - (bubble.radius / _unit).clamp(0.0, 1.0));
      final sway = calm ? 0.0 : sin(_time * 1.5 + bubble.phase) * 34;
      bubble.speed +=
          (Offset(sway, rise) - bubble.speed) * (1 - exp(-1.8 * dt));
      bubble.at += bubble.speed * dt;
      final r = bubble.radius;
      bubble.at = Offset(
        bubble.at.dx.clamp(r, max(r, size.width - r)),
        bubble.at.dy,
      );
      // They burst quietly by themselves at the top.
      if (bubble.at.dy < r) {
        bubble.popped = 0;
        feel.play(Sfx.pop, buzz: Buzz.tick, pitch: 1.7, volume: .2);
      }
    }
    _bubbles.removeWhere((bubble) => (bubble.popped ?? 0) > .3);
    return _bubbles.any((bubble) => !_growing.containsValue(bubble));
  }

  @override
  void draw(Canvas canvas) {
    final ring = _unit * .62;
    look.solid(
      canvas,
      pill(
        Rect.fromLTRB(
          _wand.dx - _unit * .13,
          _wand.dy + ring,
          _wand.dx + _unit * .13,
          _wand.dy + ring + _unit * 3,
        ),
      ),
      look.color(5),
    );
    look.solid(
      canvas,
      Path()
        ..fillType = PathFillType.evenOdd
        ..addOval(Rect.fromCircle(center: _wand, radius: ring * 1.2))
        ..addOval(Rect.fromCircle(center: _wand, radius: ring * .84)),
      look.color(0),
      lift: 3,
    );
    for (final bubble in _bubbles) {
      final color = look.color(bubble.color);
      if (bubble.popped case final popped?) {
        final t = popped / .3;
        final dot = Paint()..color = color.withValues(alpha: 1 - t);
        for (var i = 0; i < 8; i++) {
          canvas.drawCircle(
            bubble.at +
                Offset.fromDirection(
                  i * pi / 4,
                  bubble.radius * (.9 + t * (calm ? .2 : .5)),
                ),
            3.5 * (1 - t) + 1,
            dot,
          );
        }
        continue;
      }
      _drawBubble(canvas, bubble, color);
    }
  }

  void _drawBubble(Canvas canvas, _Bubble bubble, Color color) {
    final r = bubble.radius;
    final wobble = calm ? 0.0 : sin(_time * 5 + bubble.phase) * .035;
    final shape = Rect.fromCenter(
      center: bubble.at,
      width: r * 2 * (1 + wobble),
      height: r * 2 * (1 - wobble),
    );
    final next = look.color(bubble.color + 2);
    canvas.drawOval(
      shape,
      Paint()
        ..shader = RadialGradient(
          colors: [
            color.withValues(alpha: .05),
            color.withValues(alpha: .16),
            next.withValues(alpha: .5),
          ],
          stops: const [0, .7, 1],
        ).createShader(shape),
    );
    canvas.drawOval(
      shape,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..shader = SweepGradient(
          colors: [color, next, look.color(bubble.color + 4), color],
        ).createShader(shape),
    );
    canvas.drawArc(
      shape.deflate(r * .2),
      -2.6,
      .8,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = max(2, r * .1)
        ..color = const Color(0xD9FFFFFF),
    );
  }
}
