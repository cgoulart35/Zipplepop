import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import 'toy_state.dart';

class Mirrors extends StatefulWidget {
  const Mirrors({super.key});

  @override
  State<Mirrors> createState() => _MirrorsState();
}

/// A kaleidoscope: everything drawn is repeated around the middle.
class _MirrorsState extends ToyState<Mirrors> {
  static const _slices = 8;
  static const _maxPoints = 420;

  final _strokes = <(int, List<Offset>)>[];
  final _active = <int, List<Offset>>{};
  int _color = 0;
  double _travel = 0;

  @override
  String get semanticLabel => 'Draw anything. The mirrors do the rest.';

  // Points are stored from the middle, so they survive a screen rotation.
  Offset _local(Offset at) => at - size.center(Offset.zero);

  void _begin(int pointer, Offset at) {
    final points = [at];
    _active[pointer] = points;
    _strokes.add((_color++, points));
  }

  @override
  void down(int pointer, Offset at) {
    _begin(pointer, _local(at));
    feel.play(Sfx.pluck, buzz: Buzz.medium, pitch: 1, volume: .4);
    wake();
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    final points = _active[pointer];
    if (points == null) return;
    final local = _local(at);
    if ((points.last - local).distance < 4) return;
    points.add(local);
    // Change color every so often within one long stroke.
    if (points.length > 26) _begin(pointer, local);
    _travel += delta.distance;
    if (_travel > 22) {
      _travel = 0;
      feel.play(
        Sfx.tick,
        buzz: Buzz.light,
        pitch: 1.5 - (local.distance / size.longestSide).clamp(0, .9),
        volume: .5,
      );
    }
    var total = _strokes.fold(0, (sum, stroke) => sum + stroke.$2.length);
    while (total > _maxPoints && _strokes.length > 1) {
      total--;
      _strokes.first.$2.removeAt(0);
      if (_strokes.first.$2.isEmpty) _strokes.removeAt(0);
    }
    wake();
  }

  @override
  void up(int pointer) => _active.remove(pointer);

  @override
  void draw(Canvas canvas) {
    final center = size.center(Offset.zero);
    canvas.translate(center.dx, center.dy);
    if (_strokes.isEmpty) {
      for (var i = 0; i < _slices; i++) {
        look.circle(
          canvas,
          Offset.fromDirection(i * 2 * pi / _slices, size.shortestSide * .2),
          size.shortestSide * .045,
          look.color(i),
          light: true,
        );
      }
      return;
    }
    final width = (size.shortestSide * .032).clamp(9.0, 22.0);
    final lines = [
      for (final (color, points) in _strokes)
        (
          look.color(color),
          Path()
            ..moveTo(points.first.dx, points.first.dy)
            // A dot still needs some length for its round ends to be drawn.
            ..lineTo(points.first.dx + .01, points.first.dy)
            ..addPolygon(points, false),
        ),
    ];
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    void pass(double width, Color Function(Color) tint) {
      paint.strokeWidth = width;
      for (final (color, path) in lines) {
        paint.color = tint(color);
        for (var i = 0; i < _slices; i++) {
          canvas.save();
          canvas.rotate(i * 2 * pi / _slices);
          canvas.drawPath(path, paint);
          canvas.scale(1, -1);
          canvas.drawPath(path, paint);
          canvas.restore();
        }
      }
    }

    if (look.finish == Finish.chunky) pass(width + 5, (_) => look.ink);
    if (look.finish == Finish.glow) {
      pass(width * 2, (color) => color.withValues(alpha: .18));
    }
    pass(width, (color) => color);
    pass(width * .25, (_) => Colors.white.withValues(alpha: .5));
  }
}
