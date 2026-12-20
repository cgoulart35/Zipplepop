import 'dart:collection';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import '../core/shapes.dart';
import 'toy_state.dart';

class Pipes extends StatefulWidget {
  const Pipes({super.key});

  @override
  State<Pipes> createState() => _PipesState();
}

/// Turn the pipes until the water runs from the tap to the flower.
class _PipesState extends ToyState<Pipes> {
  static const _up = 1, _right = 2, _down = 4, _left = 8;
  static const _ways = [_up, _right, _down, _left];

  int _cols = 5, _rows = 7;

  /// Each tile's openings, as the bits above.
  List<int> _tiles = [];

  /// How far each tile is still turning, in quarter turns, for the animation.
  List<double> _turning = [];

  /// Water in each tile, from 0 to 1, and how many tiles from the tap it is.
  List<double> _water = [];
  List<int> _reach = [];
  double _front = 0;
  bool _done = false;
  double _bloom = 0;
  double _wait = 0;
  int _filled = 0;

  Rect _grid = Rect.zero;
  double _cell = 50;

  @override
  String get semanticLabel =>
      'Tap pipes to turn them until the water reaches the flower.';

  @override
  void layout() {
    final tall = size.height >= size.width;
    final cols = tall ? 5 : 8, rows = tall ? 7 : 4;
    _cell = min((size.width - 90) / cols, (size.height - 40) / rows);
    _grid = Rect.fromCenter(
      center: size.center(Offset.zero),
      width: _cell * cols,
      height: _cell * rows,
    );
    if (cols != _cols || rows != _rows || _tiles.isEmpty) {
      _cols = cols;
      _rows = rows;
      _newPuzzle();
    }
  }

  int _spin(int tile) => ((tile << 1) | (tile >> 3)) & 15;

  /// A winding path from the tap to the flower, with other pipes around it.
  void _newPuzzle() {
    final count = _cols * _rows;
    final path = <int>[0];
    final seen = {0};
    var tries = 0;
    bool walk() {
      if (++tries > 4000) return false;
      final at = path.last;
      if (at == count - 1) return true;
      final options = [
        for (final way in _ways)
          if (_next(at, way) case final next? when !seen.contains(next)) next,
      ]..shuffle(random);
      for (final next in options) {
        path.add(next);
        seen.add(next);
        if (walk()) return true;
        path.removeLast();
      }
      return false;
    }

    if (!walk()) {
      // Rarely the search wanders too long: along the top and down will do.
      path
        ..clear()
        ..addAll([for (var x = 0; x < _cols; x++) x])
        ..addAll([for (var y = 1; y < _rows; y++) y * _cols + _cols - 1]);
    }
    _tiles = List.filled(count, 0);
    for (var i = 0; i < path.length; i++) {
      final from = i == 0 ? _left : _wayTo(path[i], path[i - 1]);
      final to = i == path.length - 1 ? _right : _wayTo(path[i], path[i + 1]);
      _tiles[path[i]] = from | to;
    }
    const spares = [
      _up | _down,
      _up | _right,
      _up | _right | _down,
      _up | _right | _down | _left,
    ];
    for (var i = 0; i < count; i++) {
      if (_tiles[i] != 0) continue;
      final kinds = random.nextInt(4) == 0 ? spares.length : spares.length - 1;
      _tiles[i] = spares[random.nextInt(kinds)];
    }
    for (var i = 0; i < count; i++) {
      for (var k = random.nextInt(4); k > 0; k--) {
        _tiles[i] = _spin(_tiles[i]);
      }
    }
    _turning = List.filled(count, 0);
    _water = List.filled(count, 0);
    _done = false;
    _bloom = 0;
    _front = 0;
    _flow();
    if (_reach[count - 1] >= 0 && _tiles[count - 1] & _right != 0) {
      _tiles[0] = _spin(_tiles[0]);
      _flow();
    }
  }

  int? _next(int at, int way) {
    final x = at % _cols, y = at ~/ _cols;
    return switch (way) {
      _up when y > 0 => at - _cols,
      _down when y < _rows - 1 => at + _cols,
      _left when x > 0 => at - 1,
      _right when x < _cols - 1 => at + 1,
      _ => null,
    };
  }

  int _wayTo(int from, int to) => switch (to - from) {
    1 => _right,
    -1 => _left,
    final d when d < 0 => _up,
    _ => _down,
  };

  int _back(int way) => ((way << 2) | (way >> 2)) & 15;

  /// Finds every tile the water can reach from the tap.
  void _flow() {
    _reach = List.filled(_tiles.length, -1);
    if (_tiles[0] & _left == 0) return;
    final queue = Queue<int>()..add(0);
    _reach[0] = 0;
    while (queue.isNotEmpty) {
      final at = queue.removeFirst();
      for (final way in _ways) {
        if (_tiles[at] & way == 0) continue;
        final next = _next(at, way);
        if (next == null || _reach[next] >= 0) continue;
        if (_tiles[next] & _back(way) == 0) continue;
        _reach[next] = _reach[at] + 1;
        queue.add(next);
      }
    }
  }

