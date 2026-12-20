import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import 'toy_state.dart';

class Umbrella extends StatefulWidget {
  const Umbrella({super.key});

  @override
  State<Umbrella> createState() => _UmbrellaState();
}

class _Drop {
  _Drop(this.at, this.speed);

  Offset at;
  Offset speed;

  /// Where it sits on the canopy, as a turn round it, or null while it falls.
  double? on;

  /// Once thrown or dripped off, it doesn't land again.
  bool shed = false;
}

/// Pop it open in the rain, then spin it to fling the drops off.
class _UmbrellaState extends ToyState<Umbrella> {
  static const _panels = 8;

  /// Open from 0 to 1.
  double _open = 0;
  bool _wantOpen = false;
  double _spin = 0;
  double _spinSpeed = 0;
  double _rain = 0;
  final _drops = <_Drop>[];
  final _fingers = <int, double>{};
  double _since = 0;

  Offset _top = Offset.zero;
  double _reach = 150;

  @override
  String get semanticLabel =>
      'Tap to open it in the rain. Swipe across it to spin the drops off.';

  @override
  void layout() {
    _reach = min(size.width * .42, size.height * .36);
    _top = Offset(size.width / 2, size.height * .3);
    _drops.clear();
  }

  double get _wide => _reach * (.14 + .86 * _open);
  double get _tall => _reach * (.62 + .9 * (1 - _open));
  double get _rim => _top.dy + _tall * (.55 + .2 * _open);

  @override
  void down(int pointer, Offset at) {
    _fingers[pointer] = 0;
    _rain = max(_rain, 7);
    wake();
    feel.play(Sfx.tick, buzz: Buzz.light);
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    final moved = _fingers[pointer];
    if (moved == null) return;
    _fingers[pointer] = moved + delta.distance;
    if (_open > .9) {
      _spinSpeed = (_spinSpeed + delta.dx / _reach * 9).clamp(-14, 14);
    }
    wake();
  }

  @override
  void up(int pointer) {
    final moved = _fingers.remove(pointer);
    if (moved != null && moved < 14) {
      _wantOpen = !_wantOpen;
      if (_wantOpen) {
        feel.play(Sfx.zip, buzz: Buzz.medium, pitch: .7);
      } else {
        feel.play(Sfx.rub, buzz: Buzz.medium, pitch: .8);
      }
    }
    wake();
  }

  @override
  bool step(double dt) {
    var moving = false;
    final aim = _wantOpen ? 1.0 : 0.0;
    if (_open != aim) {
      final before = _open;
      _open = _wantOpen ? min(1, _open + dt * 4) : max(0, _open - dt * 2.5);
      if (before < 1 && _open == 1) {
        feel.play(Sfx.boing, buzz: Buzz.heavy, pitch: .9);
        feel.play(Sfx.thud, buzz: Buzz.none, pitch: 1.4, volume: .5);
      }
      if (_open == 0) feel.play(Sfx.click, buzz: Buzz.medium);
      moving = true;
    }
    if (_spinSpeed.abs() > .02) {
      _spin += _spinSpeed * dt;
      _spinSpeed *= exp(-settle(1.2) * dt);
      moving = true;
    } else {
      _spinSpeed = 0;
    }
    if (_rain > 0) {
      _rain -= dt;
      _since += dt;
      // A shower that comes and goes.
      final every = calm ? .07 : .035;
      while (_since > every) {
        _since -= every;
        _drops.add(
          _Drop(
            Offset(random.nextDouble() * size.width, -10),
            Offset(-30, size.height * (1 + random.nextDouble() * .3)),
          ),
        );
      }
      moving = true;
    }
    return _fall(dt) || moving;
  }

  /// Moves the rain on. Returns whether any of it still moves.
  bool _fall(double dt) {
    var landed = 0;
    var moving = false;
    for (final drop in _drops) {
      final on = drop.on;
      if (on != null) {
        // Sitting drops ride round, and fly off if it spins fast enough.
        drop.on = on + _spinSpeed * dt;
        final slide = _open < .9 ? 2.4 : .25;
        final was = drop.at;
        drop.at = _onCanopy(drop.on!, drop.at.dy, dt * slide);
        if ((drop.at - was).distance > .05) moving = true;
        if (_spinSpeed.abs() > 3 || _open < .9 || drop.at.dy >= _rim - 1) {
          final out = sin(drop.on!).sign;
          drop
            ..on = null
            ..shed = true
            ..speed = Offset(
              out * (_spinSpeed.abs() * _wide * .35 + 30),
              _open < .9 ? 30 : -_spinSpeed.abs() * 12,
            );
          if (_spinSpeed.abs() > 3) {
            feel.play(Sfx.splash, buzz: Buzz.tick, volume: .25, pitch: 1.5);
          }
        }
        continue;
      }
      moving = true;
      drop
        ..speed += Offset(0, size.height * 1.6 * dt)
        ..at += drop.speed * dt;
      final from = drop.at.dx - _top.dx;
      if (!drop.shed && from.abs() < _wide && drop.speed.dy > 0) {
        final surface = _surface(from);
        if (drop.at.dy >= surface && drop.at.dy < surface + 40) {
          landed++;
          final across = (from / _wide).clamp(-.999, .999);
          drop
            ..on = asin(across)
            ..at = Offset(drop.at.dx, surface);
        }
      }
    }
    if (landed > 0) {
      feel.play(
        Sfx.bead,
        buzz: Buzz.tick,
        volume: min(.4, .12 + landed * .06),
        pitch: _open > .5 ? .8 + random.nextDouble() * .2 : 1.3,
      );
    }
    _drops.removeWhere((drop) => drop.at.dy > size.height + 20);
    // Only so many can sit on top.
    final sitting = _drops.where((drop) => drop.on != null).toList();
    for (var i = 0; i < sitting.length - 40; i++) {
      sitting[i]
        ..on = null
        ..shed = true;
    }
    return moving;
  }

