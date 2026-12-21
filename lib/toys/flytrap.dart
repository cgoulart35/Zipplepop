import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import 'toy_state.dart';

class Flytrap extends StatefulWidget {
  const Flytrap({super.key});

  @override
  State<Flytrap> createState() => _FlytrapState();
}

class _Trap {
  _Trap(this.spot, this.facing, this.size);

  /// Where it sits as a share of the screen, which way its mouth faces, and
  /// how long its lobes are.
  final Offset spot;
  final double facing;
  final double size;

  /// How far open: 1 wide, 0 shut.
  double open = 1;
  int touches = 0;
  double since = 99;

  /// Shutting, then chewing, then slowly opening again.
  double snap = 0;
  double chew = 0;
  double twitch = 0;
  double sway = 0;
  double swaySpeed = 0;
}

/// Touch inside a trap twice and it snaps shut, then opens again slowly.
class _FlytrapState extends ToyState<Flytrap> {
  List<_Trap> _traps = [];
  Offset _pot = Offset.zero;
  double _unit = 50;

  @override
  String get semanticLabel => 'Touch inside a trap twice and it snaps shut.';

  @override
  void layout() {
    final tall = size.height >= size.width;
    _unit = size.shortestSide * (tall ? .2 : .17);
    _pot = Offset(size.width / 2, size.height * .9);
    final spots = tall
        ? const [
            (Offset(.28, .5), -2.2),
            (Offset(.55, .26), -1.5),
            (Offset(.76, .56), -.8),
          ]
        : const [
            (Offset(.3, .5), -2.3),
            (Offset(.5, .22), -1.57),
            (Offset(.7, .48), -.8),
          ];
    if (_traps.length != spots.length) {
      _traps = [
        for (final (spot, facing) in spots)
          _Trap(spot, facing, _unit * (spot.dy < .3 ? .95 : 1.1)),
      ];
    }
  }

  Offset _hinge(_Trap trap) {
    final base = Offset(trap.spot.dx * size.width, trap.spot.dy * size.height);
    return base + Offset(trap.sway * _unit * .3, 0);
  }

  /// The mouth: a rough triangle between the lobes where touches count.
  bool _inside(_Trap trap, Offset at) {
    final hinge = _hinge(trap);
    final local = at - hinge;
    final along = local.dx * cos(trap.facing) + local.dy * sin(trap.facing);
    final across = -local.dx * sin(trap.facing) + local.dy * cos(trap.facing);
    return along > -trap.size * .1 &&
        along < trap.size * 1.15 &&
        across.abs() < trap.size * (.15 + .5 * trap.open);
  }

  @override
  void down(int pointer, Offset at) {
    for (final trap in _traps) {
      if (!_inside(trap, at)) continue;
      if (trap.snap > 0 || trap.open < .9) {
        trap.twitch = 1;
        feel.play(Sfx.rub, buzz: Buzz.light, pitch: .9, volume: .3);
        return wake();
      }
      // A real flytrap waits for a second touch, so it doesn't close on rain.
      if (trap.touches >= 1 && trap.since < 20) {
        trap
          ..snap = 1
          ..touches = 0
          ..swaySpeed += 3;
        feel.play(Sfx.clack, buzz: Buzz.heavy, pitch: .75);
        feel.play(Sfx.thud, buzz: Buzz.none, pitch: 1.4, volume: .5);
      } else {
        trap
          ..touches = 1
          ..since = 0
          ..twitch = 1;
        feel.play(Sfx.tick, buzz: Buzz.light, pitch: 1.2, volume: .45);
      }
      return wake();
    }
    feel.play(Sfx.rub, buzz: Buzz.light, pitch: 1.4, volume: .2);
    for (final trap in _traps) {
      trap.swaySpeed += (random.nextDouble() - .5) * .8;
    }
    wake();
  }

