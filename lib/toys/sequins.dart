import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import 'toy_state.dart';

class Sequins extends StatefulWidget {
  const Sequins({super.key});

  @override
  State<Sequins> createState() => _SequinsState();
}

class _Sequin {
  _Sequin(this.at, this.band);

  final Offset at;
  final int band;
  bool flipped = false;

  /// 0 showing its first side, 1 showing its second.
  double turn = 0;
}

class _SequinsState extends ToyState<Sequins> {
  var _sequins = <_Sequin>[];
  double _cell = 34;

  @override
  String get semanticLabel =>
      'Flip sequins. Stroke down for one color and up for the other.';

  @override
  void layout() {
    _cell = (size.shortestSide / 12).clamp(30.0, 52.0);
    final rowHeight = _cell * .74;
    _sequins = [
      for (var row = 0; row * rowHeight < size.height + _cell; row++)
        for (var column = 0; column * _cell < size.width + _cell; column++)
          _Sequin(
            Offset((column + (row.isOdd ? .5 : 0)) * _cell, row * rowHeight),
            row ~/ 4,
          ),
    ];
  }

  void _stroke(Offset at, bool flipped) {
    var changed = false;
    for (final sequin in _sequins) {
      if (sequin.flipped == flipped) continue;
      if ((sequin.at - at).distance > _cell * 1.5) continue;
      sequin.flipped = flipped;
      changed = true;
    }
    if (!changed) return;
    feel.play(
      Sfx.zip,
      buzz: Buzz.medium,
      pitch: (flipped ? 1.2 : .9) + random.nextDouble() * .2,
      volume: .5,
    );
    wake();
  }

  @override
  void down(int pointer, Offset at) =>
      feel.play(Sfx.tick, buzz: Buzz.light, volume: .3);

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    final direction = delta.dy.abs() > delta.dx.abs() ? delta.dy : delta.dx;
    if (direction == 0) return;
    // Fill in between readings, so quick strokes leave no gaps.
    final steps = max(1, (delta.distance / _cell).ceil());
    for (var i = 1; i <= steps; i++) {
      _stroke(at - delta * (1 - i / steps), direction > 0);
    }
  }

  @override
  bool step(double dt) {
    var busy = false;
    for (final sequin in _sequins) {
      final target = sequin.flipped ? 1.0 : 0.0;
      if (sequin.turn == target) continue;
      busy = true;
      sequin.turn = sequin.flipped
          ? min(1, sequin.turn + dt * 6)
          : max(0, sequin.turn - dt * 6);
    }
    return busy;
  }

  @override
  void draw(Canvas canvas) {
    final radius = _cell * .54;
    final fill = Paint();
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    for (final sequin in _sequins) {
      final second = sequin.turn > .5;
      final base = look.color(sequin.band + (second ? 3 : 0));
      final color = look.finish == Finish.glow
          ? Color.lerp(look.background[1], base, second ? .75 : .32)!
          : second
          ? shade(base, .12)
          : base;
      // Squash it as it turns over, like a coin seen from the side.
      final squash = max(.08, cos(sequin.turn * pi).abs());
      final box = Rect.fromCenter(
        center: sequin.at,
        width: radius * 2,
        height: radius * 2 * squash,
      );
      canvas.drawOval(box, fill..color = color);
      canvas.drawOval(
        box,
        edge
          ..color = look.finish == Finish.chunky
              ? look.ink
              : look.finish == Finish.glow
              ? base
              : shade(color, -.16),
      );
      canvas.drawOval(
        Rect.fromCenter(
          center: box.center.translate(-radius * .25, -radius * .35 * squash),
          width: radius * .6,
          height: radius * .32 * squash,
        ),
        fill..color = Colors.white.withValues(alpha: .5),
      );
    }
  }
}
