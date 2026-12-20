import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import '../core/motion.dart';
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

  /// The furrow this stone is plowing, while it is being moved.
  _Mark? furrow;
}

/// A line in the sand: raked by a finger, or plowed by a stone.
class _Mark {
  _Mark(this.points, {this.plow = 0});

  final List<Offset> points;

  /// Half the width of the furrow, or 0 for rake lines.
  final double plow;
}

class _SandState extends ToyState<Sand> {
  static const _tines = 5;
  static const _maxPoints = 1500;

  final _marks = <_Mark>[];
  final _raking = <int, _Mark>{};
  final _dragging = <int, _Stone>{};
  var _stones = <_Stone>[];
  Rect _button = Rect.zero;
  double _travel = 0;
  Vec3? _smooth;

  /// How far the smoothing board has swept, or null when it is put away.
  double? _board;

  @override
  String get semanticLabel =>
      'Drag to rake, tap for ripples, push the stones. Shake to smooth it out.';

  @override
  Motion createMotion() => Motion(
    onGravity: (g) {
      final old = _smooth ?? g;
      _smooth = (
        x: old.x + (g.x - old.x) * .12,
        y: old.y + (g.y - old.y) * .12,
        z: old.z + (g.z - old.z) * .12,
      );
      final jolt = sqrt(
        pow(g.x - old.x, 2) + pow(g.y - old.y, 2) + pow(g.z - old.z, 2),
      );
      if (jolt > 13 && _marks.isNotEmpty) _sweep();
    },
  );

  @override
  void layout() {
    final unit = size.shortestSide;
    _marks.clear();
    _raking.clear();
    _dragging.clear();
    _board = null;
    _stones = [
      _Stone(Offset(size.width * .28, size.height * .25), unit * .11, 5),
      _Stone(Offset(size.width * .7, size.height * .42), unit * .15, 3),
      _Stone(Offset(size.width * .36, size.height * .68), unit * .08, 0),
    ];
    _button = Rect.fromCenter(
      center: Offset(size.width / 2, size.height - 40),
      width: 130,
      height: 46,
    );
  }

  void _sweep() {
    if (_board != null) return;
    _board = 0;
    _raking.clear();
    feel.play(Sfx.thud, buzz: Buzz.heavy, volume: .5);
    wake();
  }

  void _ripple(Offset center, double radius) => _marks.add(
    _Mark([
      for (var i = 0; i <= 40; i++)
        center + Offset.fromDirection(i / 40 * 2 * pi, radius + 20),
    ]),
  );

  @override
  void down(int pointer, Offset at) {
    if (_board != null) return;
    if (_marks.isNotEmpty && _button.inflate(6).contains(at)) return _sweep();
    for (final stone in _stones) {
      if ((stone.at - at).distance > stone.radius * 1.15) continue;
      _dragging[pointer] = stone;
      feel.play(Sfx.clack, buzz: Buzz.medium, pitch: .6, volume: .5);
      return;
    }
    final mark = _Mark([at]);
    _raking[pointer] = mark;
    _marks.add(mark);
    feel.play(Sfx.grain, buzz: Buzz.light, pitch: .7, volume: .8);
    wake();
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    if (_board != null) return;
    final stone = _dragging[pointer];
    if (stone != null) {
      _push(stone, at);
      _grind(delta.distance, 14, .6, Buzz.medium);
    } else {
      final mark = _raking[pointer];
      if (mark == null || (mark.points.last - at).distance < 5) return;
      mark.points.add(at);
      _grind(delta.distance, 10, .9, Buzz.light);
    }
    _forget();
    wake();
  }

  /// Moves a stone, plowing a furrow and shoving other stones out of the way.
  void _push(_Stone stone, Offset to) {
    final r = stone.radius;
    final target = Offset(
      to.dx.clamp(r, max(r, size.width - r)),
      to.dy.clamp(r, max(r, size.height - r)),
    );
    var furrow = stone.furrow;
    if (furrow == null) {
      furrow = _Mark([stone.at], plow: r * .85);
      stone.furrow = furrow;
      _marks.add(furrow);
    }
    stone.at = target;
    if ((furrow.points.last - target).distance > 5) furrow.points.add(target);
    for (final other in _stones) {
      final gap = other.at - stone.at;
      final reach = r + other.radius;
      if (other == stone || gap.distance >= reach) continue;
      final held = _dragging.containsValue(other);
      if (held) continue;
      final way = gap.distance < 1 ? const Offset(0, 1) : gap / gap.distance;
      if (other.furrow == null) {
        feel.play(Sfx.clack, buzz: Buzz.heavy, pitch: .8);
      }
      _push(other, stone.at + way * (reach + .5));
    }
  }