  @override
  bool step(double dt) {
    var moving = false;
    for (final trap in _traps) {
      trap.since += dt;
      if (trap.snap > 0) {
        // Shut fast, chew a little, then open over several seconds.
        trap.open = max(.03, trap.open - dt * 9);
        if (trap.open == .03) {
          trap.snap = max(0, trap.snap - dt * .9);
          final before = trap.chew;
          trap.chew += dt;
          if (trap.chew < 1.2 &&
              (before * 3).floor() != (trap.chew * 3).floor()) {
            feel.play(Sfx.rub, buzz: Buzz.tick, pitch: .7, volume: .3);
          }
        }
        moving = true;
      } else if (trap.open < 1) {
        trap.chew = 0;
        trap.open = min(1, trap.open + dt / (calm ? 6 : 4));
        moving = true;
      }
      if (trap.twitch > 0) {
        trap.twitch = max(0, trap.twitch - dt * 3);
        moving = true;
      }
      if (trap.sway.abs() > .001 || trap.swaySpeed.abs() > .001) {
        trap.swaySpeed += (-trap.sway * 40 - trap.swaySpeed * settle(3)) * dt;
        trap.sway += trap.swaySpeed * dt;
        moving = true;
      } else {
        trap
          ..sway = 0
          ..swaySpeed = 0;
      }
    }
    return moving;
  }

  @override
  void draw(Canvas canvas) {
    final green = const Color(0xFF5DA84A);
    for (final trap in _traps) {
      final hinge = _hinge(trap);
      final stem = Path()
        ..moveTo(_pot.dx, _pot.dy - _unit * .3)
        ..quadraticBezierTo(
          hinge.dx,
          (_pot.dy + hinge.dy) / 2 + _unit * .4,
          hinge.dx - cos(trap.facing) * trap.size * .25,
          hinge.dy - sin(trap.facing) * trap.size * .25,
        );
      canvas.drawPath(stem, stroke(_unit * .08, shade(green, -.1)));
    }
    final pot = Path()
      ..moveTo(_pot.dx - _unit * .8, _pot.dy - _unit * .45)
      ..lineTo(_pot.dx + _unit * .8, _pot.dy - _unit * .45)
      ..lineTo(_pot.dx + _unit * .6, size.height)
      ..lineTo(_pot.dx - _unit * .6, size.height)
      ..close();
    look.solid(canvas, pot, look.color(1), lift: 6);
    look.solid(
      canvas,
      pill(
        Rect.fromCenter(
          center: _pot.translate(0, -_unit * .45),
          width: _unit * 1.8,
          height: _unit * .26,
        ),
        6,
      ),
      shade(look.color(1), .1),
      lift: 4,
    );
    for (final trap in _traps) {
      _drawTrap(canvas, trap, green);
    }
  }

  void _drawTrap(Canvas canvas, _Trap trap, Color green) {
    final hinge = _hinge(trap);
    final chewing = trap.chew > 0 && trap.chew < 1.2
        ? sin(trap.chew * 18) * .04
        : 0.0;
    final gape =
        trap.open * .55 +
        .03 +
        sin(trap.twitch * 20) * trap.twitch * .05 +
        chewing;
    canvas.save();
    canvas.translate(hinge.dx, hinge.dy);
    canvas.rotate(trap.facing);
    final s = trap.size;
    for (final side in [-1, 1]) {
      canvas.save();
      canvas.rotate(side * gape);
      // A cupped lobe: green outside, red inside, with soft bristles.
      final lobe = Path()..moveTo(0, 0);
      for (var k = 0; k <= 16; k++) {
        final t = k / 16 * pi;
        lobe.lineTo(s * .5 * (1 - cos(t)), side * s * .34 * sin(t));
      }
      lobe.close();
      look.solid(canvas, lobe, green, lift: 3);
      final inner = Path()..moveTo(s * .08, 0);
      for (var k = 0; k <= 16; k++) {
        final t = k / 16 * pi;
        inner.lineTo(s * .08 + s * .42 * (1 - cos(t)), side * s * .2 * sin(t));
      }
      inner.close();
      canvas.drawPath(inner, Paint()..color = const Color(0xFFE0566B));
      final bristle = stroke(1.6, shade(green, .25));
      for (var k = 1; k < 10; k++) {
        final x = s * .1 + k * s * .09;
        canvas.drawLine(
          Offset(x, 0),
          Offset(x + s * .06, -side * s * .12),
          bristle,
        );
      }
      canvas.restore();
    }
    canvas.restore();
  }
}
