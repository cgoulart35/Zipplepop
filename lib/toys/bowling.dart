import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import 'toy_state.dart';

class Bowling extends StatefulWidget {
  const Bowling({super.key});

  @override
  State<Bowling> createState() => _BowlingState();
}

class _Pin {
  _Pin(this.home) : at = home;

  final Offset home;
  Offset at;
  Offset speed = Offset.zero;
  bool down = false;

  /// From 0 standing to 1 lying, and which way it lies.
  double fallen = 0;
  double way = 0;
}

enum _Turn { ready, rolling, clearing }

/// Flick the ball at the pins. Once they're all down, new ones appear.
class _BowlingState extends ToyState<Bowling> {
  /// In tenths of the lane's width: across, then along from the far end.
  static const _ballSize = .95;
  static const _pinSize = .5;

  bool _tall = true;
  Rect _lane = Rect.zero;
  double _unit = 30;
  double _length = 20;
  var _pins = <_Pin>[];
  var _turn = _Turn.ready;
  Offset _at = Offset.zero;
  Offset _speed = Offset.zero;
  double _rolled = 0;

  /// Whether this throw has hit a pin yet. The first hit is the strongest.
  bool _crashed = false;
  double _time = 0;
  final _flick = (across: Fling(), along: Fling());

  @override
  String get semanticLabel =>
      'Flick the ball at the pins. Knock them all down for new ones.';

  Offset get _home => Offset(5, _length - (_tall ? 3.6 : 2));

  @override
  void layout() {
    _tall = size.height >= size.width;
    final long = size.longestSide * .96;
    final wide = min(size.shortestSide * .86, long * .56);
    _lane = Rect.fromCenter(
      center: size.center(Offset.zero),
      width: _tall ? wide : long,
      height: _tall ? long : wide,
    );
    _unit = wide / 10;
    _length = long / _unit;
    _rack();
    _at = _home;
    _speed = Offset.zero;
    _turn = _Turn.ready;
  }

  void _rack() => _pins = [
    for (var row = 0; row < 4; row++)
      for (var i = 0; i <= row; i++)
        _Pin(Offset(5 + (i - row / 2) * 2, 6.9 - row * 1.6)),
  ];

  /// Landscape lanes run from left to right.
  Offset _place(Offset at) => _tall
      ? _lane.topLeft + at * _unit
      : _lane.topRight + Offset(-at.dy, at.dx) * _unit;

  @override
  void down(int pointer, Offset at) {
    _flick.across.reset();
    _flick.along.reset();
    feel.play(Sfx.tick, buzz: Buzz.light);
    wake();
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    final moved = _tall ? delta : Offset(delta.dy, -delta.dx);
    _flick.across.add(moved.dx / _unit, time);
    _flick.along.add(moved.dy / _unit, time);
  }

  @override
  void up(int pointer) {
    final flick = Offset(_flick.across.velocity, _flick.along.velocity);
    _flick.across.reset();
    _flick.along.reset();
    if (_turn != _Turn.ready || flick.dy > -4) return;
    // Fast enough to get there, and never sideways.
    final fast = (-flick.dy).clamp(15.0, 36.0);
    _speed = Offset((flick.dx / -flick.dy).clamp(-.4, .4) * fast, -fast);
    _turn = _Turn.rolling;
    _time = 0;
    _crashed = false;
    feel.play(Sfx.thud, buzz: Buzz.medium, volume: .7);
    wake();
  }

  void _collide(
    Offset gap,
    double reach,
    double share,
    void Function(Offset) pushA,
    void Function(Offset) pushB,
    Offset speedA,
    Offset speedB,
    void Function(Offset, Offset) apply,
  ) {
    if (gap.distance >= reach || gap.distance == 0) return;
    final way = gap / gap.distance;
    pushA(way * -(reach - gap.distance) * share);
    pushB(way * (reach - gap.distance) * (1 - share));
    final relative = speedB - speedA;
    final closing = -(relative.dx * way.dx + relative.dy * way.dy);
    if (closing <= 0) return;
    apply(way * -closing * 1.7 * share, way * closing * 1.7 * (1 - share));
  }

