import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import '../core/motion.dart';
import 'toy_state.dart';

class Maze extends StatefulWidget {
  const Maze({super.key});

  @override
  State<Maze> createState() => _MazeState();
}

/// Round walls inside each other, with a ball that rolls through their gaps to
/// the middle. Then the walls turn to make a new one.
class _MazeState extends ToyState<Maze> {
  /// Walls with a gap. The outermost wall has none.
  static const _rings = 4;

  /// Where each wall's gap is, from the middle outward, and where they are
  /// turning from.
  var _gaps = List.filled(_rings, 0.0);
  var _before = List.filled(_rings, 0.0);

  /// A short wall across each lane, so there is a long way round and a dead
  /// end. One per lane can never shut the ball in.
  var _bars = List.filled(_rings, 0.0);

  Offset _center = Offset.zero;
  double _radius = 180;
  double _ball = 11;
  Offset _at = Offset.zero;
  Offset _speed = Offset.zero;
  int _lane = _rings;
  Offset _tilt = Offset.zero;
  Offset _wokenAt = Offset.zero;
  double _still = 0;
  double _rolled = 0;
  final _fingers = <int, Offset>{};

  /// Seconds since the ball reached the middle, or null while it's rolling.
  double? _home;

  double _wall(int ring) => _radius * (.2 + .2 * ring);
  double get _thick => _radius * .035;

  @override
  String get semanticLabel =>
      'Tilt, or hold a finger where the ball should go. Find the middle.';

  @override
  Motion createMotion() => Motion(
    onGravity: (g) {
      _tilt = Offset(-g.x, g.y) * 110;
      // Sensors never stop reporting, so only wake for a real tilt.
      if ((_tilt - _wokenAt).distance > 20) {
        _wokenAt = _tilt;
        _still = 0;
        wake();
      }
    },
  );

  @override
  void layout() {
    _center = size.center(Offset.zero);
    _radius = min(size.shortestSide * .46, 360);
    _ball = _radius * .06;
    _build();
    _before = _gaps;
    _start();
  }

  void _build() {
    _before = _gaps;
    final gaps = List.filled(_rings, 0.0);
    final bars = List.filled(_rings, 0.0);
    var angle = random.nextDouble() * 2 * pi;
    for (var i = _rings - 1; i >= 0; i--) {
      final turn =
          (random.nextBool() ? 1 : -1) * pi * (.5 + random.nextDouble() * .4);
      // The bar goes on the short way round to the next gap.
      bars[i] = angle + turn / 2;
      angle += turn;
      gaps[i] = angle;
    }
    _gaps = gaps;
    _bars = bars;
  }

  void _start() {
    // The far side from the first gap.
    final out = (_wall(_rings - 1) + _wall(_rings)) / 2;
    _at = Offset.fromDirection(_gaps[_rings - 1] + pi, out);
    _speed = Offset.zero;
    _lane = _rings;
    _home = null;
    _still = 0;
  }

  @override
  void down(int pointer, Offset at) {
    _fingers[pointer] = at;
    feel.play(Sfx.tick, buzz: Buzz.light);
    _still = 0;
    wake();
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) =>
      _fingers[pointer] = at;

  @override
  void up(int pointer) {
    _fingers.remove(pointer);
    _still = 0;
  }

  /// Half the angle that a gap spans.
  double _opening(int ring) => asin(min(1, _ball * 2 / _wall(ring)));

  /// Pushes the ball out of something solid that is [depth] deep along [way].
  void _hit(Offset way, double depth) {
    _at += way * depth;
    final closing = -(_speed.dx * way.dx + _speed.dy * way.dy);
    if (closing <= 0) return;
    _speed += way * closing * (closing > 50 ? 1.4 : 1);
    if (closing < 45) return;
    final strength = (closing / 420).clamp(0.0, 1.0);
    feel.play(
      Sfx.clack,
      buzz: strength > .4 ? Buzz.medium : Buzz.tick,
      volume: .12 + strength * .6,
      pitch: 1.5,
    );
  }

  void _collide() {
    final reach = _ball + _thick / 2;
    for (var ring = 0; ring <= _rings; ring++) {
      final away = _at.distance;
      if (away < 1) break;
      final off = away - _wall(ring);
      if (off.abs() >= reach) continue;
      if (ring < _rings) {
        final turn = wrapAngle(_at.direction - _gaps[ring]);
        if (turn.abs() < _opening(ring)) {
          // In the gap, so only the ends of the wall are in the way.
          for (final side in const [-1, 1]) {
            final end = Offset.fromDirection(
              _gaps[ring] + side * _opening(ring),
              _wall(ring),
            );
            final gap = _at - end;
            if (gap.distance < reach && gap.distance > 0) {
              _hit(gap / gap.distance, reach - gap.distance);
            }
          }
          continue;
        }
      }
      final out = ring < _rings && off > 0 ? 1.0 : -1.0;
      _hit(_at / away * out, reach - off * out);
    }
    for (var lane = 0; lane < _rings; lane++) {
      final way = Offset.fromDirection(_bars[lane]);
      final along = (_at.dx * way.dx + _at.dy * way.dy).clamp(
        _wall(lane),
        _wall(lane + 1),
      );
      final gap = _at - way * along;
      if (gap.distance < reach && gap.distance > 0) {
        _hit(gap / gap.distance, reach - gap.distance);
      }
    }
  }

