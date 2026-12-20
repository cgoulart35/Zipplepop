import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import 'toy_state.dart';

class PingPong extends StatefulWidget {
  const PingPong({super.key});

  @override
  State<PingPong> createState() => _PingPongState();
}

/// A rally that can't be lost. The far paddle plays by itself, unless a second
/// finger takes it.
class _PingPongState extends ToyState<PingPong> {
  /// The table runs along the longer side of the screen. Everything below is in
  /// its own terms: along (0 is the far end) and across.
  bool _tall = true;
  Rect _table = Rect.zero;
  double _long = 600;
  double _wide = 300;
  double _ball = 12;
  double _reach = 50;

  /// Across position of each paddle: the far one, then the near one.
  final _paddles = [0.0, 0.0];
  final _swing = [0.0, 0.0];
  final _bump = [0.0, 0.0];

  /// Which paddle each finger moves, and where to.
  final _fingers = <int, ({int side, double to})>{};

  bool _resting = true;

  /// 1 toward the near end, -1 toward the far one.
  int _way = -1;
  double _across = 0;
  double _drift = 0;
  double _flown = 0;
  double _trip = 1;
  bool _bounced = false;
  int _rally = 0;

  /// Part of the trip after which it bounces on the table.
  static const _bounceAt = .68;

  @override
  String get semanticLabel =>
      'Tap to serve, then hold and slide your paddle. You can\'t lose.';

  @override
  void layout() {
    _tall = size.height >= size.width;
    final room = (Offset.zero & size).deflate(size.shortestSide * .05);
    final thin = min(room.shortestSide, room.longestSide * .66);
    _table = Rect.fromCenter(
      center: room.center,
      width: _tall ? thin : room.width,
      height: _tall ? room.height : thin,
    );
    _long = _table.longestSide;
    _wide = _table.shortestSide;
    _ball = (_wide * .034).clamp(9.0, 22.0);
    _reach = _wide * .15;
    _paddles.fillRange(0, 2, _wide / 2);
    _across = _wide / 2;
    _resting = true;
    _fingers.clear();
  }

  double _end(int side) => _long * (side == 0 ? .07 : .88);

  Offset _place(double along, double across) =>
      _table.topLeft + (_tall ? Offset(across, along) : Offset(along, across));

  @override
  void down(int pointer, Offset at) {
    final along = _tall ? at.dy - _table.top : at.dx - _table.left;
    final side = along < _long * .4 ? 0 : 1;
    _fingers[pointer] = (side: side, to: _slot(at));
    if (_resting) {
      _resting = false;
      _rally = 0;
      _strike(1);
    } else {
      feel.play(Sfx.tick, buzz: Buzz.light);
    }
    wake();
  }