  void _knock(_Pin pin) {
    if (pin.down || pin.speed.distance < .8) return;
    pin
      ..down = true
      ..way = pin.speed.direction;
    feel.play(
      random.nextBool() ? Sfx.clack : Sfx.click,
      buzz: _crashed ? Buzz.medium : Buzz.heavy,
      pitch: 1.1 + random.nextDouble() * .5,
      volume: .85,
    );
    _crashed = true;
    if (_pins.every((pin) => pin.down)) {
      feel.play(Sfx.fanfare, buzz: Buzz.heavy);
    }
  }

  void _physics(double h) {
    _at += _speed * h;
    if (_at.dx < _ballSize || _at.dx > 10 - _ballSize) {
      // The bumpers are always up.
      _at = Offset(_at.dx.clamp(_ballSize, 10 - _ballSize), _at.dy);
      _speed = Offset(-_speed.dx * .8, _speed.dy);
      feel.play(Sfx.thud, buzz: Buzz.light, pitch: 1.5, volume: .3);
    }
    for (final pin in _pins) {
      _collide(
        pin.at - _at,
        _ballSize + _pinSize,
        .14,
        (push) => _at += push,
        (push) => pin.at += push,
        _speed,
        pin.speed,
        (ball, other) {
          _speed += ball;
          pin.speed += other;
        },
      );
      _knock(pin);
    }
    for (var i = 0; i < _pins.length; i++) {
      for (var j = i + 1; j < _pins.length; j++) {
        final a = _pins[i], b = _pins[j];
        if (a.speed == Offset.zero && b.speed == Offset.zero) continue;
        _collide(
          b.at - a.at,
          // Lying pins reach further.
          _pinSize * (2 + (a.down || b.down ? .9 : 0)),
          .5,
          (push) => a.at += push,
          (push) => b.at += push,
          a.speed,
          b.speed,
          (one, two) {
            a.speed += one;
            b.speed += two;
          },
        );
        _knock(a);
        _knock(b);
      }
    }
    for (final pin in _pins) {
      pin.at += pin.speed * h;
      pin.speed *= exp(-2.4 * h);
      if (pin.speed.distance < .3) pin.speed = Offset.zero;
      if (pin.at.dx < .5 || pin.at.dx > 9.5) {
        pin
          ..at = Offset(pin.at.dx.clamp(.5, 9.5), pin.at.dy)
          ..speed = Offset(-pin.speed.dx * .6, pin.speed.dy);
      }
    }
  }

  @override
  bool step(double dt) {
    _time += dt;
    for (final pin in _pins) {
      if (pin.down) pin.fallen = min(1, pin.fallen + dt * 5);
    }
    switch (_turn) {
      case _Turn.ready:
        return false;
      case _Turn.rolling:
        const passes = 6;
        for (var pass = 0; pass < passes; pass++) {
          _physics(dt / passes);
        }
        _rolled -= _speed.dy * dt;
        final gone = _at.dy < -2 || _speed.distance < 2 || _time > 5;
        final still = _pins.every((pin) => pin.speed.distance < 1);
        if (gone && (still || _time > 6)) {
          _turn = _Turn.clearing;
          _time = 0;
        }
      case _Turn.clearing:
        if (_time < 1) break;
        _pins.removeWhere((pin) => pin.down);
        if (_pins.isEmpty) _rack();
        // Slid pins go back to their spots.
        for (final pin in _pins) {
          pin.at = pin.home;
        }
        _at = _home;
        _speed = Offset.zero;
        _turn = _Turn.ready;
        feel.play(Sfx.click, buzz: Buzz.light);
    }
    return true;
  }