  @override
  void down(int pointer, Offset at) {
    if (!_grid.contains(at) || _done) {
      feel.play(Sfx.tick, buzz: Buzz.light);
      return;
    }
    final i =
        ((at.dy - _grid.top) / _cell).floor() * _cols +
        ((at.dx - _grid.left) / _cell).floor();
    _tiles[i] = _spin(_tiles[i]);
    _turning[i] += 1;
    final before = _reach;
    _flow();
    // Water drains out of tiles that are cut off, and starts again from there.
    var cut = 1 << 30;
    for (var k = 0; k < _tiles.length; k++) {
      if (before[k] >= 0 && _reach[k] != before[k]) cut = min(cut, before[k]);
    }
    if (cut < _front) _front = cut.toDouble();
    feel.play(
      Sfx.click,
      buzz: Buzz.light,
      pitch: .9 + random.nextDouble() * .2,
    );
    wake();
  }

  @override
  bool step(double dt) {
    var moving = false;
    for (var i = 0; i < _turning.length; i++) {
      if (_turning[i] > 0) {
        _turning[i] = max(0, _turning[i] - dt * 7);
        moving = true;
      }
    }
    final most = _reach.reduce(max);
    if (_front < most + 1) {
      _front = min(most + 1.0, _front + dt * 5);
      moving = true;
    }
    var filled = 0;
    for (var i = 0; i < _water.length; i++) {
      final want = _reach[i] >= 0 ? (_front - _reach[i]).clamp(0.0, 1.0) : 0.0;
      if (want == 1) filled++;
      if (_water[i] != want) {
        _water[i] = want < _water[i] ? max(want, _water[i] - dt * 4) : want;
        moving = true;
      }
    }
    if (filled > _filled) {
      feel.play(
        Sfx.splash,
        buzz: Buzz.tick,
        volume: .22,
        pitch: 1.3 + random.nextDouble() * .4,
      );
    }
    _filled = filled;
    final last = _tiles.length - 1;
    if (!_done && _water[last] >= 1 && _tiles[last] & _right != 0) {
      _done = true;
      _wait = 2.4;
      feel.play(Sfx.chime, buzz: Buzz.heavy);
      feel.play(Sfx.bowl, buzz: Buzz.none, volume: .5);
    }
    if (_done) {
      _bloom = min(1, _bloom + dt * 1.5);
      _wait -= dt;
      if (_wait <= 0) {
        _newPuzzle();
        feel.play(Sfx.pop, buzz: Buzz.light);
      }
      moving = true;
    }
    return moving;
  }

  @override
  void draw(Canvas canvas) {
    look.solid(
      canvas,
      pill(_grid.inflate(10), 16),
      shade(look.well, -.05),
      lift: 6,
      light: true,
    );
    final pipe = look.dark ? const Color(0xFF9AA6B8) : const Color(0xFFB7C0CC);
    final water = look.dark ? const Color(0xFF6FB6FF) : const Color(0xFF3D8FE0);
    for (var i = 0; i < _tiles.length; i++) {
      final center = Offset(
        _grid.left + (i % _cols + .5) * _cell,
        _grid.top + (i ~/ _cols + .5) * _cell,
      );
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(-_turning[i] * pi / 2);
      final arms = Path();
      for (var k = 0; k < 4; k++) {
        if (_tiles[i] & _ways[k] == 0) continue;
        final end = Offset.fromDirection(-pi / 2 + k * pi / 2, _cell / 2);
        arms.addPath(
          pill(
            Rect.fromPoints(Offset.zero, end).inflate(_cell * .14),
            _cell * .06,
          ),
          Offset.zero,
        );
      }
      arms.addOval(Rect.fromCircle(center: Offset.zero, radius: _cell * .17));
      look.solid(canvas, arms, pipe, lift: 3);
      if (_water[i] > 0) {
        final flow = stroke(_cell * .13, water);
        for (var k = 0; k < 4; k++) {
          if (_tiles[i] & _ways[k] == 0) continue;
          canvas.drawLine(
            Offset.zero,
            Offset.fromDirection(-pi / 2 + k * pi / 2, _cell / 2 * _water[i]),
            flow,
          );
        }
      }
      canvas.restore();
    }
    // The tap on the left, and the flower pot on the right.
    final tap = Offset(_grid.left - 10, _grid.top + _cell / 2);
    look.solid(
      canvas,
      pill(
        Rect.fromCenter(
          center: tap.translate(-14, 0),
          width: 44,
          height: _cell * .5,
        ),
        8,
      ),
      look.color(4),
      lift: 4,
    );
    look.circle(
      canvas,
      tap.translate(-14, -_cell * .36),
      _cell * .18,
      look.color(0),
      lift: 3,
    );
    final pot = Offset(_grid.right + 22, _grid.bottom - _cell / 2);
    final stem = _cell * (.35 + .45 * _bloom);
    canvas.drawLine(
      pot,
      pot.translate(0, -stem),
      stroke(4, const Color(0xFF4CAF50)),
    );
    final petals = Emblem.flower.at(
      pot.translate(0, -stem),
      _cell * (.2 + .22 * _bloom),
      _bloom * 2,
    );
    look.solid(
      canvas,
      petals,
      Color.lerp(shade(look.color(5), -.3), look.color(5), _bloom)!,
      lift: 3,
    );
    look.solid(
      canvas,
      pill(
        Rect.fromCenter(
          center: pot.translate(0, _cell * .12),
          width: _cell * .62,
          height: _cell * .42,
        ),
        6,
      ),
      look.color(1),
      lift: 4,
    );
  }
}
