import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import '../core/motion.dart';
import 'toy_state.dart';

class MarbleRun extends StatefulWidget {
  const MarbleRun({super.key});

  @override
  State<MarbleRun> createState() => _MarbleRunState();
}

class _Runner {
  _Runner(this.color);

  final int color;

  /// Distance along the track, or null while waiting at the top.
  double? along;
  double speed = 0;

  /// How far up the lift it is, from 0 to 1, or null when not riding it.
  double? lift;
}

/// A zigzag track. Marbles roll down by gravity, then ride a lift back up.
class _MarbleRunState extends ToyState<MarbleRun> {
  static const _spacing = 4.0;

  final _marbles = [for (var i = 0; i < 5; i++) _Runner(i)];
  Path _track = Path();
  var _points = <Offset>[];
  var _ways = <Offset>[];
  double _radius = 14;
  double _bump = 60;
  double _liftX = 0;
  double _sensor = 0;
  double _wokenAt = 0;
  final _fingers = <int, double>{};
  double _lean = 0;
  double _still = 0;

  double get _length => (_points.length - 1) * _spacing;

  @override
  String get semanticLabel =>
      'Tap to let a marble go. Tilt to speed it up or hold it back.';

  @override
  Motion createMotion() => Motion(
    onGravity: (g) {
      _sensor = (-g.x / 9.8).clamp(-.8, .8);
      if ((_sensor - _wokenAt).abs() > .06) {
        _wokenAt = _sensor;
        _still = 0;
        wake();
      }
    },
  );

  @override
  void layout() {
    _radius = (size.shortestSide * .038).clamp(12.0, 24.0);
    final left = _radius * 3.2;
    final right = size.width - _radius * 5.4;
    _liftX = size.width - _radius * 1.9;
    final top = _radius * 4.4;
    final bottom = size.height - _radius * 2.4;
    final rows = max(3, ((bottom - top) / (_radius * 6.4)).round());
    final gap = (bottom - top) / rows;
    final drop = gap * .42;
    final path = Path()..moveTo(left, top);
    for (var row = 0; row < rows; row++) {
      final rightward = row.isEven;
      final x = rightward ? right : left;
      final y = top + row * gap + drop;
      path.lineTo(x, y);
      if (row == rows - 1) {
        // The last stretch always ends under the lift.
        if (!rightward) {
          final out = min(gap * .6, _radius * 3);
          path.quadraticBezierTo(x - _radius * 1.6, y + out / 2, x, y + out);
          path.lineTo(_liftX, bottom + _radius * .6);
        } else {
          path.lineTo(_liftX, y + _radius * .5);
        }
        break;
      }
      final bulge = (rightward ? 1 : -1) * _radius * 2;
      path.cubicTo(
        x + bulge,
        y + (gap - drop) * .15,
        x + bulge,
        y + (gap - drop) * .85,
        x,
        y + gap - drop,
      );
    }
    _track = path;
    final line = path.computeMetrics().first;
    _points = [];
    _ways = [];
    for (var at = 0.0; at < line.length; at += _spacing) {
      final tangent = line.getTangentForOffset(at)!;
      _points.add(tangent.position);
      _ways.add(tangent.vector);
    }
    _bump = _radius * 3.4;
    for (final marble in _marbles) {
      marble
        ..along = null
        ..lift = null
        ..speed = 0;
    }
  }

  @override
  void down(int pointer, Offset at) {
    _fingers[pointer] = at.dx;
    _still = 0;
    final waiting = _marbles.where((m) => m.along == null && m.lift == null);
    if (waiting.isNotEmpty) {
      waiting.first
        ..along = 0
        ..speed = 60;
      feel.play(Sfx.pop, buzz: Buzz.medium, pitch: 1.1);
    } else {
      feel.play(Sfx.tick, buzz: Buzz.light);
    }
    wake();
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    final start = _fingers[pointer];
    if (start == null) return;
    _lean = ((at.dx - start) / size.width * 1.6).clamp(-.8, .8);
    _still = 0;
    wake();
  }

  @override
  void up(int pointer) {
    _fingers.remove(pointer);
    if (_fingers.isEmpty) _lean = 0;
    _still = 0;
    wake();
  }

