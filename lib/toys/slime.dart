import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import 'toy_state.dart';

class Slime extends StatefulWidget {
  const Slime({super.key});

  @override
  State<Slime> createState() => _SlimeState();
}

/// A sheet of slime: a grid of points that follow fingers and ooze back.
class _SlimeState extends ToyState<Slime> {
  static const _columns = 9;
  static const _rows = 12;

  var _home = <Offset>[];
  var _at = <Offset>[];
  final _fingers = <int, Offset>{};
  final _bubbles = <(double, double, double)>[];
  double _unit = 40;
  double _travel = 0;
  double _untilBubble = 0;

  @override
  String get semanticLabel => 'Stretch it, squish it, pop the air bubbles.';

  @override
  void layout() {
    final box = Rect.fromLTRB(
      size.width * .12,
      size.height * .12,
      size.width * .88,
      size.height * .86,
    );
    _unit = size.shortestSide * .24;
    _home = [
      for (var y = 0; y < _rows; y++)
        for (var x = 0; x < _columns; x++)
          () {
            final across = x / (_columns - 1) * 2 - 1;
            final along = y / (_rows - 1) * 2 - 1;
            // Rounds the square grid off into a blobby shape.
            final wobble = 1 + .05 * sin(along * 5 + across * 3);
            return box.center +
                Offset(
                  across *
                      sqrt(1 - along * along * .42) *
                      wobble *
                      box.width /
                      2,
                  along *
                      sqrt(1 - across * across * .32) *
                      wobble *
                      box.height /
                      2,
                );
          }(),
    ];
    _at = [..._home];
    _bubbles.clear();
    while (_bubbles.length < 9) {
      _addBubble();
    }
  }

  void _addBubble() {
    // Try a few places and keep the one with the most room.
    var best = (0.0, 0.0);
    var room = -1.0;
    for (var i = 0; i < 12; i++) {
      final x = 1.2 + random.nextDouble() * (_columns - 3.4);
      final y = 1.2 + random.nextDouble() * (_rows - 3.4);
      final gap = _bubbles.fold(
        99.0,
        (gap, b) => min(gap, (_spot(x, y) - _spot(b.$1, b.$2)).distance),
      );
      if (gap > room) {
        room = gap;
        best = (x, y);
      }
    }
    _bubbles.add((best.$1, best.$2, .05 + random.nextDouble() * .05));
  }

  /// Where a spot on the grid has been stretched to.
  Offset _spot(double x, double y) {
    final i = x.floor().clamp(0, _columns - 2);
    final j = y.floor().clamp(0, _rows - 2);
    final row = j * _columns + i;
    final top = Offset.lerp(_at[row], _at[row + 1], x - i)!;
    final bottom = Offset.lerp(
      _at[row + _columns],
      _at[row + _columns + 1],
      x - i,
    )!;
    return Offset.lerp(top, bottom, y - j)!;
  }

  @override
  void down(int pointer, Offset at) {
    _fingers[pointer] = at;
    for (var i = 0; i < _bubbles.length; i++) {
      final (x, y, radius) = _bubbles[i];
      if ((_spot(x, y) - at).distance > radius * size.shortestSide + 12) {
        continue;
      }
      _bubbles.removeAt(i);
      _untilBubble = 2.5;
      feel.play(
        Sfx.pop,
        buzz: Buzz.heavy,
        pitch: (1.6 - radius * 9).clamp(.6, 1.2),
      );
      return wake();
    }
    feel.play(Sfx.splash, buzz: Buzz.medium, pitch: .6, volume: .4);
    wake();
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    final from = _fingers[pointer];
    if (from == null) return;
    _fingers[pointer] = at;
    var stretch = 0.0;
    for (var i = 0; i < _at.length; i++) {
      final near = exp(-pow((_at[i] - from).distance / _unit, 2) * 1.4);
      _at[i] += delta * near;
      stretch = max(stretch, (_at[i] - _home[i]).distance);
    }
    _travel += delta.distance;
    if (_travel > 30) {
      _travel = 0;
      // Tighter and higher the further it is pulled.
      final pull = (stretch / size.shortestSide).clamp(0.0, 1.0);
      feel.play(
        Sfx.splash,
        buzz: pull > .35 ? Buzz.medium : Buzz.light,
        pitch: .45 + pull * .6 + random.nextDouble() * .1,
        volume: .22,
      );
    }
    wake();
  }

