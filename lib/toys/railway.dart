import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import 'toy_state.dart';

class Railway extends StatefulWidget {
  const Railway({super.key});

  @override
  State<Railway> createState() => _RailwayState();
}

/// Draw a track and the little train runs along it.
class _RailwayState extends ToyState<Railway> {
  static const _gap = 4.0;
  static const _laps = 3;

  List<Offset> _track = [];
  final _drawing = <Offset>[];
  int? _finger;
  bool _loop = false;
  double _laid = 0;

  /// The engine's place along the track, its speed, and where it's heading.
  double _at = 0;
  double _speed = 0;
  int _way = 1;
  bool _running = false;
  double _goal = 0;
  double _clatter = 0;
  final _puffs = <(Offset, double)>[];
  double _sincePuff = 0;

  double _car = 40;

  @override
  String get semanticLabel =>
      'Draw a track with your finger. Tap the train to send it off.';

  @override
  void layout() {
    _car = size.shortestSide * .09;
    if (_track.isEmpty) _sample();
  }

  /// The first track is an oval, so there's something to play with.
  void _sample() {
    final c = size.center(Offset.zero);
    final rx = size.width * .36, ry = size.height * .3;
    _track = _even([
      for (var i = 0; i <= 120; i++)
        c + Offset(cos(i * 2 * pi / 120) * rx, sin(i * 2 * pi / 120) * ry),
    ]);
    _loop = true;
    _at = 0;
  }

  double get _length => (_track.length - 1) * _gap;

  /// Points spaced evenly along [points], so places along it are easy to find.
  List<Offset> _even(List<Offset> points) {
    final out = [points.first];
    var carry = 0.0;
    for (var i = 1; i < points.length; i++) {
      var a = points[i - 1];
      final b = points[i];
      var left = (b - a).distance;
      while (carry + left >= _gap) {
        final t = (_gap - carry) / left;
        a = Offset.lerp(a, b, t)!;
        out.add(a);
        left = (b - a).distance;
        carry = 0;
      }
      carry += left;
    }
    return out;
  }

  /// Softens corners so the train can take them.
  List<Offset> _smooth(List<Offset> points) {
    var out = points;
    for (var pass = 0; pass < 3; pass++) {
      final next = [out.first];
      for (var i = 0; i < out.length - 1; i++) {
        next
          ..add(Offset.lerp(out[i], out[i + 1], .25)!)
          ..add(Offset.lerp(out[i], out[i + 1], .75)!);
      }
      next.add(out.last);
      out = next;
    }
    return out;
  }

  (Offset, double) _place(double along) {
    if (_track.length < 2) return (Offset.zero, 0);
    var d = along;
    if (_loop) {
      d %= _length;
      if (d < 0) d += _length;
    } else {
      d = d.clamp(0, _length);
    }
    final i = min((d / _gap).floor(), _track.length - 2);
    final t = d / _gap - i;
    final a = _track[i], b = _track[i + 1];
    return (Offset.lerp(a, b, t)!, (b - a).direction);
  }

  bool _onTrain(Offset at) {
    for (var k = 0; k < 3; k++) {
      final (p, _) = _place(_at - _way * k * _car * 1.15);
      if ((p - at).distance < _car * .8) return true;
    }
    return false;
  }

  @override
  void down(int pointer, Offset at) {
    if (_finger != null) return;
    if (_track.length > 1 && _onTrain(at)) {
      _go();
      return;
    }
    _finger = pointer;
    _drawing
      ..clear()
      ..add(at);
    _laid = 0;
    feel.play(Sfx.click, buzz: Buzz.light);
    wake();
  }

  void _go() {
    if (_running) {
      _way = -_way;
    } else if (!_loop &&
        (_at >= _length - 1 && _way > 0 || _at <= 1 && _way < 0)) {
      _way = -_way;
    }
    _running = true;
    _goal = _loop ? _at + _way * _length * _laps : (_way > 0 ? _length : 0);
    feel.play(Sfx.note, buzz: Buzz.medium, pitch: 1.5, volume: .55);
    feel.play(Sfx.boing, buzz: Buzz.none, pitch: 1.6, volume: .25);
    wake();
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    if (pointer != _finger) return;
    if ((at - _drawing.last).distance < 5) return;
    _laid += (at - _drawing.last).distance;
    _drawing.add(at);
    // A sleeper laid down every so often.
    if (_laid > 22) {
      _laid = 0;
      feel.play(
        Sfx.click,
        buzz: Buzz.tick,
        volume: .35,
        pitch: .9 + random.nextDouble() * .2,
      );
    }
    wake();
  }

  @override
  void up(int pointer) {
    if (pointer != _finger) return;
    _finger = null;
    var long = 0.0;
    for (var i = 1; i < _drawing.length; i++) {
      long += (_drawing[i] - _drawing[i - 1]).distance;
    }
    if (long < _car * 4) {
      _drawing.clear();
      return wake();
    }
    _loop = (_drawing.first - _drawing.last).distance < _car * 1.4;
    final points = _loop ? [..._drawing, _drawing.first] : _drawing;
    _track = _even(_smooth(points));
    _drawing.clear();
    _speed = 0;
    _way = 1;
    _running = false;
    _at = _loop ? 0 : _car * 2.4;
    feel.play(Sfx.clack, buzz: Buzz.medium, pitch: .9);
    _go();
  }

