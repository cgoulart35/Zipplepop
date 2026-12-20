import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import 'toy_state.dart';

class StoneStack extends StatefulWidget {
  const StoneStack({super.key});

  @override
  State<StoneStack> createState() => _StoneStackState();
}

enum _Where { ground, held, stack, falling }

class _Stone {
  _Stone(this.width, this.height, this.color, this.edge);

  final double width, height;
  final Color color;

  /// The outline, from -1 to 1 across and down.
  final List<Offset> edge;

  Offset at = Offset.zero;
  Offset speed = Offset.zero;
  double angle = 0, spin = 0;
  _Where where = _Where.ground;
  bool fromHand = false;

  /// The place on the sand it lies on or is heading for.
  int? spot;
  bool sliding = false;

  /// A little rock after landing on the pile.
  double wobble = 0;

  double get weight => width * height;
}

/// Pick up pebbles and balance them into a pile.
class _StoneStackState extends ToyState<StoneStack> {
  static const _colors = [
    Color(0xFF9AA0A6),
    Color(0xFF8D8478),
    Color(0xFFB4AA9A),
    Color(0xFF7E8B8C),
    Color(0xFFA59383),
    Color(0xFF6F7680),
    Color(0xFFBFB7AD),
    Color(0xFF857A6E),
    Color(0xFF9C9488),
  ];

  final _stones = <_Stone>[];
  final _stack = <_Stone>[];
  final _held = <int, (_Stone, Offset)>{};
  final _sand = <(Offset, Offset, double)>[];

  /// Places on the sand where a stone can lie: where its bottom touches.
  final _spots = <Offset>[];
  double _ground = 0;
  Rect _base = Rect.zero;
  double _unit = 60;

  @override
  String get semanticLabel => 'Pile the stones up, but keep them balanced.';

  @override
  void layout() {
    final tall = size.height >= size.width;
    _unit = size.shortestSide * (tall ? .17 : .15);
    _ground = size.height * (tall ? .8 : .76);
    _base = Rect.fromCenter(
      center: Offset(size.width / 2, _ground - _unit * .12),
      width: _unit * 1.5,
      height: _unit * .32,
    );
    _stones.clear();
    _stack.clear();
    _held.clear();
    final count = tall ? 7 : 9;
    for (var i = 0; i < count; i++) {
      final width = _unit * (1.25 - i * .06) * (.9 + random.nextDouble() * .2);
      final height = width * (.42 + random.nextDouble() * .18);
      _stones.add(
        _Stone(width, height, _colors[i % _colors.length], _outline()),
      );
    }
    // Pebbles lie scattered over the beach, a few rows deep.
    _spots.clear();
    final band = size.height - _ground;
    final gap = _unit * 1.4;
    for (var row = 0; row < 3; row++) {
      final y = _ground + band * (.14 + row * .3);
      for (
        var x = gap * (row.isOdd ? 1 : .55);
        x < size.width - gap * .45;
        x += gap
      ) {
        if (row == 0 &&
            (x - _base.center.dx).abs() < _base.width / 2 + gap * .45) {
          continue;
        }
        _spots.add(Offset(x, y));
      }
    }
    final free = List.generate(_spots.length, (i) => i)..shuffle(random);
    for (final (i, stone) in _stones.indexed) {
      stone
        ..spot = free[i % free.length]
        ..at = _lying(stone, _spots[stone.spot!]);
    }
  }

  List<Offset> _outline() {
    final bumps = List.generate(5, (_) => random.nextDouble() * 2 * pi);
    return [
      for (var k = 0; k < 28; k++)
        () {
          final a = k * 2 * pi / 28;
          var r = 1.0;
          for (final (i, phase) in bumps.indexed) {
            r += .025 * sin(a * (i + 2) + phase);
          }
          final y = sin(a);
          // Flatter on top and bottom, like a beach pebble.
          return Offset(cos(a) * r, y.sign * pow(y.abs(), .8) * r);
        }(),
    ];
  }

  Offset _lying(_Stone stone, Offset spot) =>
      spot - Offset(0, stone.height * .42);

