import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import 'toy_state.dart';

class Magnet extends StatefulWidget {
  const Magnet({super.key});

  @override
  State<Magnet> createState() => _MagnetState();
}

class _Needle {
  _Needle(this.at, this.angle);

  final Offset at;
  double angle;
  double speed = 0;
}

/// Compass needles that swing towards a finger. A second finger is the
/// opposite pole, which bends the field between them.
class _MagnetState extends ToyState<Magnet> {
  var _needles = <_Needle>[];
  final _poles = <int, Offset>{};
  double _cell = 34;
  double _travel = 0;

  @override
  String get semanticLabel => 'Drag a finger around. Then try two fingers.';

  @override
  void layout() {
    _cell = (size.shortestSide / 11).clamp(30.0, 56.0);
    final columns = (size.width / _cell).floor();
    final rows = (size.height / _cell).floor();
    final left = (size.width - (columns - 1) * _cell) / 2;
    final top = (size.height - (rows - 1) * _cell) / 2;
    _needles = [
      for (var row = 0; row < rows; row++)
        for (var column = 0; column < columns; column++)
          _Needle(
            Offset(left + column * _cell, top + row * _cell),
            -pi / 2 + sin(column * .7 + row * .4) * .6,
          ),
    ];
  }

  @override
  void down(int pointer, Offset at) {
    _poles[pointer] = at;
    feel.play(Sfx.clack, buzz: Buzz.heavy, pitch: .9);
    wake();
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    _poles[pointer] = at;
    _travel += delta.distance;
    if (_travel > _cell * .6) {
      _travel = 0;
      feel.play(
        Sfx.tick,
        buzz: Buzz.light,
        pitch: .7 + random.nextDouble() * .5,
        volume: .5,
      );
    }
    wake();
  }

  @override
  void up(int pointer) {
    _poles.remove(pointer);
    feel.play(Sfx.click, buzz: Buzz.light, volume: .4);
    wake();
  }

  @override
  bool step(double dt) {
    var busiest = 0.0;
    for (final needle in _needles) {
      var field = Offset.zero;
      var sign = 1.0;
      for (final pole in _poles.values) {
        final gap = pole - needle.at;
        final distance = max(gap.distance, _cell * .5);
        field += gap / distance * (sign / pow(distance / 100, 2));
        sign = -sign;
      }
      if (field != Offset.zero) {
        // Near a pole the pull is strong, far away the needles turn lazily.
        final pull = (field.distance * 60).clamp(14.0, 220.0);
        needle.speed += wrapAngle(field.direction - needle.angle) * pull * dt;
      }
      needle.speed *= exp(-4.5 * dt);
      needle.angle += needle.speed * dt;
      busiest = max(busiest, needle.speed.abs());
    }
    return busiest > .02;
  }

  @override
  void draw(Canvas canvas) {
    var north = true;
    for (final pole in _poles.values) {
      for (var ring = 3; ring > 0; ring--) {
        canvas.drawCircle(
          pole,
          ring * 30,
          Paint()..color = look.color(north ? 0 : 4).withValues(alpha: .16),
        );
      }
      north = false;
    }
    final half = _cell * .4;
    for (final needle in _needles) {
      final tip = Offset.fromDirection(needle.angle, half);
      final side = Offset.fromDirection(needle.angle + pi / 2, _cell * .11);
      // Needles light up as they move.
      final heat = (needle.speed.abs() / 6).clamp(0.0, 1.0);
      for (final (end, color) in [(tip, 0), (-tip, 4)]) {
        canvas.drawPath(
          Path()..addPolygon([
            needle.at + end,
            needle.at + side,
            needle.at - side,
          ], true),
          Paint()
            ..color = Color.lerp(look.color(color), Colors.white, heat * .5)!,
        );
      }
      canvas.drawCircle(needle.at, _cell * .05, Paint()..color = look.color(2));
    }
  }
}
