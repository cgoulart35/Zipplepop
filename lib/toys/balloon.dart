import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import 'toy_state.dart';

class Balloon extends StatefulWidget {
  const Balloon({super.key});

  @override
  State<Balloon> createState() => _BalloonState();
}

enum _Air { tied, flying, returning }

/// Hold to blow it up, let go and it whizzes about. It never bursts.
class _BalloonState extends ToyState<Balloon> {
  final _fingers = <int>{};
  var _state = _Air.tied;

  /// How full it is, from 0 to 1.
  double _air = .12;
  double _puff = 0;
  double _pump = 0;
  Offset _at = Offset.zero;
  double _heading = -pi / 2;
  double _time = 0;
  double _whizz = 0;
  bool _touching = false;
  Offset _landed = Offset.zero;
  double _landedHeading = 0;
  double _jiggle = 0;
  double _jiggleSpeed = 0;
  int _color = 0;
  double _unit = 120;

  @override
  String get semanticLabel =>
      'Hold to blow up the balloon, then let go. It never bursts.';

  Offset get _nozzle => Offset(size.width / 2, size.height * .8);
  double get _wide => _unit * (.28 + .72 * sqrt(_air));

  @override
  void layout() {
    _unit = min(size.width * .4, size.height * .27);
    _fingers.clear();
    _tie();
  }

  void _tie() {
    _state = _Air.tied;
    _air = .12;
    _at = _nozzle;
    _heading = -pi / 2;
  }

  @override
  void down(int pointer, Offset at) {
    _fingers.add(pointer);
    _jiggleSpeed += 3;
    feel.play(Sfx.click, buzz: Buzz.medium, pitch: .9);
    wake();
  }

  @override
  void up(int pointer) {
    _fingers.remove(pointer);
    if (_fingers.isNotEmpty || _state != _Air.tied) return;
    if (_air > .2) {
      _state = _Air.flying;
      _time = random.nextDouble() * 10;
      _heading = -pi / 2 + (random.nextDouble() - .5) * .7;
      feel.play(Sfx.splash, buzz: Buzz.heavy, pitch: 1.4, volume: .6);
    }
    wake();
  }

  @override
  bool step(double dt) {
    _jiggleSpeed += -_jiggle * 220 * dt;
    _jiggleSpeed *= exp(-settle(5) * dt);
    _jiggle += _jiggleSpeed * dt;
    if (_jiggle.abs() < .003 && _jiggleSpeed.abs() < .04) {
      _jiggle = _jiggleSpeed = 0;
    }
    switch (_state) {
      case _Air.tied:
        final holding = _fingers.isNotEmpty;
        final full = _air >= 1;
        if (holding && !full) {
          _air = min(1, _air + dt * .36);
          _pump += dt * 9;
          _puff += dt;
          if (_puff > .11) {
            _puff = 0;
            _jiggleSpeed += .5;
            // It gets squeakier as it fills.
            feel.play(
              Sfx.squeak,
              buzz: _air > .7 ? Buzz.medium : Buzz.light,
              pitch: .65 + _air * .8,
              volume: .75,
            );
          }
          if (_air >= 1) {
            _jiggleSpeed += 4;
            feel.play(Sfx.clink, buzz: Buzz.heavy);
          }
        }
        return (holding && _air < 1) || _jiggle != 0 || _jiggleSpeed != 0;
      case _Air.flying:
        _time += dt;
        _air -= dt * (calm ? .3 : .36);
        // Loops and wiggles, never quite the same way twice.
        final turn =
            sin(_time * 5.1) * 4 + sin(_time * 2.3) * 3.4 + sin(_time * 9) * 2;
        _heading += turn * (calm ? .5 : 1) * dt;
        final fast = _unit * (calm ? 2.2 : 4.6) * (.6 + max(0, _air));
        _at += Offset.fromDirection(_heading, fast * dt);
        _keepIn(dt);
        _whizz += dt;
        if (_whizz > .045) {
          _whizz = 0;
          feel.play(
            Sfx.rub,
            buzz: Buzz.light,
            pitch: 1 + max(0, _air) * 1.4,
            volume: .8,
          );
        }
        if (_air <= .03) {
          _air = .03;
          _state = _Air.returning;
          _time = 0;
          _landed = _at;
          _landedHeading = _heading;
        }
      case _Air.returning:
        _time += dt;
        final t = Curves.easeInOut.transform((_time / .9).clamp(0, 1));
        final drift = calm ? 0.0 : sin(_time * 9) * _unit * .3 * (1 - t);
        _at = Offset.lerp(_landed, _nozzle, t)!.translate(drift, 0);
        _heading = _landedHeading + wrapAngle(-pi / 2 - _landedHeading) * t;
        if (_time >= .9) {
          _color++;
          _tie();
          _jiggleSpeed = 2;
          feel.play(Sfx.pop, buzz: Buzz.medium, pitch: 1.3, volume: .6);
        }
    }
    return true;
  }

