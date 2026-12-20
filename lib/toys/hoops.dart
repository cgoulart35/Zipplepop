import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import 'toy_state.dart';

class Hoops extends StatefulWidget {
  const Hoops({super.key});

  @override
  State<Hoops> createState() => _HoopsState();
}

/// Flick the ball up into the basket. It helps you aim, and nothing is counted.
class _HoopsState extends ToyState<Hoops> {
  double _radius = 34;
  double _rim = 62;
  double _gravity = 1800;
  Offset _hoop = Offset.zero;
  double _hoopTo = 0;
  Offset _at = Offset.zero;
  Offset _speed = Offset.zero;
  double _turn = 0;
  bool _flying = false;
  bool _scored = false;

  /// How far the net is pushed down, and how fast that's changing.
  double _net = 0;
  double _netSpeed = 0;
  double _shake = 0;
  final _across = Fling();
  final _up = Fling();

  @override
  String get semanticLabel => 'Flick up to throw the ball at the basket.';

  double get _floor => size.height - _radius - min(84, size.height * .1);

  @override
  void layout() {
    _radius = (size.shortestSide * .085).clamp(20.0, 58.0);
    _rim = _radius * 1.75;
    _gravity = size.height * 2.3;
    _hoop = Offset(size.width / 2, size.height * .3);
    _hoopTo = _hoop.dx;
    _at = Offset(size.width / 2, _floor);
    _speed = Offset.zero;
    _flying = false;
  }

  @override
  void down(int pointer, Offset at) {
    _across.reset();
    _up.reset();
    feel.play(Sfx.tick, buzz: Buzz.light);
    wake();
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    _across.add(delta.dx, time);
    _up.add(delta.dy, time);
  }

  @override
  void up(int pointer) {
    final flick = Offset(_across.velocity, _up.velocity);
    _across.reset();
    _up.reset();
    if (_flying || flick.dy > -120) return;
    final climb = _at.dy - _hoop.dy;
    final enough = sqrt(2 * _gravity * (climb + _radius * 2.2));
    // A soft flick falls short. Anything firmer clears the rim.
    final power = -flick.dy / enough;
    final rise = power < .3
        ? enough * (.45 + power)
        : enough * (1 + (power.clamp(.3, 2.0) - .3) * .09);
    var across = (flick.dx / -flick.dy).clamp(-.9, .9) * rise;
    final spare = rise * rise - 2 * _gravity * climb;
    if (spare > 0) {
      final time = (rise + sqrt(spare)) / _gravity;
      final ideal = (_hoop.dx - _at.dx) / time;
      across += (ideal - across) * .72;
    }
    _speed = Offset(across, -rise);
    _flying = true;
    _scored = false;
    feel.play(Sfx.zip, buzz: Buzz.medium);
    wake();
  }

  void _physics(double h) {
    final before = _at;
    _speed += Offset(0, _gravity * h);
    _at += _speed * h;
    if (_at.dx < _radius || _at.dx > size.width - _radius) {
      _at = Offset(_at.dx.clamp(_radius, size.width - _radius), _at.dy);
      _speed = Offset(-_speed.dx * .7, _speed.dy);
      feel.play(Sfx.thud, buzz: Buzz.light, pitch: 1.4, volume: .4);
    }
    // On the way up it's in front of the basket, so only falling counts.
    if (_speed.dy > 0) {
      for (final side in const [-1, 1]) {
        final gap = _at - _hoop.translate(side * _rim, 0);
        if (gap.distance >= _radius || gap.distance == 0) continue;
        final way = gap / gap.distance;
        _at += way * (_radius - gap.distance);
        final closing = -(_speed.dx * way.dx + _speed.dy * way.dy);
        if (closing <= 0) continue;
        _speed += way * closing * 1.5;
        _shake = 1;
        feel.play(
          Sfx.clack,
          buzz: Buzz.medium,
          pitch: 1.2,
          volume: (closing / 700).clamp(.2, 1),
        );
      }
      if (!_scored &&
          before.dy <= _hoop.dy &&
          _at.dy > _hoop.dy &&
          (_at.dx - _hoop.dx).abs() < _rim) {
        _scored = true;
        _netSpeed = 9;
        // The net slows it.
        _speed = Offset(_speed.dx * .25, _speed.dy * .55);
        feel.play(Sfx.chime, buzz: Buzz.heavy);
      }
    }
    if (_at.dy > _floor) {
      _at = Offset(_at.dx, _floor);
      final hit = _speed.dy;
      _speed = Offset(_speed.dx * .86, hit > 130 ? -hit * settleBounce : 0);
      if (hit > 130) {
        feel.play(
          Sfx.thud,
          buzz: hit > 700 ? Buzz.medium : Buzz.light,
          pitch: 1.1,
          volume: (hit / 1200).clamp(.12, 1),
        );
      }
    }
  }

