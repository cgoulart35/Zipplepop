import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import 'toy_state.dart';

class Bubbles extends StatefulWidget {
  const Bubbles({super.key});

  @override
  State<Bubbles> createState() => _BubblesState();
}

class _Bubble {
  _Bubble(this.at, this.color);

  final Offset at;
  final int color;
  bool popped = false;

  /// 0 when full, 1 when flat.
  double flat = 0;

  /// Seconds until this bubble refills.
  double refill = 0;
}

class _BubblesState extends ToyState<Bubbles> {
  var _bubbles = <_Bubble>[];
  double _radius = 30;

  @override
  String get semanticLabel =>
      "Tap or swipe to pop. They refill when they're all gone.";

  @override
  void layout() {
    // Comfortable finger-sized bubbles that grow a little on big screens.
    final cell = (size.shortestSide / 5).clamp(58.0, 104.0);
    _radius = cell * .42;
    final rowHeight = cell * .9;
    final columns = max(2, ((size.width - 24) / cell - .5).floor());
    final rows = max(1, ((size.height - 24 - cell) / rowHeight).floor() + 1);
    final left = (size.width - (columns + .5) * cell) / 2 + cell / 2;
    final top = (size.height - (rows - 1) * rowHeight) / 2;
    _bubbles = [
      for (var row = 0; row < rows; row++)
        for (var column = 0; column < columns; column++)
          _Bubble(
            Offset(
              left + (column + (row.isOdd ? .5 : 0)) * cell,
              top + row * rowHeight,
            ),
            row + column ~/ 2,
          ),
    ];
  }

  void _popAt(Offset at) {
    for (final bubble in _bubbles) {
      if (bubble.popped || (bubble.at - at).distance > _radius * 1.12) continue;
      bubble.popped = true;
      // Higher up the sheet sounds higher, so swipes play little melodies.
      final height = 1 - bubble.at.dy / size.height;
      feel.play(
        Sfx.pop,
        buzz: Buzz.medium,
        pitch: .8 + height * .6 + random.nextDouble() * .08,
      );
      if (_bubbles.every((b) => b.popped)) _refill();
      wake();
      return;
    }
  }

  void _refill() {
    feel.play(Sfx.fanfare, buzz: Buzz.heavy);
    final center = size.center(Offset.zero);
    for (final bubble in _bubbles) {
      bubble.refill = .5 + (bubble.at - center).distance / 900;
    }
  }

  @override
  void down(int pointer, Offset at) => _popAt(at);

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) => _popAt(at);

  @override
  bool step(double dt) {
    var busy = false;
    for (final bubble in _bubbles) {
      if (bubble.refill > 0) {
        busy = true;
        bubble.refill -= dt;
        if (bubble.refill <= 0) bubble.popped = false;
      }
      final target = bubble.popped ? 1.0 : 0.0;
      if (bubble.flat != target) {
        busy = true;
        final rate = dt * (bubble.popped ? 11 : 5);
        bubble.flat = bubble.flat < target
            ? min(target, bubble.flat + rate)
            : max(target, bubble.flat - rate);
      }
    }
    return busy;
  }

  @override
  void draw(Canvas canvas) {
    for (final bubble in _bubbles) {
      look.recess(canvas, disc(bubble.at, _radius));
      final scale = 1 - bubble.flat;
      if (scale > .02) {
        look.circle(
          canvas,
          bubble.at,
          _radius * (.35 + .65 * Curves.easeOutBack.transform(scale)),
          look.color(bubble.color),
          lift: 5 * scale,
          light: true,
        );
      } else {
        canvas.drawCircle(
          bubble.at,
          _radius * .55,
          Paint()..color = look.color(bubble.color).withValues(alpha: .3),
        );
      }
    }
  }
}