  @override
  bool step(double dt) {
    const passes = 2;
    final h = dt / passes;
    final tilt = (_lean + _sensor).clamp(-.9, .9);
    var busy = _fingers.isNotEmpty;
    for (var pass = 0; pass < passes; pass++) {
      for (final marble in _marbles) {
        if (marble.lift case final lift?) {
          busy = true;
          final up = lift + h * 1.1;
          if ((up * 12).floor() != (lift * 12).floor()) {
            feel.play(Sfx.tick, buzz: Buzz.tick, pitch: .7 + up * .8);
          }
          marble.lift = up < 1 ? up : null;
          if (up >= 1) feel.play(Sfx.clink, buzz: Buzz.light, volume: .6);
          continue;
        }
        final along = marble.along;
        if (along == null) continue;
        final i = (along / _spacing).floor().clamp(0, _points.length - 1);
        final way = _ways[i];
        marble.speed += (way.dy + tilt * way.dx) * 1500 * h;
        marble.speed *= exp(-.9 * h);
        var next = along + marble.speed * h;
        if (next <= 0) {
          next = 0;
          marble.speed = max(0, -marble.speed * .3);
        }
        if ((next / _bump).floor() != (along / _bump).floor()) {
          final hard = (marble.speed.abs() / 700).clamp(0.0, 1.0);
          feel.play(
            way.dx.abs() < .7 ? Sfx.clack : Sfx.tick,
            buzz: way.dx.abs() < .7 ? Buzz.medium : Buzz.light,
            pitch: .8 + hard * .7,
            volume: .4 + hard * .6,
          );
        }
        marble.along = next;
        if (marble.speed.abs() > 8) busy = true;
        if (next >= _length) {
          marble
            ..along = null
            ..speed = 0
            ..lift = 0;
          feel.play(Sfx.thud, buzz: Buzz.heavy, pitch: 1.2, volume: .6);
          busy = true;
        }
      }
      _collide();
    }
    _still = busy ? 0 : _still + dt;
    return _still < .4;
  }

  void _collide() {
    for (final a in _marbles) {
      for (final b in _marbles) {
        final at = a.along;
        final other = b.along;
        if (a == b || at == null || other == null || at > other) continue;
        final overlap = _radius * 2 - (other - at);
        if (overlap <= 0) continue;
        a.along = max(0, at - overlap / 2);
        b.along = min(_length - 1, other + overlap / 2);
        final closing = a.speed - b.speed;
        if (closing <= 0) continue;
        final first = a.speed;
        a.speed = b.speed * .9;
        b.speed = first * .9;
        if (closing > 40) {
          feel.play(
            Sfx.clink,
            buzz: Buzz.medium,
            volume: (closing / 500).clamp(.2, .9),
          );
        }
      }
    }
  }

  @override
  void draw(Canvas canvas) {
    Paint stroke(double width, Color color) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = color;
    final top = _points.first.dy - _radius * 2.6;
    // The lift shaft.
    look.recess(
      canvas,
      pill(
        Rect.fromLTRB(
          _liftX - _radius * 1.3,
          top - _radius * 1.2,
          _liftX + _radius * 1.3,
          size.height - _radius * .4,
        ),
      ),
    );
    final rail = look.color(5);
    canvas.drawPath(
      _track,
      stroke(_radius * 2.9, look.dark ? shade(rail, -.3) : shade(rail, -.25)),
    );
    canvas.drawPath(
      _track,
      stroke(_radius * 2.3, look.dark ? look.background[1] : shade(rail, .55)),
    );
    var waiting = 0;
    for (final marble in _marbles) {
      final Offset at;
      if (marble.along case final along?) {
        at = _points[(along / _spacing).round().clamp(0, _points.length - 1)];
      } else if (marble.lift case final lift?) {
        final ease = Curves.easeInOut.transform(lift);
        at = Offset(_liftX, _points.last.dy + (top - _points.last.dy) * ease);
      } else {
        at = Offset(
          _points.first.dx + waiting++ * _radius * 2.2,
          top - _radius * .2,
        );
      }
      look.circle(
        canvas,
        at,
        _radius * .95,
        look.color(marble.color),
        lift: 3,
        light: true,
      );
    }
  }
}