  double get settleBounce => calm ? .4 : .62;

  @override
  bool step(double dt) {
    if (_flying) {
      const passes = 5;
      for (var pass = 0; pass < passes; pass++) {
        _physics(dt / passes);
      }
      _turn += _speed.dx / _radius * dt;
      final resting = _at.dy >= _floor && _speed.dy == 0;
      if (resting) {
        _speed *= exp(-3 * dt);
        if (_speed.dx.abs() < 12) {
          _speed = Offset.zero;
          _flying = false;
          // Somewhere new to aim, once the ball is ready.
          if (_scored) {
            final edge = _rim + _radius;
            _hoopTo = edge + random.nextDouble() * (size.width - 2 * edge);
          }
        }
      }
    }
    final away = _hoopTo - _hoop.dx;
    _hoop = away.abs() < .5
        ? Offset(_hoopTo, _hoop.dy)
        : _hoop.translate(away * (1 - exp(-4 * dt)), 0);
    _netSpeed += -_net * 260 * dt;
    _netSpeed *= exp(-settle(5) * dt);
    _net += _netSpeed * dt;
    if (_net.abs() < .004 && _netSpeed.abs() < .05) _net = _netSpeed = 0;
    _shake = max(0, _shake - dt * 4);
    return _flying || _hoop.dx != _hoopTo || _net != 0 || _shake > 0;
  }

  @override
  void draw(Canvas canvas) {
    final jolt = calm ? 0.0 : sin(_shake * 30) * _shake * 3;
    final hoop = _hoop.translate(0, jolt);
    final board = Rect.fromCenter(
      center: hoop.translate(0, -_rim * .95),
      width: _rim * 3.2,
      height: _rim * 2.1,
    );
    look.solid(canvas, pill(board, 14), look.color(4));
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: hoop.translate(0, -_rim * .75),
          width: _rim * 1.3,
          height: _rim * .9,
        ),
        const Radius.circular(6),
      ),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..color = Colors.white.withValues(alpha: .85),
    );
    final ring = Rect.fromCenter(
      center: hoop,
      width: _rim * 2,
      height: _rim * .5,
    );
    final thick = max(6.0, _radius * .2);
    void half(double from) {
      for (final (color, width) in [
        (shade(look.color(0), -.45), thick + 3),
        (look.color(0), thick),
      ]) {
        canvas.drawArc(
          ring,
          from,
          pi,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeWidth = width
            ..color = color,
        );
      }
    }

    final behind = _speed.dy > 0 && _at.dy > hoop.dy - _radius * 1.5;
    half(pi);
    if (behind) _drawBall(canvas);
    _drawNet(canvas, hoop);
    half(0);
    if (!behind) _drawBall(canvas);
  }

  void _drawNet(Canvas canvas, Offset hoop) {
    final string = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..color = look.ink.withValues(alpha: .55);
    final deep = _rim * (1.35 + _net * .35);
    const strands = 8;
    Offset at(double across, double down) {
      final narrow = 1 - .42 * sin(down * pi / 2) + _net * .1 * down;
      return hoop +
          Offset(
            cos(across * pi) * _rim * narrow,
            sin(across * pi) * _rim * .24 * (1 - down * .4) + deep * down,
          );
    }

    for (var i = 0; i <= strands; i++) {
      for (final lean in const [-1, 1]) {
        final path = Path();
        for (var k = 0; k <= 4; k++) {
          final across = ((i + lean * k * .5) / strands).clamp(0.0, 1.0);
          final spot = at(across, k / 4);
          k == 0
              ? path.moveTo(spot.dx, spot.dy)
              : path.lineTo(spot.dx, spot.dy);
        }
        canvas.drawPath(path, string);
      }
    }
  }

  void _drawBall(Canvas canvas) {
    final high = ((_floor - _at.dy) / size.height).clamp(0.0, 1.0);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(_at.dx, _floor + _radius),
        width: _radius * (1.9 - high),
        height: 9,
      ),
      Paint()..color = Colors.black.withValues(alpha: .22 * (1 - high)),
    );
    look.circle(canvas, _at, _radius, look.color(1), lift: 2);
    canvas.save();
    canvas.clipPath(disc(_at, _radius));
    canvas.translate(_at.dx, _at.dy);
    canvas.rotate(_turn);
    final seam = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = max(2, _radius * .07)
      ..color = shade(look.color(1), -.6);
    final r = _radius;
    canvas.drawLine(Offset(-r, 0), Offset(r, 0), seam);
    canvas.drawLine(Offset(0, -r), Offset(0, r), seam);
    canvas.drawCircle(Offset(-r * 1.25, 0), r * .85, seam);
    canvas.drawCircle(Offset(r * 1.25, 0), r * .85, seam);
    canvas.restore();
  }
}
