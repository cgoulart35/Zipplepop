import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import 'toy_state.dart';

class Gyroscope extends StatefulWidget {
  const Gyroscope({super.key});

  @override
  State<Gyroscope> createState() => _GyroscopeState();
}

typedef _Point = ({double x, double y, double z});

/// Rings turning inside rings, around a heavy wheel. Swipe to set them going.
class _GyroscopeState extends ToyState<Gyroscope> {
  static const _reach = [1.0, .78, .58];

  /// How far each ring has turned, then the wheel in the middle.
  final _turn = [.5, .7, .4, 0.0];
  final _speed = [0.0, 0.0, 0.0, 0.0];
  final _notch = [0, 0, 0, 0];
  Offset _center = Offset.zero;
  double _radius = 150;
  final _fingers = <int>{};
  final _across = Fling();
  final _down = Fling();

  @override
  String get semanticLabel => 'Swipe any way to spin the rings. Hold to stop.';

  @override
  void layout() {
    _center = size.center(Offset.zero);
    _radius = min(size.shortestSide * .43, 320);
  }

  @override
  void down(int pointer, Offset at) {
    _fingers.add(pointer);
    _across.reset();
    _down.reset();
    feel.play(Sfx.tick, buzz: Buzz.light);
    wake();
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    final push = delta / _radius;
    _across.add(push.dx, time);
    _down.add(push.dy, time);
    _turn[0] -= push.dy;
    _turn[1] += push.dx;
    // The inner parts lag behind, then catch up.
    _speed[2] += (push.dx - push.dy) * 2.4;
    _speed[3] += push.distance * 5;
    _click();
    wake();
  }

  @override
  void up(int pointer) {
    _fingers.remove(pointer);
    final across = _across.velocity.clamp(-13.0, 13.0);
    final down = _down.velocity.clamp(-13.0, 13.0);
    _across.reset();
    _down.reset();
    if (across.abs() + down.abs() < .4) return wake();
    _speed[0] = -down;
    _speed[1] = across;
    _speed[2] = ((across - down) * 1.2).clamp(-15.0, 15.0);
    _speed[3] = (_speed[3] + across.abs() + down.abs()).clamp(0.0, 26.0);
    feel.play(Sfx.zip, buzz: Buzz.heavy);
    wake();
  }

  /// A click every eighth of a turn. Inner rings click higher.
  void _click() {
    for (var i = 0; i < 4; i++) {
      final notch = (_turn[i] / (pi / 4)).floor();
      if (notch == _notch[i]) continue;
      _notch[i] = notch;
      feel.play(
        Sfx.tick,
        buzz: i == 0 ? Buzz.light : Buzz.tick,
        pitch: .7 + i * .28,
        volume: i == 3 ? .3 : .6,
      );
    }
  }

  @override
  bool step(double dt) {
    final held = _fingers.isNotEmpty;
    var busy = false;
    for (var i = 0; i < 4; i++) {
      _speed[i] *= exp(-(held ? 5 : settle(i == 3 ? .3 : .42)) * dt);
      _speed[i] -= _speed[i].sign * min(_speed[i].abs(), .14 * dt);
      if (_speed[i].abs() < .05) _speed[i] = 0;
      _turn[i] += _speed[i] * dt;
      busy |= _speed[i] != 0;
    }
    _click();
    return busy;
  }

  static _Point _aboutX(_Point p, double a) =>
      (x: p.x, y: p.y * cos(a) - p.z * sin(a), z: p.y * sin(a) + p.z * cos(a));

  static _Point _aboutY(_Point p, double a) =>
      (x: p.x * cos(a) + p.z * sin(a), y: p.y, z: -p.x * sin(a) + p.z * cos(a));

  /// Carries a point on ring [level] through every ring that holds it.
  _Point _carry(_Point p, int level) {
    var out = p;
    if (level >= 2) out = _aboutX(out, _turn[2]);
    if (level >= 1) out = _aboutY(out, _turn[1]);
    return _aboutY(_aboutX(out, _turn[0] + .35), .3);
  }

  Offset _flat(_Point p) {
    final near = 1 + p.z * .16;
    return _center + Offset(p.x, p.y) * _radius * near;
  }

  @override
  void draw(Canvas canvas) {
    final thick = _radius * .085;
    // Far halves first, then the wheel, then near halves.
    for (final front in const [false, true]) {
      if (front) _drawWheel(canvas);
      for (final ring in front ? const [2, 1, 0] : const [0, 1, 2]) {
        _drawRing(canvas, ring, thick * (1 - ring * .16), front);
      }
    }
  }

  void _drawRing(Canvas canvas, int ring, double thick, bool front) {
    const count = 60;
    final points = [
      for (var i = 0; i <= count; i++)
        _carry((
          x: cos(i * 2 * pi / count) * _reach[ring],
          y: sin(i * 2 * pi / count) * _reach[ring],
          z: 0,
        ), ring),
    ];
    final path = Path();
    var drawing = false;
    for (var i = 0; i < count; i++) {
      final here = points[i], next = points[i + 1];
      if ((here.z + next.z >= 0) != front) {
        drawing = false;
        continue;
      }
      final from = _flat(here), to = _flat(next);
      if (!drawing) path.moveTo(from.dx, from.dy);
      path.lineTo(to.dx, to.dy);
      drawing = true;
    }
    final color = look.color(const [4, 0, 2][ring]);
    final body = front ? color : shade(color, -.32);
    for (final (paint, width) in [
      (shade(color, -.6), thick + 4),
      (body, thick),
      (shade(body, .4), thick * .3),
    ]) {
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = width
          ..color = paint,
      );
    }
    // The pins that hold the next ring in.
    for (final side in const [-1.0, 1.0]) {
      final out = _reach[ring] * side;
      final pin = _carry(
        ring == 0 ? (x: 0, y: out, z: 0) : (x: out, y: 0, z: 0),
        ring,
      );
      if ((pin.z >= 0) != front) continue;
      look.circle(
        canvas,
        _flat(pin),
        thick * .75,
        look.color(3),
        lift: 0,
        light: true,
      );
    }
  }

  void _drawWheel(Canvas canvas) {
    // It turns on a rod across the innermost ring.
    _Point at(double angle, double reach, [double along = 0]) =>
        _carry((x: cos(angle) * reach, y: along, z: sin(angle) * reach), 2);
    final rod = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = _radius * .045
      ..color = shade(look.color(3), -.25);
    canvas.drawLine(_flat(at(0, 0, -.55)), _flat(at(0, 0, .55)), rod);
    const count = 36;
    final rim = [
      for (var i = 0; i < count; i++) _flat(at(i * 2 * pi / count, .4)),
    ];
    final disc = Path()..addPolygon(rim, true);
    // Seen edge on, there would be nothing to see but its thickness.
    canvas.drawPath(
      disc,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = _radius * .1
        ..color = shade(look.color(5), -.4),
    );
    look.solid(canvas, disc, look.color(5), lift: 0);
    final spoke = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = _radius * .035
      ..color = Colors.white.withValues(alpha: .75);
    for (var i = 0; i < 6; i++) {
      final angle = _turn[3] + i * pi / 3;
      canvas.drawLine(_flat(at(angle, .12)), _flat(at(angle, .33)), spoke);
    }
    canvas.drawCircle(
      _flat(at(0, 0)),
      _radius * .06,
      Paint()..color = look.color(1),
    );
  }
}
