import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import 'toy_state.dart';

class SkippingStones extends StatefulWidget {
  const SkippingStones({super.key});

  @override
  State<SkippingStones> createState() => _SkippingStonesState();
}

class _Throw {
  _Throw(this.side, this.hops, this.reach, this.from);

  /// Where it goes across the lake, from -1 to 1, and how far, from 0 at the
  /// shore to 1 at the far bank.
  final double side;
  final int hops;
  final double reach;

  /// Where it left the hand.
  final Offset from;
  double t = 0;
  int landed = 0;
  bool sunk = false;
}

/// Flick a flat stone across the lake and watch it skip.
class _SkippingStonesState extends ToyState<SkippingStones> {
  final _ripples = <(double, double, double)>[];
  _Throw? _stone;
  int? _finger;
  Offset _from = Offset.zero;

  /// How far the finger has dragged the stone in the hand.
  Offset _pull = Offset.zero;

  /// Recent finger positions and when, to judge the flick's speed.
  final _trail = <(Duration, Offset)>[];
  double _ready = 1;

  double _horizon = 0;
  double _shore = 0;
  Offset _hand = Offset.zero;

  @override
  String get semanticLabel => 'Flick the stone up across the water to skip it.';

  @override
  void layout() {
    _horizon = size.height * .3;
    _shore = size.height * .82;
    _hand = Offset(size.width / 2, size.height * .9);
  }

  /// Where a point on the lake shows on screen: far away is higher and smaller.
  Offset _see(double side, double far) {
    final depth = 1 / (1 + far * 3);
    final y = _horizon + (_shore - _horizon) * depth;
    return Offset(size.width / 2 + side * size.width * .48 * depth, y);
  }

  double _scale(double far) => 1 / (1 + far * 3);

  /// It leaves the hand in the middle and drifts to its side as it goes.
  double _lateral(_Throw stone, double far) => stone.side * min(1, far * 3);

  @override
  void down(int pointer, Offset at) {
    feel.play(Sfx.click, buzz: Buzz.light, pitch: .7, volume: .4);
    if (_finger == null && _stone == null && _ready == 1) {
      _finger = pointer;
      _from = at;
      _trail
        ..clear()
        ..add((touchTime, at));
    }
    wake();
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    if (pointer != _finger) return;
    _pull = at - _from;
    _trail
      ..add((time, at))
      ..removeWhere((sample) => (time - sample.$1).inMilliseconds > 120);
    wake();
  }

  @override
  void up(int pointer) {
    if (pointer != _finger) return;
    _finger = null;
    final pull = _pull;
    if (pull.dy > -30) return wake();
    // The whole flick counts: a longer, quicker one goes further and skips
    // more times. A finger that stopped before letting go throws gently.
    final recent = _trail
        .where((sample) => (touchTime - sample.$1).inMilliseconds <= 120)
        .toList();
    var speed = 0.0;
    if (recent.length > 1) {
      final took = max(16, (touchTime - recent.first.$1).inMilliseconds) / 1000;
      speed = (recent.last.$2 - recent.first.$2).distance / took;
    }
    final long = (-pull.dy / (size.height * .5)).clamp(0.0, 1.0);
    final power = (long * .6 + (speed / 3500).clamp(0.0, 1.0) * .4).clamp(
      0.0,
      1.0,
    );
    final hops = (2 + power * 7).round().clamp(2, 9);
    final side = (pull.dx / pull.dy.abs() * .8).clamp(-.9, .9);
    _stone = _Throw(side, hops, .25 + power * .75, _held);
    _pull = Offset.zero;
    _ready = 0;
    feel.play(Sfx.zip, buzz: Buzz.medium, pitch: 1.1, volume: .4);
    wake();
  }

  /// The stone in the hand follows the finger a little way.
  Offset get _held =>
      _hand +
      Offset(
        (_pull.dx * .4).clamp(-size.width * .3, size.width * .3),
        (_pull.dy * .4).clamp(-size.height * .1, size.height * .05),
      );