  /// The height of the canopy [from] the middle.
  double _surface(double from) {
    final x = (from / _wide).clamp(-1.0, 1.0);
    return _top.dy + (_rim - _top.dy) * (1 - sqrt(1 - x * x) * .9);
  }

  /// A sitting drop at [turn] round, sliding down toward the edge.
  Offset _onCanopy(double turn, double y, double slide) {
    final x = _top.dx + sin(turn) * _wide * .9;
    final surface = _surface(x - _top.dx);
    return Offset(x, max(surface, y + slide * 40));
  }

  @override
  void draw(Canvas canvas) {
    final handle = _top.translate(0, _reach * 1.75);
    canvas.drawLine(
      _top,
      handle,
      stroke(_reach * .045, const Color(0xFF6E5A4A)),
    );
    canvas.drawArc(
      Rect.fromCircle(
        center: handle.translate(-_reach * .12, 0),
        radius: _reach * .12,
      ),
      0,
      pi,
      false,
      stroke(_reach * .07, look.color(4)),
    );
    _drawCanopy(canvas);
    for (final drop in _drops) {
      final sitting = drop.on != null;
      final dropColor = look.dark
          ? const Color(0xCCBFD8FF)
          : const Color(0xCC5C8FD6);
      if (sitting) {
        canvas.drawCircle(drop.at, 3.4, Paint()..color = dropColor);
        canvas.drawCircle(
          drop.at.translate(-1, -1),
          1.2,
          Paint()..color = Colors.white.withValues(alpha: .8),
        );
      } else {
        final tail = drop.speed / max(1, drop.speed.distance) * 9;
        canvas.drawLine(drop.at - tail, drop.at, stroke(2.2, dropColor));
      }
    }
  }

  void _drawCanopy(Canvas canvas) {
    final rim = _rim;
    final wide = _wide;
    // The lower edge scallops between the rib tips.
    final tips = <double>[];
    for (var k = 0; k < _panels; k++) {
      final turn = wrapAngle(_spin + k * 2 * pi / _panels);
      if (cos(turn) > 0) tips.add(sin(turn));
    }
    tips
      ..add(1)
      ..add(-1)
      ..sort();
    final canopy = Path()
      ..moveTo(_top.dx - wide, rim)
      ..addPolygon([
        for (var i = 0; i <= 24; i++)
          Offset(
            _top.dx + (-1 + i / 12) * wide,
            _surface((-1 + i / 12) * wide),
          ),
      ], false);
    for (var i = tips.length - 1; i > 0; i--) {
      final a = _top.dx + tips[i] * wide, b = _top.dx + tips[i - 1] * wide;
      canopy
        ..lineTo(a, rim)
        ..quadraticBezierTo((a + b) / 2, rim - _reach * .07 * _open, b, rim);
    }
    canopy.close();
    look.solid(canvas, canopy, look.color(0), lift: 8);
    canvas.save();
    canvas.clipPath(canopy);
    // Every other panel is a second color, turning with the spin.
    for (var k = 0; k < _panels; k += 2) {
      final a = wrapAngle(_spin + k * 2 * pi / _panels);
      final b = a + 2 * pi / _panels;
      if (cos(a) < -.2 && cos(b) < -.2) continue;
      final from = _top.dx + sin(a.clamp(-pi / 2, pi / 2)) * wide;
      final to = _top.dx + sin(b.clamp(-pi / 2, pi / 2)) * wide;
      final panel = Path()
        ..moveTo(_top.dx, _top.dy - 4)
        ..lineTo(from, rim + 4)
        ..lineTo(to, rim + 4)
        ..close();
      canvas.drawPath(
        panel,
        Paint()..color = look.color(2).withValues(alpha: .9),
      );
    }
    // Ribs.
    for (var k = 0; k < _panels; k++) {
      final turn = wrapAngle(_spin + k * 2 * pi / _panels);
      if (cos(turn) < 0) continue;
      canvas.drawLine(
        _top,
        Offset(_top.dx + sin(turn) * wide, rim),
        stroke(1.6, Colors.black.withValues(alpha: .18)),
      );
    }
    canvas.restore();
    look.circle(
      canvas,
      _top.translate(0, -3),
      _reach * .04,
      const Color(0xFF6E5A4A),
      lift: 1,
    );
  }
}