  void _keepIn(double dt) {
    // Its middle is ahead of its mouth, which is what's steered.
    final body = _at + Offset.fromDirection(_heading, _wide);
    final edge = min(_wide * 1.05, size.shortestSide * .48);
    final room = (Offset.zero & size).deflate(edge);
    if (room.contains(body)) {
      _touching = false;
      return;
    }
    final kept = Offset(
      body.dx.clamp(room.left, room.right),
      body.dy.clamp(room.top, room.bottom),
    );
    // It slides along the wall and swerves back toward the middle.
    _at += kept - body;
    final inward = (size.center(Offset.zero) - kept).direction;
    _heading += wrapAngle(inward - _heading) * (1 - exp(-9 * dt));
    if (_touching) return;
    _touching = true;
    _jiggleSpeed += 4;
    feel.play(Sfx.boing, buzz: Buzz.medium, pitch: 1.6, volume: .4);
  }

  @override
  void draw(Canvas canvas) {
    final base = _nozzle;
    final u = _unit;
    // The pump goes up and down while you hold.
    final press = (sin(_pump) * .5 + .5) * u * .16;
    final rod = Rect.fromCenter(
      center: base.translate(u * .62, -u * .08 + press),
      width: u * .08,
      height: u * .6,
    );
    canvas.drawRect(rod, Paint()..color = shade(look.color(4), -.35));
    look.solid(
      canvas,
      pill(
        Rect.fromCenter(center: rod.topCenter, width: u * .44, height: u * .13),
      ),
      look.color(0),
      lift: 3,
    );
    look.solid(
      canvas,
      pill(
        Rect.fromCenter(
          center: base.translate(u * .62, u * .32),
          width: u * .34,
          height: u * .5,
        ),
        u * .08,
      ),
      look.color(4),
    );
    look.solid(
      canvas,
      pill(
        Rect.fromLTRB(
          base.dx - u * .1,
          base.dy + u * .3,
          base.dx + u * .64,
          base.dy + u * .42,
        ),
      ),
      look.color(5),
      lift: 3,
    );
    look.solid(
      canvas,
      pill(
        Rect.fromLTRB(
          base.dx - u * .08,
          base.dy + u * .02,
          base.dx + u * .08,
          base.dy + u * .42,
        ),
      ),
      look.color(5),
      lift: 0,
    );
    _drawBalloon(canvas);
  }

  void _drawBalloon(Canvas canvas) {
    final color = look.color(_color);
    final wide = _wide * (1 + _jiggle * .12);
    final tall = _wide * (1.22 - _jiggle * .12);
    canvas.save();
    canvas.translate(_at.dx, _at.dy);
    canvas.rotate(_heading + pi / 2);
    // Its mouth is at the origin, and it grows upward from there.
    look.solid(
      canvas,
      Path()
        ..moveTo(-_unit * .035, -_unit * .04)
        ..lineTo(-_unit * .1, _unit * .06)
        ..lineTo(_unit * .1, _unit * .06)
        ..lineTo(_unit * .035, -_unit * .04)
        ..close(),
      shade(color, -.15),
      lift: 0,
      light: true,
    );
    look.solid(
      canvas,
      Path()
        ..moveTo(0, 0)
        ..cubicTo(
          -wide * .5,
          -tall * .22,
          -wide,
          -tall * .6,
          -wide,
          -tall * 1.08,
        )
        ..cubicTo(
          -wide,
          -tall * 1.6,
          -wide * .55,
          -tall * 1.95,
          0,
          -tall * 1.95,
        )
        ..cubicTo(
          wide * .55,
          -tall * 1.95,
          wide,
          -tall * 1.6,
          wide,
          -tall * 1.08,
        )
        ..cubicTo(wide, -tall * .6, wide * .5, -tall * .22, 0, 0)
        ..close(),
      color,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(-wide * .45, -tall * 1.42),
        width: wide * .26,
        height: tall * .36,
      ),
      Paint()..color = Colors.white.withValues(alpha: .5),
    );
    canvas.restore();
  }
}