  /// The nearest place on the sand that no other stone has.
  int _pick(_Stone stone) {
    final taken = {
      for (final other in _stones)
        if (other != stone && other.where != _Where.stack) ?other.spot,
    };
    var best = 0;
    var near = double.infinity;
    for (var i = 0; i < _spots.length; i++) {
      final d =
          (_spots[i].dx - stone.at.dx).abs() + (taken.contains(i) ? 1e5 : 0);
      if (d < near) {
        near = d;
        best = i;
      }
    }
    return best;
  }

  /// The top of the pile, and how far either side a stone can land on it.
  (double, double, double) get _top {
    if (_stack.isEmpty) {
      return (_base.top + 2, _base.center.dx, _base.width / 2);
    }
    final top = _stack.last;
    return (top.at.dy - top.height * .44, top.at.dx, top.width / 2);
  }

  bool _hits(_Stone stone, Offset at) {
    final d = at - stone.at;
    final x = d.dx / (stone.width / 2 + 10), y = d.dy / (stone.height / 2 + 10);
    return x * x + y * y < 1;
  }

  List<_Stone> get _lyingInOrder =>
      _stones.where((stone) => stone.where == _Where.ground).toList()..sort(
        (a, b) => (a.at.dy + a.height / 2).compareTo(b.at.dy + b.height / 2),
      );

  @override
  void down(int pointer, Offset at) {
    _Stone? picked;
    if (_stack.isNotEmpty && _hits(_stack.last, at)) {
      picked = _stack.removeLast();
    } else {
      for (final stone in _lyingInOrder.reversed) {
        if (_hits(stone, at)) {
          picked = stone;
          break;
        }
      }
    }
    if (picked == null) {
      if (_stack.any((stone) => _hits(stone, at))) {
        for (final stone in _stack) {
          stone.wobble = .5;
        }
        feel.play(Sfx.clack, buzz: Buzz.light, pitch: .7, volume: .4);
      } else {
        feel.play(Sfx.grain, buzz: Buzz.light, volume: .4);
        _puff(at, 4);
      }
      return wake();
    }
    picked
      ..where = _Where.held
      ..spot = null
      ..sliding = false
      ..speed = Offset.zero;
    _held[pointer] = (picked, picked.at - at);
    feel.play(Sfx.clack, buzz: Buzz.light, pitch: .6, volume: .35);
    wake();
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    final held = _held[pointer];
    if (held == null) return;
    final (stone, offset) = held;
    final to = at + offset;
    stone
      ..at = Offset(
        to.dx.clamp(0, size.width),
        min(to.dy, size.height - stone.height / 2),
      )
      ..speed = Offset(delta.dx * 4, 0);
    wake();
  }

  @override
  void up(int pointer) {
    final held = _held.remove(pointer);
    if (held == null) return;
    final stone = held.$1;
    stone
      ..where = _Where.falling
      ..fromHand = true
      ..speed = Offset(stone.speed.dx.clamp(-40, 40), 0);
    stone.spot = _pick(stone);
    wake();
  }

  void _puff(Offset at, int count) {
    for (var i = 0; i < count; i++) {
      final speed = Offset(
        (random.nextDouble() - .5) * 120,
        -40 - random.nextDouble() * 80,
      );
      _sand.add((at, speed, 0));
    }
  }

  /// Anything resting on a stone that sticks out past it slides off.
  void _settle() {
    for (var i = 0; i < _stack.length; i++) {
      var weight = 0.0, sum = 0.0;
      for (final stone in _stack.skip(i)) {
        weight += stone.weight;
        sum += stone.at.dx * stone.weight;
      }
      final middle = sum / weight;
      final (center, half) = i == 0
          ? (_base.center.dx, _base.width * .46)
          : (_stack[i - 1].at.dx, _stack[i - 1].width * .4);
      if ((middle - center).abs() <= half) continue;
      final way = (middle - center).sign;
      final falling = _stack.sublist(i);
      _stack.removeRange(i, _stack.length);
      for (final (k, stone) in falling.indexed) {
        stone
          ..where = _Where.falling
          ..fromHand = false
          ..speed = Offset(way * (70 + k * 30), -30 - k * 10)
          ..spin = way * (1.5 + random.nextDouble())
          ..spot = null;
      }
      for (final stone in falling) {
        stone.spot = _pick(stone);
      }
      feel.play(Sfx.clack, buzz: Buzz.heavy, pitch: .6);
      return;
    }
  }