  @override
  void up(int pointer) {
    _fingers.remove(pointer);
    wake();
  }

  @override
  bool step(double dt) {
    final old = [..._at];
    var furthest = 0.0;
    for (var y = 0; y < _rows; y++) {
      for (var x = 0; x < _columns; x++) {
        final i = y * _columns + x;
        var strain = Offset.zero;
        var count = 0;
        void pull(int j) {
          strain += (old[j] - _home[j]) - (old[i] - _home[i]);
          count++;
        }

        if (x > 0) pull(i - 1);
        if (x < _columns - 1) pull(i + 1);
        if (y > 0) pull(i - _columns);
        if (y < _rows - 1) pull(i + _columns);
        final ooze = _fingers.isEmpty ? 1.5 : .25;
        _at[i] += (strain / count.toDouble()) * (1 - exp(-7 * dt));
        _at[i] += (_home[i] - _at[i]) * (1 - exp(-ooze * dt));
        furthest = max(furthest, (_at[i] - _home[i]).distance);
      }
    }
    if (_bubbles.length < 9) {
      _untilBubble -= dt;
      if (_untilBubble <= 0) {
        _addBubble();
        _untilBubble = .6;
      }
    }
    return furthest > .6 || _bubbles.length < 9;
  }

  @override
  void draw(Canvas canvas) {
    final edge = [
      for (var x = 0; x < _columns; x++) _at[x],
      for (var y = 1; y < _rows; y++) _at[y * _columns + _columns - 1],
      for (var x = _columns - 2; x >= 0; x--) _at[(_rows - 1) * _columns + x],
      for (var y = _rows - 2; y > 0; y--) _at[y * _columns],
    ];
    final outline = Path();
    for (var i = 0; i < edge.length; i++) {
      final here = edge[i];
      final next = edge[(i + 1) % edge.length];
      final middle = (here + next) / 2;
      if (i == 0) {
        final start = (edge.last + here) / 2;
        outline.moveTo(start.dx, start.dy);
      }
      outline.quadraticBezierTo(here.dx, here.dy, middle.dx, middle.dy);
    }
    outline.close();
    look.solid(canvas, outline, look.color(3), lift: 10);
    canvas.save();
    canvas.clipPath(outline);
    // Swirls show which way it has been stretched.
    for (var x = 1; x < _columns - 1; x += 2) {
      final swirl = Path();
      for (var y = 0.0; y <= _rows - 1; y += .25) {
        final at = _spot(x + .45 * sin(y * 1.3 + x), y);
        y == 0 ? swirl.moveTo(at.dx, at.dy) : swirl.lineTo(at.dx, at.dy);
      }
      canvas.drawPath(
        swirl,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = _unit * .13
          ..strokeCap = StrokeCap.round
          ..color = look.color(x ~/ 2 + 4).withValues(alpha: .3),
      );
    }
    canvas.restore();
    for (final (x, y, radius) in _bubbles) {
      final at = _spot(x, y);
      final r = radius * size.shortestSide;
      canvas.drawCircle(at, r, Paint()..color = const Color(0x59FFFFFF));
      canvas.drawCircle(
        at,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..color = const Color(0xA6FFFFFF),
      );
      canvas.drawCircle(
        at.translate(-r * .35, -r * .38),
        r * .2,
        Paint()..color = const Color(0xE6FFFFFF),
      );
    }
  }
}