  @override
  bool step(double dt) {
    if (_home case final home?) {
      final now = _home = home + dt;
      if (now < 1.1) return true;
      _start();
      feel.play(Sfx.pop, buzz: Buzz.medium);
      return true;
    }
    const passes = 5;
    final h = dt / passes;
    // Slow enough never to jump through a wall.
    final fastest = _ball * .45 * passes * 30;
    for (var pass = 0; pass < passes; pass++) {
      var pull = _tilt;
      for (final finger in _fingers.values) {
        final way = finger - _center - _at;
        final far = way.distance;
        if (far > 1) pull += way / far * min(far * 14, 800);
      }
      _speed = (_speed + pull * h) * exp(-(_fingers.isEmpty ? .9 : 3) * h);
      if (_speed.distance > fastest) _speed *= fastest / _speed.distance;
      _at += _speed * h;
      _collide();
    }
    _rolled += _speed.distance * dt;
    // Silent in the middle, as a tiny buzz would swallow the big one.
    if (_rolled > _ball * 2.2 && _lane > 0) {
      _rolled = 0;
      feel.play(Sfx.tick, buzz: Buzz.tick, pitch: .8, volume: .3);
    }
    final away = _at.distance;
    var lane = 0;
    while (lane < _rings && away > _wall(lane)) {
      lane++;
    }
    if (lane != _lane) {
      _lane = lane;
      // Higher the closer it gets.
      if (lane > 0) {
        feel.play(
          Sfx.note,
          buzz: Buzz.medium,
          pitch: pow(2, (_rings - lane) * 3 / 12).toDouble(),
          volume: .6,
        );
      }
    }
    // Touching the middle is enough.
    if (away < _radius * .1 + _ball * .7) {
      _home = 0;
      _at = _speed = Offset.zero;
      _build();
      feel.play(Sfx.chime, buzz: Buzz.heavy);
      return true;
    }
    _still = _speed.distance < 8 && _fingers.isEmpty ? _still + dt : 0;
    return _still < .4;
  }

  /// A curved wall, or a whole ring if it spans a full turn.
  Path _curve(double radius, double from, double sweep) {
    final outer = Rect.fromCircle(center: _center, radius: radius + _thick / 2);
    final inner = Rect.fromCircle(center: _center, radius: radius - _thick / 2);
    if (sweep >= 2 * pi) {
      return Path()
        ..fillType = PathFillType.evenOdd
        ..addOval(outer)
        ..addOval(inner);
    }
    return Path()
      ..arcTo(outer, from, sweep, true)
      ..arcTo(inner, from + sweep, -sweep, false)
      ..close();
  }

  @override
  void draw(Canvas canvas) {
    look.circle(canvas, _center, _radius * 1.07, look.color(5), lift: 8);
    canvas.drawCircle(
      _center,
      _radius,
      Paint()..color = look.background[look.dark ? 0 : 1],
    );
    final home = _home;
    final glow = home == null ? 0.0 : sin(min(1, home / .7) * pi);
    look.circle(
      canvas,
      _center,
      _radius * (.1 + .05 * glow),
      look.color(2),
      lift: 2,
    );
    // After a win, the walls turn to where the new gaps are.
    final turned = home == null
        ? 1.0
        : Curves.easeInOut.transform((home / .9).clamp(0, 1));
    for (var ring = 0; ring < _rings; ring++) {
      final gap =
          _before[ring] + wrapAngle(_gaps[ring] - _before[ring]) * turned;
      final half = _opening(ring);
      look.solid(
        canvas,
        _curve(_wall(ring), gap + half, 2 * pi - 2 * half),
        look.color(const [0, 1, 3, 4][ring]),
        lift: 2,
        light: true,
      );
    }
    for (var lane = 0; lane < _rings; lane++) {
      final reach = (_wall(lane + 1) - _wall(lane) + _thick) / 2 * turned;
      if (reach < 1) continue;
      canvas.save();
      canvas.translate(_center.dx, _center.dy);
      canvas.rotate(_bars[lane]);
      look.solid(
        canvas,
        pill(
          Rect.fromCenter(
            center: Offset((_wall(lane) + _wall(lane + 1)) / 2, 0),
            width: reach * 2,
            height: _thick,
          ),
        ),
        look.color(const [1, 3, 4, 5][lane]),
        lift: 2,
        light: true,
      );
      canvas.restore();
    }
    final shown = home == null ? 1.0 : 1 - (home / .6).clamp(0.0, 1.0);
    if (shown <= 0) return;
    final ball = Rect.fromCircle(center: _center + _at, radius: _ball * shown);
    canvas.drawOval(
      ball.shift(const Offset(0, 3)),
      Paint()..color = Colors.black.withValues(alpha: .3),
    );
    // Steel, in every look, so that it stands out from the walls.
    canvas.drawOval(
      ball,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-.4, -.5),
          radius: 1.1,
          colors: [Colors.white, Color(0xFFC9D0DC), Color(0xFF6F7888)],
          stops: [0, .45, 1],
        ).createShader(ball),
    );
  }
}