  /// The oldest marks get smoothed over as new ones are made.
  void _forget() {
    var total = _marks.fold(0, (sum, mark) => sum + mark.points.length);
    while (total > _maxPoints && _marks.length > 1) {
      final oldest = _marks.first;
      oldest.points.removeAt(0);
      total--;
      if (oldest.points.length < 2) _marks.removeAt(0);
    }
  }

  void _grind(double distance, double every, double pitch, Buzz buzz) {
    _travel += distance;
    if (_travel < every) return;
    _travel = 0;
    feel.play(
      Sfx.grain,
      buzz: buzz,
      pitch: pitch + random.nextDouble() * .15,
      volume: .8,
    );
  }

  @override
  void up(int pointer) {
    if (_dragging.remove(pointer) != null && _dragging.isEmpty) {
      // Stones settle into place with rings around them.
      for (final stone in _stones) {
        if (stone.furrow == null) continue;
        stone.furrow = null;
        _ripple(stone.at, stone.radius);
      }
      feel.play(Sfx.thud, buzz: Buzz.medium, pitch: 1.1, volume: .5);
    }
    final mark = _raking.remove(pointer);
    if (mark != null && mark.points.length <= 2) {
      _marks.remove(mark);
      _ripple(mark.points.first, 8);
      feel.play(Sfx.thud, buzz: Buzz.medium, pitch: 1.2, volume: .4);
    }
    wake();
  }

  @override
  bool step(double dt) {
    final board = _board;
    if (board == null) return false;
    _board = board + size.width * 1.5 * dt;
    _grind(size.width * 1.5 * dt, 22, .4, Buzz.light);
    if (_board! < size.width + 40) return true;
    _board = null;
    _marks.clear();
    for (final stone in _stones) {
      stone.furrow = null;
    }
    feel.play(Sfx.clack, buzz: Buzz.heavy, pitch: .8);
    return false;
  }

  @override
  void draw(Canvas canvas) {
    final glow = look.dark;
    final sand = glow
        ? Color.lerp(look.background[1], look.color(2), .14)!
        : look.finish == Finish.plain
        ? const Color(0xFFE4E4E4)
        : Color.lerp(look.color(2), const Color(0xFFFFF3DC), .68)!;
    canvas.drawRect(Offset.zero & size, Paint()..color = sand);
    canvas.save();
    if (_board case final board?) {
      canvas.clipRect(Rect.fromLTRB(board, 0, size.width + 1, size.height));
    }
    Paint line(double width, Color color) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = color;
    final groove = line(
      3,
      glow ? look.color(2).withValues(alpha: .7) : shade(sand, -.2),
    );
    final ridge = line(2, Colors.white.withValues(alpha: glow ? .12 : .6));
    for (final _Mark(:points, :plow) in _marks) {
      if (points.length < 2) continue;
      final bed = Path()..addPolygon(points, false);
      if (plow > 0) {
        // Sand piles up along both sides of a furrow.
        canvas.drawPath(bed, line(plow * 2 + 9, groove.color));
        canvas.drawPath(bed, line(plow * 2 + 4, shade(sand, glow ? .1 : .5)));
        canvas.drawPath(bed, line(plow * 2 - 4, shade(sand, -.09)));
        continue;
      }
      // Rub out whatever was there before drawing fresh lines.
      canvas.drawPath(bed, line(_tines * 8 + 4, sand));
      for (var tine = 0; tine < _tines; tine++) {
        final offset = (tine - (_tines - 1) / 2) * 8;
        final path = Path();
        for (var i = 0; i < points.length; i++) {
          final along =
              points[min(i + 1, points.length - 1)] - points[max(i - 1, 0)];
          final point =
              points[i] +
              Offset.fromDirection(along.direction + pi / 2, offset);
          i == 0
              ? path.moveTo(point.dx, point.dy)
              : path.lineTo(point.dx, point.dy);
        }
        canvas.drawPath(path.shift(const Offset(0, 2)), ridge);
        canvas.drawPath(path, groove);
      }
    }
    canvas.restore();
    for (final stone in _stones) {
      look.circle(canvas, stone.at, stone.radius, look.color(stone.color));
    }
    if (_board case final board?) {
      look.solid(
        canvas,
        pill(Rect.fromLTWH(board - 14, 12, 28, size.height - 24)),
        look.color(1),
      );
    } else if (_marks.isNotEmpty) {
      look.solid(canvas, pill(_button), look.color(1), lift: 4);
      look.label(
        canvas,
        'Smooth',
        _button.center,
        19,
        color: look.on(look.color(1)),
      );
    }
  }
}
