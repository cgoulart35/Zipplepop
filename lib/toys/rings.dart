import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import 'toy_state.dart';

class WaterRings extends StatefulWidget {
  const WaterRings({super.key});

  @override
  State<WaterRings> createState() => _WaterRingsState();
}

class _Ring {
  _Ring(this.at, this.color);

  Offset at;
  Offset speed = Offset.zero;
  final Color color;

  /// How far it has tumbled: flat to the eye at 0, edge on at a quarter turn.
  double tumble = 0;
  double roll = 0;

  /// The peg it's threaded on, if any.
  int? peg;
}

/// Pump water to float the rings up, and land them on the pegs.
class _WaterRingsState extends ToyState<WaterRings> {
  final _rings = <_Ring>[];
  final _bubbles = <(Offset, double, double)>[];
  final _pumping = <int, int>{};
  final _jets = [0.0, 0.0];
  double _sinceBubble = 0;
  double _cheer = 0;

  Rect _tank = Rect.zero;
  final _pegs = <Offset>[];
  final _buttons = <Offset>[];
  double _ring = 20;

  @override
  String get semanticLabel =>
      'Press the buttons to pump water and land the rings on the pegs.';

  @override
  void layout() {
    final tall = size.height >= size.width;
    final button = min(56.0, size.shortestSide * .14);
    _tank = tall
        ? Rect.fromLTRB(18, 16, size.width - 18, size.height - button * 2 - 24)
        : Rect.fromLTRB(
            size.width * .18,
            12,
            size.width * .82,
            size.height - button * 1.6 - 16,
          );
    _ring = _tank.shortestSide * .07;
    _pegs
      ..clear()
      ..add(
        Offset(_tank.left + _tank.width * .32, _tank.top + _tank.height * .42),
      )
      ..add(
        Offset(_tank.left + _tank.width * .68, _tank.top + _tank.height * .42),
      );
    _buttons
      ..clear()
      ..add(Offset(_tank.left + _tank.width * .22, _tank.bottom + button * .95))
      ..add(
        Offset(_tank.right - _tank.width * .22, _tank.bottom + button * .95),
      );
    _rings.clear();
    for (var i = 0; i < 8; i++) {
      _rings.add(
        _Ring(
            Offset(
              _tank.left + _tank.width * (.12 + i * .108),
              _tank.bottom - _ring * 1.3,
            ),
            look.color(i),
          )
          ..tumble = random.nextDouble() * pi
          ..roll = random.nextDouble() - .5,
      );
    }
  }

  double get _floor => _tank.bottom - _ring * .6;
  double get _pegBase => _tank.bottom - _tank.height * .12;

  @override
  void down(int pointer, Offset at) {
    for (var i = 0; i < _buttons.length; i++) {
      if ((at - _buttons[i]).distance < _ring * 2.6) {
        _pumping[pointer] = i;
        _pump(i);
        return;
      }
    }
    // A tap on the glass sends a little wobble through the water.
    for (final ring in _rings) {
      if (ring.peg != null) continue;
      ring.speed += Offset((random.nextDouble() - .5) * 40, -20);
    }
    feel.play(Sfx.tick, buzz: Buzz.light, volume: .5);
    wake();
  }

  void _pump(int i) {
    _jets[i] = 1;
    feel.play(
      Sfx.splash,
      buzz: Buzz.medium,
      pitch: .8 + random.nextDouble() * .15,
      volume: .5,
    );
    wake();
  }

  @override
  void up(int pointer) => _pumping.remove(pointer);