  @override
  bool step(double dt) {
    var moving = _held.isNotEmpty;
    for (final stone in _stones) {
      if (stone.wobble > 0) {
        stone.wobble = max(0, stone.wobble - dt * settle(1.5));
        moving = true;
      }
      if (stone.sliding) {
        final to = _lying(stone, _spots[stone.spot!]);
        stone.at += (to - stone.at) * min(1, dt * 10);
        if ((to - stone.at).distance < .3) {
          stone
            ..at = to
            ..sliding = false;
        }
        moving = true;
      }
      if (stone.where == _Where.held) stone.angle *= exp(-8 * dt);
      if (stone.where != _Where.falling) continue;
      moving = true;
      final was = stone.at.dy + stone.height * .44;
      stone
        ..speed += Offset(0, 1800 * dt)
        ..at += stone.speed * dt
        ..angle += stone.spin * dt;
      final (top, center, half) = _top;
      final bottom = stone.at.dy + stone.height * .44;
      if (stone.fromHand &&
          stone.speed.dy > 0 &&
          (stone.at.dx - center).abs() < half + stone.width * .25 &&
          bottom >= top &&
          was <= top + 6) {
        stone
          ..where = _Where.stack
          ..at = Offset(stone.at.dx, top - stone.height * .44)
          ..angle = 0
          ..spin = 0
          ..spot = null
          ..wobble = 1;
        _stack.add(stone);
        feel.play(
          Sfx.clack,
          buzz: Buzz.medium,
          pitch: .7 + random.nextDouble() * .2,
          volume: .7,
        );
        _settle();
        continue;
      }
      final spot = _spots[stone.spot ??= _pick(stone)];
      if (stone.speed.dy > 0 && stone.at.dy >= _lying(stone, spot).dy) {
        stone
          ..where = _Where.ground
          ..at = Offset(stone.at.dx, _lying(stone, spot).dy)
          ..angle = 0
          ..spin = 0
          ..speed = Offset.zero
          ..sliding = true;
        feel.play(Sfx.thud, buzz: Buzz.medium, pitch: 1.1, volume: .55);
        feel.play(Sfx.grain, buzz: Buzz.none, volume: .3);
        _puff(Offset(stone.at.dx, spot.dy), 6);
      }
    }
    for (var i = _sand.length - 1; i >= 0; i--) {
      final (p, v, age) = _sand[i];
      if (age > .6) {
        _sand.removeAt(i);
      } else {
        _sand[i] = (p + v * dt, v + Offset(0, 500 * dt), age + dt);
      }
    }
    return moving || _sand.isNotEmpty;
  }

  @override
  void draw(Canvas canvas) {
    final sand = look.dark ? const Color(0xFF8C7A5E) : const Color(0xFFE8D3A6);
    canvas.drawRect(
      Rect.fromLTRB(0, _ground, size.width, size.height),
      Paint()..color = sand,
    );
    canvas.drawLine(
      Offset(0, _ground),
      Offset(size.width, _ground),
      stroke(2, shade(sand, -.12)),
    );
    look.solid(
      canvas,
      pill(_base, _base.height * .45),
      const Color(0xFF7C8088),
      lift: 3,
    );
    final order = [
      ..._stack,
      ..._lyingInOrder,
      ..._stones.where(
        (stone) => stone.where == _Where.falling || stone.where == _Where.held,
      ),
    ];
    for (final stone in order) {
      var angle = stone.angle;
      if (stone.where == _Where.stack) {
        angle += stone.wobble * sin(stone.wobble * 30) * .06;
      }
      final path = Path()
        ..addPolygon([
          for (final p in stone.edge)
            Offset(p.dx * stone.width / 2, p.dy * stone.height / 2),
        ], true);
      canvas.save();
      canvas.translate(stone.at.dx, stone.at.dy);
      canvas.rotate(angle);
      look.solid(
        canvas,
        path,
        stone.color,
        lift: stone.where == _Where.held ? 10 : 4,
      );
      canvas.restore();
    }
    for (final (p, _, age) in _sand) {
      canvas.drawCircle(
        p,
        2.2,
        Paint()..color = shade(sand, -.15).withValues(alpha: 1 - age / .6),
      );
    }
  }
}
