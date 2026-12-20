import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import '../core/motion.dart';
import 'toy_state.dart';

class Maraca extends StatefulWidget {
  const Maraca({super.key});

  @override
  State<Maraca> createState() => _MaracaState();
}

class _Seed {
  Offset at = Offset.zero;
  Offset speed = Offset.zero;
}

/// Shake it, or wave it with a finger, and the seeds rattle inside.
class _MaracaState extends ToyState<Maraca> {
  final _seeds = List.generate(24, (_) => _Seed());
  Offset _grip = Offset.zero;
  double _long = 360;
  double _head = 90;
  double _angle = 0;
  double _turning = 0;
  double _aim = 0;
  int? _pointer;
  Vec3? _smooth;
  double _quiet = 0;
  double _still = 0;

  Offset get _top => _grip + Offset(sin(_angle), -cos(_angle)) * _long;

  @override
  String get semanticLabel => 'Shake your phone, or wave it with a finger.';

  @override
  Motion createMotion() => Motion(
    onGravity: (g) {
      final old = _smooth ?? g;
      _smooth = (
        x: old.x + (g.x - old.x) * .15,
        y: old.y + (g.y - old.y) * .15,
        z: old.z + (g.z - old.z) * .15,
      );
      final jolt = sqrt(
        pow(g.x - old.x, 2) + pow(g.y - old.y, 2) + pow(g.z - old.z, 2),
      );
      if (jolt < 4) return;
      _turning += ((g.x - old.x) * .35).clamp(-5.0, 5.0);
      _rattle(Offset(-(g.x - old.x), g.y - old.y) * 60, jolt / 16);
    },
  );

  @override
  void layout() {
    final whole = min(size.height * .86, size.width * 1.35);
    _long = whole * .6;
    _head = whole * .2;
    _grip = Offset(size.width / 2, size.height / 2 + whole * .34);
    for (final (i, seed) in _seeds.indexed) {
      seed
        ..at = Offset(
          ((i % 8) - 3.5) * _head * .17,
          _head * (.8 - i ~/ 8 * .17),
        )
        ..speed = Offset.zero;
    }
    _still = 0;
  }

  /// Throws the seeds, with a sound as hard as the shake.
  void _rattle(Offset push, double strength) {
    for (final seed in _seeds) {
      seed.speed += push * (.5 + random.nextDouble());
    }
    if (_quiet <= 0) {
      _quiet = .07;
      feel.play(
        Sfx.shake,
        buzz: strength > .6 ? Buzz.heavy : Buzz.medium,
        pitch: .85 + random.nextDouble() * .3,
        volume: (.35 + strength * .65).clamp(0, 1),
      );
    }
    _still = 0;
    wake();
  }

  @override
  void down(int pointer, Offset at) {
    if (_pointer != null) return;
    _pointer = pointer;
    _rattle(const Offset(0, -260), .5);
    _point(at);
  }

  void _point(Offset at) {
    final reach = _grip - at;
    _aim = (atan2(-reach.dx, max(reach.dy, _long * .35))).clamp(-.75, .75);
    _still = 0;
    wake();
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    if (pointer == _pointer) _point(at);
  }

  @override
  void up(int pointer) {
    if (pointer != _pointer) return;
    _pointer = null;
    _aim = 0;
    wake();
  }

  @override
  bool step(double dt) {
    _quiet -= dt;
    final before = _turning;
    _turning += ((_aim - _angle) * 220 - _turning * settle(13)) * dt;
    _angle += _turning * dt;
    final jerk = _turning - before;
    // Seeds keep going when the shell changes direction.
    final push = Offset(-jerk * _long * .75, 0);
    final hard = jerk.abs() / max(dt, .004);
    if (hard > 42) _rattle(push * .3, hard / 190);
    final wall = _head * .9;
    var moving = false;
    final start = [for (final seed in _seeds) seed.at];
    for (final seed in _seeds) {
      seed.speed += push + Offset(0, 1500 * dt);
      seed.speed *= exp(-2.2 * dt);
      seed.at += seed.speed * dt;
      final out = seed.at.distance;
      if (out > wall) {
        final way = seed.at / out;
        final into = seed.speed.dx * way.dx + seed.speed.dy * way.dy;
        seed.at = way * wall;
        if (into > 0) seed.speed -= way * into * 1.35;
        seed.speed *= exp(-7 * dt);
      }
    }
    // Seeds pile up instead of overlapping.
    final gap = _head * .17;
    for (var i = 0; i < _seeds.length; i++) {
      for (var j = i + 1; j < _seeds.length; j++) {
        final a = _seeds[i], b = _seeds[j];
        final between = b.at - a.at;
        final distance = between.distance;
        if (distance >= gap || distance == 0) continue;
        final shove = between / distance * (gap - distance) * .4;
        a.at -= shove;
        b.at += shove;
      }
    }
    for (final (i, seed) in _seeds.indexed) {
      if (dt == 0) break;
      // Seeds held up by others aren't falling, so go by how far each got.
      final went = (seed.at - start[i]) / dt;
      if (went.distance < seed.speed.distance) seed.speed = went;
      if (went.distance > 45) moving = true;
    }
    if (_turning.abs() > .02 || (_aim - _angle).abs() > .004) moving = true;
    _still = moving ? 0 : _still + dt;
    return _still < .35;
  }

  @override
  void draw(Canvas canvas) {
    canvas.save();
    canvas.translate(_grip.dx, _grip.dy);
    canvas.rotate(_angle);
    final wide = _head * .34;
    look.solid(
      canvas,
      pill(Rect.fromLTRB(-wide / 2, -_long * .9, wide / 2, _head * .55)),
      look.color(1),
    );
    for (var i = 0; i < 3; i++) {
      look.solid(
        canvas,
        pill(
          Rect.fromCenter(
            center: Offset(0, -_long * (.08 + i * .1)),
            width: wide * 1.25,
            height: wide * .42,
          ),
        ),
        look.color(i + 3),
        lift: 1,
      );
    }
    canvas.restore();
    // The shell is half see-through, with the seeds behind its stripes.
    final top = _top;
    look.circle(canvas, top, _head * 1.04, look.color(4));
    canvas.drawCircle(
      top,
      _head * .93,
      Paint()..color = Colors.black.withValues(alpha: .3),
    );
    for (final (i, seed) in _seeds.indexed) {
      look.circle(
        canvas,
        top + seed.at,
        _head * .095,
        look.color(const [0, 1, 2, 3][i % 4]),
        lift: 0,
        light: true,
      );
    }
    canvas.save();
    canvas.translate(top.dx, top.dy);
    canvas.rotate(_angle);
    final stripe = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _head * .13
      ..color = look.color(0).withValues(alpha: .6);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset.zero,
        width: _head * .8,
        height: _head * 1.95,
      ),
      stripe,
    );
    canvas.drawCircle(
      Offset(-_head * .42, -_head * .5),
      _head * .13,
      Paint()..color = const Color(0x8CFFFFFF),
    );
    canvas.restore();
  }
}
