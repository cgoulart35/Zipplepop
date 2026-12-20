import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import 'toy_state.dart';

class Pinball extends StatefulWidget {
  const Pinball({super.key});

  @override
  State<Pinball> createState() => _PinballState();
}

/// A small table with two flippers. The ball waits at the bottom until tapped,
/// so it's never lost.
class _PinballState extends ToyState<Pinball> {
  // Everything is measured in tenths of the table's width.
  static const _tall = 17.0;
  static const _ball = .38;
  static const _bumpers = [
    (Offset(2.9, 5.4), 1.0),
    (Offset(7.1, 5.4), 1.0),
    (Offset(5, 8.4), 1.1),
  ];
  static const _pegs = [
    Offset(5, 3),
    Offset(1.5, 9.4),
    Offset(8.5, 9.4),
    Offset(3, 11.6),
    Offset(7, 11.6),
  ];
  static const _walls = [
    (Offset(0, 0), Offset(0, _tall)),
    (Offset(10, 0), Offset(10, _tall)),
    (Offset(0, 0), Offset(10, 0)),
    (Offset(0, 2.6), Offset(2.6, 0)),
    (Offset(10, 2.6), Offset(7.4, 0)),
    (Offset(0, 12.6), Offset(2.5, 14.2)),
    (Offset(10, 12.6), Offset(7.5, 14.2)),
  ];
  static const _hinges = [Offset(2.5, 14.3), Offset(7.5, 14.3)];
  static const _length = 1.95;
  static const _start = Offset(5, 16.3);

  Offset _corner = Offset.zero;
  double _unit = 30;
  Offset _at = _start;
  Offset _speed = Offset.zero;
  bool _waiting = true;
  bool _launching = false;
  double _stuck = 0;

  /// How far each flipper is raised, from 0 to 1, and how fast it's moving.
  final _raised = [0.0, 0.0];
  final _lifting = [0.0, 0.0];
  final _glow = List.filled(3, 0.0);
  final _fingers = <int, int>{};

  @override
  String get semanticLabel =>
      'Tap to launch. Tap left or right to flip. You can\'t lose.';

  @override
  void layout() {
    _unit = min(size.width * .94 / 10, size.height * .97 / _tall);
    _corner = Offset(
      (size.width - _unit * 10) / 2,
      (size.height - _unit * _tall) / 2,
    );
    _fingers.clear();
    _wait();
  }

  void _wait() {
    _at = _start;
    _speed = Offset.zero;
    _waiting = true;
    _launching = false;
  }

  @override
  void down(int pointer, Offset at) {
    _fingers[pointer] = at.dx < size.width / 2 ? 0 : 1;
    if (_waiting) {
      _waiting = false;
      _launching = true;
      _stuck = 0;
      _speed = Offset((random.nextDouble() - .5) * 5, -25);
      feel.play(Sfx.boing, buzz: Buzz.heavy, pitch: 1.2, volume: .8);
    } else {
      feel.play(Sfx.clack, buzz: Buzz.medium, pitch: 1.3);
    }
    wake();
  }

  @override
  void up(int pointer) {
    _fingers.remove(pointer);
    wake();
  }

  /// Where a flipper points. They mirror each other.
  Offset _tip(int side) {
    final angle = .48 - _raised[side] * 1.05;
    return _hinges[side] +
        Offset(cos(angle) * (side == 0 ? 1 : -1), sin(angle)) * _length;
  }

  /// Bounces off the nearest point of a line. Returns how hard it hit.
  double _bounce(
    Offset a,
    Offset b,
    double thick,
    double spring, [
    Offset moving = Offset.zero,
  ]) {
    final line = b - a;
    final part = line == Offset.zero
        ? 0.0
        : (((_at - a).dx * line.dx + (_at - a).dy * line.dy) /
                  line.distanceSquared)
              .clamp(0.0, 1.0);
    final gap = _at - (a + line * part);
    final reach = _ball + thick;
    if (gap.distance >= reach || gap.distance == 0) return 0;
    final way = gap / gap.distance;
    _at += way * (reach - gap.distance);
    final relative = _speed - moving * part;
    final closing = -(relative.dx * way.dx + relative.dy * way.dy);
    if (closing <= 0) return 0;
    _speed += way * closing * (1 + (closing > 1.5 ? spring : 0));
    return closing;
  }

