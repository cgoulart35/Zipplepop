import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import 'toy_state.dart';

class Dandelion extends StatefulWidget {
  const Dandelion({super.key});

  @override
  State<Dandelion> createState() => _DandelionState();
}

class _Seed {
  _Seed(this.angle, this.reach);

  /// Where it grows on the head, and how far out.
  final double angle, reach;
  Offset? at;
  Offset speed = Offset.zero;
  double spin = 0;
  double age = 0;
}

/// Swipe through the seed head and the seeds float away on the breeze.
class _DandelionState extends ToyState<Dandelion> {
  static const _count = 80;

  List<_Seed> _seeds = [];
  double _grow = 1;
  double _regrow = 0;
  double _clock = 0;

  Offset _head = Offset.zero;
  Offset _root = Offset.zero;
  double _radius = 60;

  @override
  String get semanticLabel =>
      'Swipe through the seed head to blow the seeds away.';

  @override
  void initState() {
    super.initState();
    _fresh();
  }

  void _fresh() {
    _seeds = [
      for (var i = 0; i < _count; i++) _Seed(i * 2.39996, .75 + (i % 5) * .06),
    ];
  }

  @override
  void layout() {
    _radius = size.shortestSide * .2;
    _head = Offset(size.width / 2, size.height * .38);
    _root = Offset(size.width / 2 + _radius * .3, size.height + 10);
  }

  Offset _tip(_Seed seed) =>
      _head + Offset.fromDirection(seed.angle, _radius * seed.reach * _grow);

  int get _left => _seeds.where((seed) => seed.at == null).length;

  @override
  void down(int pointer, Offset at) {
    if ((at - _head).distance < _radius * 1.2 && _grow == 1) {
      // A tap lets a few go.
      _release(at, Offset.zero, 5);
    } else {
      feel.play(Sfx.rub, buzz: Buzz.light, pitch: 1.8, volume: .25);
    }
    wake();
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    if (_grow < 1) return;
    _release(at, delta, 99);
  }

  /// Seeds near the finger come loose and fly the way it was moving.
  void _release(Offset at, Offset delta, int most) {
    var count = 0;
    for (final seed in _seeds) {
      if (seed.at != null || count >= most) continue;
      final tip = _tip(seed);
      final near = most < 99 ? _radius * .6 : _radius * .45;
      if ((tip - at).distance > near) continue;
      seed
        ..at = tip
        ..speed =
            delta * 18 +
            Offset.fromDirection(seed.angle, 40 + random.nextDouble() * 40)
        ..spin = (random.nextDouble() - .5) * 3;
      count++;
    }
    if (count > 0) {
      feel.play(
        Sfx.shimmer,
        buzz: count > 6 ? Buzz.medium : Buzz.light,
        volume: min(.5, .15 + count * .03),
        pitch: .8,
      );
      wake();
    }
  }

  @override
  bool step(double dt) {
    var moving = false;
    _clock += dt;
    // A soft breeze that rises and falls.
    final breeze = Offset(
      45 + 25 * sin(_clock * .7),
      -18 + 12 * sin(_clock * 1.3),
    );
    for (final seed in _seeds) {
      final at = seed.at;
      if (at == null) continue;
      seed
        ..speed = Offset.lerp(
          seed.speed,
          breeze,
          1 - exp(-(calm ? 1.4 : .9) * dt),
        )!
        ..at =
            at +
            seed.speed * dt +
            Offset(sin(_clock * 2 + seed.angle) * 10 * dt, 0)
        ..spin += sin(_clock * 3 + seed.angle) * dt
        ..age += dt;
      moving = true;
    }
    _seeds.removeWhere((seed) {
      final at = seed.at;
      return at != null &&
          (at.dx > size.width + 40 ||
              at.dx < -40 ||
              at.dy < -40 ||
              at.dy > size.height + 40);
    });
    // Once nearly bare, a new flower grows and goes to seed.
    if (_regrow == 0 && _grow == 1 && _left < _count * .12) {
      _regrow = 1.2;
    }
    if (_regrow > 0) {
      _regrow -= dt;
      if (_regrow <= 0) {
        _regrow = 0;
        for (final seed in _seeds) {
          if (seed.at == null) {
            seed
              ..at = _tip(seed)
              ..speed = Offset.fromDirection(seed.angle, 30);
          }
        }
        final flying = _seeds.where((seed) => seed.at != null).toList();
        _fresh();
        _seeds.addAll(flying);
        _grow = 0;
        feel.play(Sfx.pop, buzz: Buzz.light, pitch: 1.2, volume: .5);
      }
      moving = true;
    }
    if (_grow < 1) {
      final before = _grow;
      _grow = min(1, _grow + dt * .5);
      if (before < .5 && _grow >= .5) {
        feel.play(Sfx.chime, buzz: Buzz.light, volume: .35, pitch: 1.3);
      }
      moving = true;
    }
    return moving;
  }

