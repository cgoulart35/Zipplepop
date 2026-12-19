import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import 'toy_state.dart';

class Sand extends StatefulWidget {
  const Sand({super.key});

  @override
  State<Sand> createState() => _SandState();
}

class _Stone {
  _Stone(this.at, this.radius, this.color);

  Offset at;
  final double radius;
  final int color;
}

class _SandState extends ToyState<Sand> {
  static const _tines = 5;
  static const _maxPoints = 1500;

  final _strokes = <List<Offset>>[];
  final _active = <int, List<Offset>>{};
  final _dragging = <int, _Stone>{};
  var _stones = <_Stone>[];
  double _travel = 0;

  @override
  String get semanticLabel =>
      'A little sand garden. Drag to rake it, tap for ripples, '
      'and move the stones.';

  @override
  void layout() {
    final unit = size.shortestSide;
    _strokes.clear();
    _active.clear();
    _dragging.clear();
    _stones = [
      _Stone(Offset(size.width * .28, size.height * .3), unit * .11, 5),
      _Stone(Offset(size.width * .7, size.height * .52), unit * .15, 3),
      _Stone(Offset(size.width * .36, size.height * .77), unit * .08, 0),
    ];
    for (final stone in _stones) {
      _ripple(stone.at, stone.radius + 14);
    }
  }

  void _ripple(Offset center, double radius) {
    _strokes.add([
      for (var i = 0; i <= 40; i++)
        center + Offset.fromDirection(i / 40 * 2 * pi, radius + 16),
    ]);
  }

  @override
  void down(int pointer, Offset at) {
    for (final stone in _stones) {
      if ((stone.at - at).distance > stone.radius * 1.1) continue;
      _dragging[pointer] = stone;
      feel.play(Sfx.clack, buzz: Buzz.medium, pitch: .6, volume: .5);
      return;
    }
    final stroke = [at];
    _active[pointer] = stroke;
    _strokes.add(stroke);
    feel.play(Sfx.zip, buzz: Buzz.light, pitch: .5, volume: .3);
    wake();
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    final stone = _dragging[pointer];
    if (stone != null) {
      stone.at = Offset(
        at.dx.clamp(0, size.width),
        at.dy.clamp(0, size.height),
      );
      _grind(delta.distance, 16, .45, Buzz.medium);
      return wake();
    }
    final stroke = _active[pointer];
    if (stroke == null || (stroke.last - at).distance < 5) return;
    stroke.add(at);
    _grind(delta.distance, 10, .6, Buzz.light);
    // The oldest lines get smoothed over as new ones are raked.
    var points = _strokes.fold(0, (sum, s) => sum + s.length);
    while (points > _maxPoints && _strokes.first != stroke) {
      final oldest = _strokes.first;
      oldest.removeAt(0);
      points--;
      if (oldest.length < 2) _strokes.removeAt(0);
    }
    wake();
  }

  void _grind(double distance, double every, double pitch, Buzz buzz) {
    _travel += distance;
    if (_travel < every) return;
    _travel = 0;
    feel.play(
      Sfx.zip,
      buzz: buzz,
      pitch: pitch + random.nextDouble() * .15,
      volume: .3,
    );
  }

  @override
  void up(int pointer) {
    _dragging.remove(pointer);
    final stroke = _active.remove(pointer);
    if (stroke == null || stroke.length > 2) return;
    _strokes.remove(stroke);
    _ripple(stroke.first, 8);
    feel.play(Sfx.thud, pitch: 1.2, volume: .4);
    wake();
  }

  @override
  void draw(Canvas canvas) {
    final glow = look.finish == Finish.glow;
    final sand = glow
        ? Color.lerp(look.background[1], look.color(2), .14)!
        : Color.lerp(look.color(2), const Color(0xFFFFF3DC), .68)!;
    canvas.drawRect(Offset.zero & size, Paint()..color = sand);
    final groove = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = glow ? look.color(2).withValues(alpha: .7) : shade(sand, -.2);
    final ridge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = Colors.white.withValues(alpha: glow ? .12 : .6);
    for (final stroke in _strokes) {
      if (stroke.length < 2) continue;
      // Rub out whatever was there before drawing fresh lines.
      final bed = Path()..addPolygon(stroke, false);
      canvas.drawPath(
        bed,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = _tines * 8 + 4
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = sand,
      );
      for (var tine = 0; tine < _tines; tine++) {
        final offset = (tine - (_tines - 1) / 2) * 8;
        final path = Path();
        for (var i = 0; i < stroke.length; i++) {
          final along =
              stroke[min(i + 1, stroke.length - 1)] - stroke[max(i - 1, 0)];
          final point =
              stroke[i] +
              Offset.fromDirection(along.direction + pi / 2, offset);
          i == 0
              ? path.moveTo(point.dx, point.dy)
              : path.lineTo(point.dx, point.dy);
        }
        canvas.drawPath(path.shift(const Offset(0, 2)), ridge);
        canvas.drawPath(path, groove);
      }
    }
    for (final stone in _stones) {
      look.circle(canvas, stone.at, stone.radius, look.color(stone.color));
    }
  }
}