  @override
  void draw(Canvas canvas) {
    look.solid(canvas, pill(_lane.inflate(5), 18), look.color(5));
    canvas.drawPath(
      pill(_lane, 13),
      Paint()
        ..color = Color.lerp(
          look.background[1],
          look.color(2),
          look.dark ? .24 : .5,
        )!,
    );
    canvas.save();
    canvas.clipPath(pill(_lane, 13));
    final board = Paint()
      ..strokeWidth = 1.5
      ..color = shade(look.color(2), -.45).withValues(alpha: .3);
    for (var i = 1; i < 10; i++) {
      canvas.drawLine(
        _place(Offset(i.toDouble(), 0)),
        _place(Offset(i.toDouble(), _length)),
        board,
      );
    }
    for (var i = 0; i < 5; i++) {
      canvas.drawCircle(
        _place(Offset(2 + i * 1.5, _length * .62 - (2 - (i - 2).abs()) * .9)),
        _unit * .18,
        Paint()..color = look.color(0),
      );
    }
    final gone = _turn == _Turn.clearing ? (_time / .8).clamp(0.0, 1.0) : 0.0;
    var ball = _at;
    if (_turn == _Turn.clearing) {
      // The next ball rolls up from behind.
      ball = Offset(
        5,
        _length + 2 - (_length + 2 - _home.dy) * Curves.easeOut.transform(gone),
      );
    }
    final things = <(double, void Function())>[
      (_place(ball).dy, () => _drawBall(canvas, _place(ball))),
      for (final pin in _pins)
        (_place(pin.at).dy, () => _drawPin(canvas, pin, pin.down ? gone : 0)),
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    for (final (_, paint) in things) {
      paint();
    }
    canvas.restore();
  }

  void _drawBall(Canvas canvas, Offset at) {
    final radius = _unit * _ballSize;
    look.circle(canvas, at, radius, look.color(0), lift: 4);
    final hole = Paint()..color = Colors.black.withValues(alpha: .5);
    final roll = calm ? 0.0 : _rolled / _ballSize;
    for (final (x, y) in const [(-.22, 0.0), (.22, 0.0), (0.0, .4)]) {
      // They come over the top and go out of sight round the far side.
      final turn = y - roll;
      if (cos(turn) < 0) continue;
      final spot = Offset(x * radius, sin(turn) * radius * .85);
      canvas.drawCircle(
        at + (_tall ? spot : Offset(-spot.dy, spot.dx)),
        radius * .13,
        hole,
      );
    }
  }

  void _drawPin(Canvas canvas, _Pin pin, double gone) {
    if (gone >= 1) return;
    final u = _unit * (1 - gone);
    final at = _place(pin.at);
    canvas.save();
    canvas.translate(at.dx, at.dy);
    // Standing pins point up the screen. Falling ones turn to where they fly.
    final lying = pin.way + pi / 2 + (_tall ? 0 : pi / 2);
    canvas.rotate(wrapAngle(lying) * pin.fallen);
    final shape = Path()
      ..moveTo(-.3 * u, .5 * u)
      ..cubicTo(-.72 * u, -.1 * u, -.5 * u, -.5 * u, -.22 * u, -1 * u)
      ..cubicTo(-.16 * u, -1.2 * u, -.3 * u, -1.3 * u, -.28 * u, -1.55 * u)
      ..cubicTo(-.24 * u, -1.95 * u, .24 * u, -1.95 * u, .28 * u, -1.55 * u)
      ..cubicTo(.3 * u, -1.3 * u, .16 * u, -1.2 * u, .22 * u, -1 * u)
      ..cubicTo(.5 * u, -.5 * u, .72 * u, -.1 * u, .3 * u, .5 * u)
      ..close();
    canvas.drawPath(
      shape.shift(const Offset(2, 3)),
      Paint()..color = Colors.black.withValues(alpha: .22),
    );
    look.solid(canvas, shape, const Color(0xFFF4EFE6), lift: 0, light: true);
    // Keeps pins pale in looks that darken their colors.
    canvas.drawPath(
      shape,
      Paint()..color = const Color(0xFFF4EFE6).withValues(alpha: .5),
    );
    canvas.drawLine(
      Offset(-.2 * u, -1.08 * u),
      Offset(.2 * u, -1.08 * u),
      Paint()
        ..strokeWidth = .16 * u
        ..color = look.color(0),
    );
    canvas.restore();
  }
}