  void _physics(double h) {
    _speed += Offset(0, 21 * h);
    _speed *= exp(-.1 * h);
    if (_speed.distance > 34) _speed *= 34 / _speed.distance;
    _at += _speed * h;
    // It comes up between the flippers, so they let it by.
    if (_launching) {
      if (_at.dy < 12.5) _launching = false;
      return;
    }
    var hit = 0.0;
    for (final (a, b) in _walls) {
      hit = max(hit, _bounce(a, b, .12, .45));
    }
    if (hit > 3) {
      feel.play(
        Sfx.tick,
        buzz: Buzz.light,
        pitch: .8,
        volume: (hit / 16).clamp(.2, 1),
      );
    }
    for (final peg in _pegs) {
      if (_bounce(peg, peg, .2, .6) > 1) {
        feel.play(Sfx.clink, buzz: Buzz.light, pitch: 1.3, volume: .5);
        _speed += Offset((random.nextDouble() - .5) * .8, 0);
      }
    }
    for (var i = 0; i < _bumpers.length; i++) {
      final (middle, radius) = _bumpers[i];
      final gap = _at - middle;
      if (gap.distance > radius + _ball || gap.distance == 0) continue;
      final way = gap / gap.distance;
      _at = middle + way * (radius + _ball);
      final away = _speed.dx * way.dx + _speed.dy * way.dy;
      _speed += way * ((calm ? 8 : 12.5) - away);
      _glow[i] = 1;
      feel.play(Sfx.pop, buzz: Buzz.heavy, pitch: const [1.0, 1.25, .8][i]);
    }
    for (var side = 0; side < 2; side++) {
      final hinge = _hinges[side], tip = _tip(side);
      // The end of a flipper moves fastest.
      final arm = tip - hinge;
      final turn = -_lifting[side] * 1.05 * (side == 0 ? 1 : -1);
      final swing = Offset(-arm.dy, arm.dx) * turn;
      if (_bounce(hinge, tip, .26, .3, swing) > 4) {
        feel.play(Sfx.thud, buzz: Buzz.medium, pitch: 1.5, volume: .5);
      }
    }
  }

  @override
  bool step(double dt) {
    const passes = 8;
    final h = dt / passes;
    for (var pass = 0; pass < passes; pass++) {
      for (var side = 0; side < 2; side++) {
        final to = _fingers.containsValue(side) ? 1.0 : 0.0;
        final before = _raised[side];
        _raised[side] = to > before
            ? min(to, before + h * 17)
            : max(to, before - h * 9);
        _lifting[side] = h > 0 ? (_raised[side] - before) / h : 0;
      }
      if (!_waiting) _physics(h);
    }
    if (!_waiting && _at.dy > _tall + 1) {
      _wait();
      feel.play(Sfx.click, buzz: Buzz.medium, pitch: .8);
    }
    if (!_waiting) {
      // Give it a nudge if it ever balances somewhere.
      _stuck = _speed.distance < .6 && _fingers.isEmpty ? _stuck + dt : 0;
      if (_stuck > .8) {
        _stuck = 0;
        _speed += Offset(random.nextBool() ? 3 : -3, -3);
      }
    }
    for (var i = 0; i < _glow.length; i++) {
      _glow[i] = max(0, _glow[i] - dt * 5);
    }
    return !_waiting ||
        _glow.any((glow) => glow > 0) ||
        _raised.any((raised) => raised > 0 && raised < 1);
  }

  @override
  void draw(Canvas canvas) {
    final table = _corner & Size(_unit * 10, _unit * _tall);
    look.solid(
      canvas,
      pill(table.inflate(min(8, _unit * .3)), _unit),
      look.color(5),
    );
    canvas.drawPath(
      pill(table, _unit * .7),
      Paint()..color = look.background[look.dark ? 0 : 1],
    );
    canvas.save();
    canvas.clipPath(pill(table, _unit * .7));
    canvas.translate(_corner.dx, _corner.dy);
    Offset px(Offset at) => at * _unit;
    for (final corners in const [
      [Offset(0, 0), Offset(2.6, 0), Offset(0, 2.6)],
      [Offset(10, 0), Offset(7.4, 0), Offset(10, 2.6)],
      [Offset(0, 12.6), Offset(2.5, 14.2), Offset(2.5, 18), Offset(0, 18)],
      [Offset(10, 12.6), Offset(7.5, 14.2), Offset(7.5, 18), Offset(10, 18)],
    ]) {
      look.solid(
        canvas,
        Path()..addPolygon([for (final at in corners) px(at)], true),
        look.color(4),
        lift: 2,
      );
    }
    for (final peg in _pegs) {
      look.circle(canvas, px(peg), _unit * .22, look.color(3), lift: 2);
    }
    for (var i = 0; i < _bumpers.length; i++) {
      final (middle, radius) = _bumpers[i];
      final swell = 1 + _glow[i] * (calm ? .04 : .14);
      look.circle(canvas, px(middle), _unit * radius * swell, look.color(i));
      look.circle(
        canvas,
        px(middle),
        _unit * radius * .55 * swell,
        Color.lerp(look.color(i), Colors.white, .4 + _glow[i] * .5)!,
        lift: 0,
      );
    }
    for (var side = 0; side < 2; side++) {
      final arm = _tip(side) - _hinges[side];
      canvas.save();
      canvas.translate(_hinges[side].dx * _unit, _hinges[side].dy * _unit);
      canvas.rotate(arm.direction);
      look.solid(
        canvas,
        pill(
          Rect.fromLTRB(
            -_unit * .3,
            -_unit * .3,
            _unit * (_length + .26),
            _unit * .3,
          ),
        ),
        look.color(0),
        lift: 3,
      );
      canvas.restore();
    }
    steelBall(canvas, px(_at), _unit * _ball);
    canvas.restore();
  }
}