  @override
  bool step(double dt) {
    var moving = false;
    for (final i in _pumping.values) {
      // Holding keeps pumping, in gentle pushes.
      if (_jets[i] < .55) _pump(i);
    }
    for (var i = 0; i < 2; i++) {
      if (_jets[i] > 0) {
        _jets[i] = max(0, _jets[i] - dt * 1.6);
        moving = true;
        _sinceBubble += dt;
        if (_sinceBubble > .03) {
          _sinceBubble = 0;
          final x = _buttons[i].dx + (random.nextDouble() - .5) * _ring;
          _bubbles.add((
            Offset(x, _tank.bottom - 6),
            2 + random.nextDouble() * 4,
            0,
          ));
        }
      }
    }
    var landed = false;
    for (final ring in _rings) {
      if (ring.peg case final peg?) {
        // Threaded rings slide down their peg and settle on the ones below.
        final below = _rings.where(
          (other) =>
              other.peg == peg && other != ring && other.at.dy > ring.at.dy,
        );
        final stop = below.isEmpty
            ? _pegBase - _ring * .25
            : below.map((other) => other.at.dy).reduce(min) - _ring * .32;
        final want = Offset(_pegs[peg].dx, stop);
        if ((want - ring.at).distance > .3) {
          ring.at += (want - ring.at) * min(1, dt * 5);
          moving = true;
        } else {
          ring.at = want;
        }
        ring.tumble += (pi / 2 - ring.tumble) * min(1, dt * 8);
        continue;
      }
      var push = Offset.zero;
      for (var i = 0; i < 2; i++) {
        if (_jets[i] == 0) continue;
        final away = (ring.at.dx - _buttons[i].dx).abs() / (_tank.width * .35);
        final strength = _jets[i] * exp(-away * away * 2) * (calm ? 900 : 1300);
        push += Offset(
          (ring.at.dx - _buttons[i].dx).sign * strength * .15,
          -strength,
        );
      }
      // Rings sink slowly through the water and drift to a stop.
      ring.speed += (push + const Offset(0, 120)) * dt;
      ring.speed *= exp(-1.8 * dt);
      ring.at += ring.speed * dt;
      ring.tumble += (ring.roll + ring.speed.dx * .004) * dt * 3;
      ring.roll *= exp(-.3 * dt);
      if (push != Offset.zero) ring.roll += (random.nextDouble() - .5) * dt * 6;
      final r = _ring;
      if (ring.at.dx < _tank.left + r || ring.at.dx > _tank.right - r) {
        ring.at = Offset(
          ring.at.dx.clamp(_tank.left + r, _tank.right - r),
          ring.at.dy,
        );
        ring.speed = Offset(-ring.speed.dx * .4, ring.speed.dy);
      }
      if (ring.at.dy < _tank.top + r) {
        ring.at = Offset(ring.at.dx, _tank.top + r);
        ring.speed = Offset(ring.speed.dx, 0);
      }
      if (ring.at.dy > _floor) {
        ring.at = Offset(ring.at.dx, _floor);
        ring.speed = Offset(ring.speed.dx * .5, 0);
      }
      for (var p = 0; p < _pegs.length; p++) {
        final peg = _pegs[p];
        final off = ring.at.dx - peg.dx;
        // Comes down over the tip, lying flat enough to slip on.
        final flat = cos(ring.tumble).abs() < .55;
        if (ring.speed.dy > 0 &&
            off.abs() < r * .45 &&
            (ring.at.dy - peg.dy).abs() < r * .5 &&
            flat) {
          ring
            ..peg = p
            ..speed = Offset.zero;
          landed = true;
        } else if (ring.at.dy > peg.dy && off.abs() < r + 4) {
          // Otherwise it bumps off the peg's side.
          ring.at = Offset(
            peg.dx + (off == 0 ? 1 : off.sign) * (r + 4),
            ring.at.dy,
          );
          ring.speed = Offset(-ring.speed.dx * .5, ring.speed.dy);
        }
      }
      if (ring.speed.distance > 2 || ring.at.dy < _floor - .5) {
        moving = true;
      } else {
        ring.speed = Offset.zero;
      }
    }
    if (landed) {
      feel.play(Sfx.clink, buzz: Buzz.medium, pitch: 1.2);
      if (_rings.every((ring) => ring.peg != null)) {
        _cheer = 2.4;
        feel.play(Sfx.fanfare, buzz: Buzz.heavy, volume: .7);
      } else {
        feel.play(Sfx.chime, buzz: Buzz.none, volume: .4);
      }
    }
    if (_cheer > 0) {
      _cheer -= dt;
      if (_cheer <= 0) {
        // Off they float again, to play once more.
        for (final ring in _rings) {
          ring
            ..peg = null
            ..speed = Offset(
              (random.nextDouble() - .5) * 120,
              -200 - random.nextDouble() * 160,
            );
        }
        feel.play(Sfx.splash, buzz: Buzz.medium);
      }
      moving = true;
    }
    for (var i = _bubbles.length - 1; i >= 0; i--) {
      final (p, r, age) = _bubbles[i];
      final next = p + Offset(sin(age * 9 + r) * 12 * dt, -(160 + r * 20) * dt);
      if (next.dy < _tank.top + 4) {
        _bubbles.removeAt(i);
      } else {
        _bubbles[i] = (next, r, age + dt);
      }
    }
    return moving || _bubbles.isNotEmpty;
  }

  @override
  void draw(Canvas canvas) {
    look.solid(canvas, pill(_tank.inflate(12), 22), look.color(4), lift: 8);
    final water = look.dark ? const Color(0xFF1E4F7A) : const Color(0xFFBFE6FA);
    canvas.drawRRect(
      RRect.fromRectAndRadius(_tank, const Radius.circular(14)),
      Paint()..color = water,
    );
    // The seabed scene at the bottom of the tank.
    final bed = Rect.fromLTRB(
      _tank.left,
      _tank.bottom - _tank.height * .1,
      _tank.right,
      _tank.bottom,
    );
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        bed,
        bottomLeft: const Radius.circular(14),
        bottomRight: const Radius.circular(14),
      ),
      Paint()
        ..color = (look.dark
            ? const Color(0xFF6B5A3E)
            : const Color(0xFFF1DDAF)),
    );
    for (final peg in _pegs) {
      look.solid(
        canvas,
        pill(Rect.fromLTRB(peg.dx - 4, peg.dy, peg.dx + 4, _pegBase + 6), 4),
        look.color(5),
        lift: 2,
      );
      look.circle(canvas, peg, 6, look.color(5), lift: 2);
    }
    for (final (p, r, _) in _bubbles) {
      canvas.drawCircle(p, r, stroke(1.2, Colors.white.withValues(alpha: .7)));
    }
    for (final ring in _rings) {
      final tall = max(.12, cos(ring.tumble).abs());
      canvas.save();
      canvas.translate(ring.at.dx, ring.at.dy);
      canvas.scale(1, tall);
      canvas.drawCircle(
        Offset.zero,
        _ring * .78,
        stroke(_ring * .42 / sqrt(tall).clamp(.6, 1.0), ring.color),
      );
      canvas.drawCircle(
        Offset.zero,
        _ring * .78,
        stroke(_ring * .1, Colors.white.withValues(alpha: .35)),
      );
      canvas.restore();
    }
    // Glass shine over everything.
    canvas.drawLine(
      _tank.topLeft + Offset(_tank.width * .08, 14),
      _tank.topLeft + Offset(_tank.width * .08, _tank.height * .5),
      stroke(6, Colors.white.withValues(alpha: .25)),
    );
    for (var i = 0; i < _buttons.length; i++) {
      final pressed = _pumping.values.contains(i);
      look.circle(
        canvas,
        _buttons[i],
        _ring * (pressed ? 1.9 : 2.1),
        look.color(i == 0 ? 0 : 1),
        lift: pressed ? 2 : 7,
      );
    }
  }
}