  @override
  bool step(double dt) {
    var moving = _drawing.isNotEmpty;
    if (_running) {
      final left = (_goal - _at) * _way;
      final top = size.shortestSide * (calm ? .3 : .45);
      // Pulls away gently, and slows down for the stop.
      final want = left <= 0 ? 0.0 : min(top, sqrt(2 * top * .8 * left) + 8);
      _speed += (want - _speed) * (1 - exp(-3 * dt));
      final step = min(_speed * dt, max(0.0, left));
      _at += step * _way;
      _clatter += step;
      if (_clatter > _car * 1.3) {
        _clatter = 0;
        feel.play(
          Sfx.clack,
          buzz: Buzz.tick,
          volume: .28,
          pitch: 1.2 + random.nextDouble() * .15,
        );
      }
      _sincePuff += dt;
      if (_sincePuff > (calm ? .5 : .25) && _speed > 20) {
        _sincePuff = 0;
        final (p, angle) = _place(_at);
        _puffs.add((
          p +
              Offset.fromDirection(angle, _car * .2 * _way) -
              Offset(0, _car * .4),
          0,
        ));
      }
      if (left <= .5 && _speed < 6) {
        _running = false;
        _speed = 0;
        if (_loop) _at %= _length;
        feel.play(Sfx.chime, buzz: Buzz.medium, volume: .6);
      }
      moving = true;
    }
    for (var i = _puffs.length - 1; i >= 0; i--) {
      final (p, age) = _puffs[i];
      if (age + dt > 1.6) {
        _puffs.removeAt(i);
      } else {
        _puffs[i] = (p + Offset(4 * dt, -20 * dt), age + dt);
      }
    }
    return moving || _puffs.isNotEmpty;
  }

  @override
  void draw(Canvas canvas) {
    _drawTrack(canvas, _track);
    if (_drawing.length > 1) {
      canvas.drawPath(
        Path()..addPolygon(_drawing, false),
        stroke(_car * .5, look.ink.withValues(alpha: .15)),
      );
    }
    if (_track.length > 1) _drawTrain(canvas);
    for (final (p, age) in _puffs) {
      canvas.drawCircle(
        p,
        _car * (.16 + age * .2),
        Paint()..color = Colors.white.withValues(alpha: .55 * (1 - age / 1.6)),
      );
    }
  }

  void _drawTrack(Canvas canvas, List<Offset> track) {
    if (track.length < 2) return;
    final wide = _car * .32;
    final wood = look.dark ? const Color(0xFF8A6A50) : const Color(0xFFB58A62);
    for (var i = 0; i < track.length - 1; i += 4) {
      final p = track[i];
      final side = Offset.fromDirection(
        (track[i + 1] - p).direction + pi / 2,
        wide * 1.5,
      );
      canvas.drawLine(p - side, p + side, stroke(_car * .12, wood));
    }
    for (final s in [-1, 1]) {
      final rail = <Offset>[];
      for (var i = 0; i < track.length; i++) {
        final next = track[min(i + 1, track.length - 1)],
            prev = track[max(i - 1, 0)];
        rail.add(
          track[i] +
              Offset.fromDirection((next - prev).direction + pi / 2, wide * s),
        );
      }
      canvas.drawPath(
        Path()..addPolygon(rail, false),
        stroke(3, const Color(0xFF8E97A6)),
      );
    }
  }

  void _drawTrain(Canvas canvas) {
    for (var k = 2; k >= 0; k--) {
      final (p, angle) = _place(_at - _way * k * _car * 1.15);
      canvas.save();
      canvas.translate(p.dx, p.dy);
      canvas.rotate(angle);
      final body = Rect.fromCenter(
        center: Offset.zero,
        width: _car,
        height: _car * .62,
      );
      final color = k == 0 ? look.color(0) : look.color(k == 1 ? 4 : 2);
      look.solid(canvas, pill(body, _car * .14), color, lift: 5);
      if (k == 0) {
        // The engine: a boiler with a chimney at the front.
        final front = _car * .28 * _way;
        look.circle(
          canvas,
          Offset(front, 0),
          _car * .15,
          const Color(0xFF3B3346),
          lift: 2,
        );
        look.solid(
          canvas,
          pill(
            Rect.fromCenter(
              center: Offset(-front * .9, 0),
              width: _car * .36,
              height: _car * .5,
            ),
            _car * .08,
          ),
          shade(color, -.2),
          lift: 3,
        );
      } else {
        for (final x in [-.22, .22]) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(
                center: Offset(x * _car, 0),
                width: _car * .26,
                height: _car * .3,
              ),
              Radius.circular(_car * .05),
            ),
            Paint()..color = Colors.white.withValues(alpha: .7),
          );
        }
      }
      canvas.restore();
    }
  }
}