  @override
  bool step(double dt) {
    var moving = false;
    if (_stone case final stone?) {
      moving = true;
      stone.t += dt / (1.1 + stone.hops * .18);
      // Each skip comes a little sooner than the last.
      final skips = [
        for (var i = 1; i <= stone.hops; i++)
          1 - pow(1 - i / stone.hops, 1.6).toDouble(),
      ];
      while (stone.landed < skips.length && stone.t >= skips[stone.landed]) {
        stone.landed++;
        final far = stone.reach * skips[stone.landed - 1];
        final last = stone.landed == skips.length;
        _ripples.add((_lateral(stone, far), far, 0));
        if (last) {
          stone.sunk = true;
          feel.play(Sfx.splash, buzz: Buzz.medium, pitch: .75, volume: .55);
        } else {
          feel.play(
            Sfx.splash,
            buzz: Buzz.light,
            pitch: 1.25 + stone.landed * .08,
            volume: max(.2, .55 - stone.landed * .05),
          );
        }
      }
      if (stone.sunk) _stone = null;
    }
    if (_finger == null && _pull != Offset.zero) {
      // A stone that wasn't thrown slides back into the hand.
      _pull *= exp(-14 * dt);
      if (_pull.distance < .5) _pull = Offset.zero;
      moving = true;
    }
    if (_stone == null && _ready < 1) {
      _ready = min(1, _ready + dt * 1.5);
      if (_ready == 1) {
        feel.play(Sfx.clack, buzz: Buzz.tick, pitch: .7, volume: .3);
      }
      moving = true;
    }
    for (var i = _ripples.length - 1; i >= 0; i--) {
      final (side, far, age) = _ripples[i];
      if (age > 2.4) {
        _ripples.removeAt(i);
      } else {
        _ripples[i] = (side, far, age + dt);
      }
    }
    return moving || _ripples.isNotEmpty;
  }

  @override
  void draw(Canvas canvas) {
    final water = look.dark ? const Color(0xFF1D3B5C) : const Color(0xFF8FCBEA);
    final far = look.dark ? const Color(0xFF2E5677) : const Color(0xFFBFE4F5);
    final lake = Rect.fromLTRB(0, _horizon, size.width, _shore + 20);
    canvas.drawRect(
      lake,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [far, water],
        ).createShader(lake),
    );
    // Hills on the far bank, and the near shore.
    final hills = Path()..moveTo(0, _horizon);
    for (var x = 0.0; x <= size.width; x += 8) {
      hills.lineTo(
        x,
        _horizon - 14 - 10 * sin(x / size.width * 5) - 6 * sin(x / 23),
      );
    }
    hills
      ..lineTo(size.width, _horizon + 2)
      ..lineTo(0, _horizon + 2)
      ..close();
    canvas.drawPath(hills, Paint()..color = shade(look.color(3), -.15));
    final sand = look.dark ? const Color(0xFF7A6A4E) : const Color(0xFFEAD7AE);
    final beach = Path()..moveTo(0, _shore + 6);
    for (var x = 0.0; x <= size.width; x += 10) {
      beach.lineTo(x, _shore + 6 + 6 * sin(x / 40));
    }
    beach
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(beach, Paint()..color = sand);
    for (final (side, distance, age) in _ripples) {
      final at = _see(side, distance);
      final scale = _scale(distance);
      for (var k = 0; k < 3; k++) {
        final grow = age - k * .25;
        if (grow <= 0) continue;
        final r = (12 + grow * 60) * scale + 4;
        canvas.drawOval(
          Rect.fromCenter(center: at, width: r * 2, height: r * .5),
          stroke(
            2.2 * scale + .8,
            Colors.white.withValues(alpha: max(0, .8 - grow / 2.2)),
          ),
        );
      }
    }
    if (_stone case final stone?) {
      final t = stone.t;
      // Between skips it arcs up a little, lower each time.
      final skips = [
        0.0,
        for (var i = 1; i <= stone.hops; i++)
          1 - pow(1 - i / stone.hops, 1.6).toDouble(),
      ];
      var i = 0;
      while (i + 1 < skips.length && skips[i + 1] < t) {
        i++;
      }
      final a = skips[i], b = skips[min(i + 1, skips.length - 1)];
      final within = b > a ? ((t - a) / (b - a)).clamp(0.0, 1.0) : 1.0;
      final distance = stone.reach * t;
      final ground = _see(_lateral(stone, distance), distance);
      final lift = (i == 0 ? 90 : 40 / i) * sin(within * pi) * _scale(distance);
      // The first arc starts from the hand on the beach.
      final from = i == 0 ? Offset.lerp(stone.from, ground, within)! : ground;
      final at = from - Offset(0, lift);
      _drawStone(canvas, at, _scale(distance));
    }
    if (_ready > 0) _drawStone(canvas, _held + Offset(0, (1 - _ready) * 30), 1);
  }

  void _drawStone(Canvas canvas, Offset at, double scale) {
    final r = size.shortestSide * .07 * scale + 2;
    look.solid(
      canvas,
      Path()
        ..addOval(Rect.fromCenter(center: at, width: r * 2, height: r * .9)),
      const Color(0xFF8E949C),
      lift: 3 * scale,
    );
  }
}