  double _slot(Offset at) => (_tall ? at.dx - _table.left : at.dy - _table.top)
      .clamp(_reach, _wide - _reach);

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    final finger = _fingers[pointer];
    if (finger == null) return;
    _fingers[pointer] = (side: finger.side, to: _slot(at));
    wake();
  }

  @override
  void up(int pointer) => _fingers.remove(pointer);

  bool _held(int side) => _fingers.values.any((finger) => finger.side == side);

  /// Sends the ball back from [side]. Off-center hits and a moving paddle angle
  /// it, but it always lands on the table.
  void _strike(int side, {bool missed = false}) {
    _way = side == 1 ? -1 : 1;
    _flown = 0;
    _bounced = false;
    _rally = missed ? 0 : _rally + 1;
    _trip = max(.6, .95 - _rally * .012) + (missed ? .35 : 0);
    if (calm) _trip += .3;
    final off = (_across - _paddles[side]) / _reach;
    final aim = missed
        ? _wide / 2
        : _across + off * _wide * .3 + _swing[side] * .16;
    final lands = (aim + (random.nextDouble() - .5) * _wide * .16).clamp(
      _wide * .1,
      _wide * .9,
    );
    _drift = (lands - _across) / _trip;
    if (missed) {
      // The end of the table is padded, so it just comes back.
      feel.play(Sfx.thud, buzz: Buzz.light, pitch: 1.3, volume: .35);
      return;
    }
    _bump[side] = 1;
    feel.play(
      Sfx.clack,
      buzz: side == 1 ? Buzz.heavy : Buzz.medium,
      pitch: side == 1 ? 1.35 : 1.15,
      volume: side == 1 ? 1 : .7,
    );
  }

  @override
  bool step(double dt) {
    for (var side = 0; side < 2; side++) {
      var to = _paddles[side];
      for (final finger in _fingers.values) {
        if (finger.side == side) to = finger.to;
      }
      final coming = !_resting && (_way > 0) == (side == 1);
      var hurry = 26.0;
      if (!_held(side) && coming) {
        // Nobody is holding this one, so it goes to meet the ball.
        to = (_across + _drift * _trip * (1 - _flown)).clamp(
          _reach,
          _wide - _reach,
        );
        hurry = 7;
      }
      final moved = (to - _paddles[side]) * (1 - exp(-hurry * dt));
      _paddles[side] += moved;
      if (dt > 0) _swing[side] = moved / dt;
      _bump[side] = max(0, _bump[side] - dt * 6);
    }
    if (!_resting) {
      _flown += dt / _trip;
      _across += _drift * dt;
      if (_flown >= _bounceAt && !_bounced) {
        _bounced = true;
        feel.play(Sfx.click, buzz: Buzz.tick, pitch: 1.2, volume: .6);
      }
      if (_flown >= 1) _arrive(_way > 0 ? 1 : 0);
    } else {
      _across += (_paddles[1] - _across) * (1 - exp(-20 * dt));
    }
    return !_resting ||
        _bump.any((bump) => bump > 0) ||
        _swing.any((swing) => swing.abs() > 4);
  }

  void _arrive(int side) {
    if (!_held(side)) {
      if (side == 0) return _strike(0);
      // You let go, so your paddle catches it.
      _resting = true;
      _bump[1] = .6;
      return feel.play(Sfx.click, buzz: Buzz.medium, pitch: .8);
    }
    final missed = (_across - _paddles[side]).abs() > _reach + _ball;
    _strike(side, missed: missed);
  }

  /// How high the ball is, from 0 on the table to 1.
  double get _height {
    if (_resting) return .12;
    if (_flown < _bounceAt) {
      final part = _flown / _bounceAt;
      return (1 - part) * .25 + 4 * part * (1 - part) * .75;
    }
    final part = (_flown - _bounceAt) / (1 - _bounceAt);
    return part * .25 + 4 * part * (1 - part) * .3;
  }

  @override
  void draw(Canvas canvas) {
    look.solid(canvas, pill(_table, 20), look.color(4), lift: 8);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = Colors.white.withValues(alpha: .75);
    canvas.drawRRect(
      RRect.fromRectAndRadius(_table.deflate(9), const Radius.circular(12)),
      line,
    );
    canvas.drawLine(
      _place(9, _wide / 2),
      _place(_long - 9, _wide / 2),
      line..strokeWidth = 1.6,
    );
    look.solid(
      canvas,
      pill(
        Rect.fromPoints(
          _place(_long / 2 - 4, -6),
          _place(_long / 2 + 4, _wide + 6),
        ),
      ),
      look.color(2),
      lift: 4,
    );
    for (var side = 0; side < 2; side++) {
      // It nudges toward the net as it hits.
      final nudge = _bump[side] * _ball * .7 * (side == 0 ? 1 : -1);
      final middle = _place(_end(side) + nudge, _paddles[side]);
      final thick = _wide * .055;
      look.solid(
        canvas,
        pill(
          Rect.fromCenter(
            center: middle,
            width: _tall ? _reach * 2 : thick,
            height: _tall ? thick : _reach * 2,
          ),
        ),
        look.color(side == 0 ? 3 : 0),
      );
    }
    final from = _end(_way > 0 ? 0 : 1), to = _end(_way > 0 ? 1 : 0);
    final gap = _ball + _wide * .03;
    final along = _resting
        ? _end(1) - gap
        : (from + (to - from) * _flown).clamp(_end(0) + gap, _end(1) - gap);
    final at = _place(along, _across);
    final high = _height;
    canvas.drawCircle(
      at + Offset(high * _ball * 1.4, 3 + high * _ball * 2.2),
      _ball * (1 - high * .15),
      Paint()..color = Colors.black.withValues(alpha: .26 - high * .12),
    );
    final radius = _ball * (1 + high * (calm ? .2 : .55));
    canvas.drawCircle(at, radius, Paint()..color = const Color(0xFFFFFBF2));
    canvas.drawCircle(
      at,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = shade(look.color(4), -.5),
    );
  }
}