  @override
  void draw(Canvas canvas) {
    final stem = Path()
      ..moveTo(_root.dx, _root.dy)
      ..quadraticBezierTo(
        _root.dx - _radius * .6,
        (_root.dy + _head.dy) / 2,
        _head.dx,
        _head.dy,
      );
    canvas.drawPath(stem, stroke(_radius * .07, const Color(0xFF6FAF52)));
    for (final side in [-1, 1]) {
      final leaf = Path()
        ..moveTo(_root.dx - _radius * .3, size.height)
        ..quadraticBezierTo(
          _root.dx + side * _radius * 1.2,
          size.height - _radius * .9,
          _root.dx + side * _radius * 1.6,
          size.height - _radius * 1.4,
        )
        ..quadraticBezierTo(
          _root.dx + side * _radius * .6,
          size.height - _radius * .4,
          _root.dx - _radius * .3,
          size.height,
        );
      canvas.drawPath(leaf, Paint()..color = const Color(0xFF7DBE5E));
    }
    // The yellow flower shows while the new head is still growing.
    if (_grow < 1) {
      final bloom = sin(_grow * pi);
      for (var k = 0; k < 18; k++) {
        canvas.drawLine(
          _head,
          _head + Offset.fromDirection(k * pi / 9, _radius * .5 * bloom),
          stroke(
            _radius * .14,
            const Color(0xFFFFD23F).withValues(alpha: bloom),
          ),
        );
      }
    }
    final fluff = look.dark ? const Color(0xFFF2F2F2) : Colors.white;
    final line = look.dark ? const Color(0xCCE8E8E8) : const Color(0xFF9AA4AE);
    for (final seed in _seeds) {
      if (seed.at == null) {
        if (_grow < .5) continue;
        final show = (_grow - .5) * 2;
        final tip = _tip(seed);
        canvas.drawLine(
          _head,
          tip,
          stroke(1, line.withValues(alpha: .6 * show)),
        );
        _drawFluff(canvas, tip, seed.angle, show, fluff, line);
      } else {
        final at = seed.at!;
        final down = seed.spin + pi / 2;
        canvas.drawLine(
          at,
          at + Offset.fromDirection(down, _radius * .32),
          stroke(1, line),
        );
        canvas.drawCircle(
          at + Offset.fromDirection(down, _radius * .32),
          1.8,
          Paint()..color = const Color(0xFF8B6A4A),
        );
        _drawFluff(canvas, at, down + pi, 1, fluff, line);
      }
    }
    look.circle(canvas, _head, _radius * .14, const Color(0xFF9C8A6E), lift: 2);
  }

  void _drawFluff(
    Canvas canvas,
    Offset at,
    double angle,
    double show,
    Color fluff,
    Color line,
  ) {
    final reach = _radius * .2 * show;
    final hair = stroke(.9, line.withValues(alpha: .7 * show));
    for (var k = -3; k <= 3; k++) {
      canvas.drawLine(
        at,
        at + Offset.fromDirection(angle + k * .32, reach),
        hair,
      );
    }
    canvas.drawCircle(at, 1.6, Paint()..color = fluff.withValues(alpha: show));
  }
}
