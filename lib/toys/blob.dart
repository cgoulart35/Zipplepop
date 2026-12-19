import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import 'toy_state.dart';

class Blob extends StatefulWidget {
  const Blob({super.key});

  @override
  State<Blob> createState() => _BlobState();
}

/// One finger pulling on the blob.
class _Grab {
  _Grab(this.start, this.weights) : at = start;

  final Offset start;
  final List<double> weights;
  Offset at;
}

class _BlobState extends ToyState<Blob> {
  static const _count = 36;

  final _offsets = List.filled(_count, Offset.zero);
  final _velocities = List.filled(_count, Offset.zero);
  final _grabs = <int, _Grab>{};
  Offset _center = Offset.zero;
  double _radius = 100;
  int _stretch = 0;
  double _blink = 3;

  @override
  String get semanticLabel => 'A squishy blob. Poke it, stretch it, let go.';

  @override
  void layout() {
    _center = size.center(Offset.zero);
    _radius = min(size.shortestSide * .3, 230);
  }

  Offset _rest(int i) =>
      _center + Offset.fromDirection(i / _count * 2 * pi, _radius);

  @override
  void down(int pointer, Offset at) {
    if ((at - _center).distance > _radius * 1.6) return;
    _grabs[pointer] = _Grab(at, [
      for (var i = 0; i < _count; i++)
        exp(-pow((_rest(i) + _offsets[i] - at).distance / (_radius * .75), 2)),
    ]);
    // Squash away from the finger.
    for (var i = 0; i < _count; i++) {
      final away = _rest(i) - at;
      final distance = max(away.distance, 1);
      _velocities[i] +=
          away /
          distance.toDouble() *
          (_radius * 2.2) *
          exp(-distance / _radius);
    }
    feel.play(
      Sfx.pop,
      buzz: Buzz.medium,
      pitch: .55 + random.nextDouble() * .15,
      volume: .6,
    );
    wake();
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    final grab = _grabs[pointer];
    if (grab == null) return;
    grab.at = at;
    final stretch = ((at - grab.start).distance / (_radius * .22)).floor();
    if (stretch != _stretch) {
      _stretch = stretch;
      feel.play(
        Sfx.tick,
        buzz: Buzz.tick,
        pitch: .5 + stretch * .08,
        volume: .35,
      );
    }
    wake();
  }

  @override
  void up(int pointer) {
    final grab = _grabs.remove(pointer);
    if (grab == null) return;
    final pull = (grab.at - grab.start).distance / _radius;
    if (pull > .15) {
      feel.play(
        Sfx.boing,
        buzz: Buzz.heavy,
        pitch: (1.5 - pull * .35).clamp(.7, 1.5),
        volume: (.4 + pull * .5).clamp(0, 1),
      );
    }
    wake();
  }

  @override
  bool step(double dt) {
    final h = dt / 2;
    var energy = 0.0;
    for (var pass = 0; pass < 2; pass++) {
      final before = List.of(_offsets);
      for (var i = 0; i < _count; i++) {
        final neighbors =
            (before[(i + 1) % _count] + before[(i - 1) % _count]) / 2;
        var force = before[i] * -130 + (neighbors - before[i]) * 900;
        for (final grab in _grabs.values) {
          final weight = grab.weights[i];
          var pull = grab.at - grab.start;
          if (pull.distance > _radius * 1.5) {
            pull = pull / pull.distance * _radius * 1.5;
          }
          force += (pull - before[i]) * weight * 700;
        }
        _velocities[i] = (_velocities[i] + force * h) * exp(-4.2 * h);
        _offsets[i] += _velocities[i] * h;
        energy = max(
          energy,
          _velocities[i].distance + _offsets[i].distance * 4,
        );
      }
    }
    _blink -= dt;
    if (_blink < -.14) _blink = 2 + random.nextDouble() * 3;
    return _grabs.isNotEmpty || energy > 1 || _blink < 0;
  }

  @override
  void draw(Canvas canvas) {
    final points = [for (var i = 0; i < _count; i++) _rest(i) + _offsets[i]];
    final path = Path();
    for (var i = 0; i < _count; i++) {
      final point = points[i];
      final next = points[(i + 1) % _count];
      final middle = (point + next) / 2;
      if (i == 0) {
        final start = (points.last + point) / 2;
        path.moveTo(start.dx, start.dy);
      }
      path.quadraticBezierTo(point.dx, point.dy, middle.dx, middle.dy);
    }
    path.close();
    look.solid(canvas, path, look.color(3), lift: 14);

    final middle = points.reduce((a, b) => a + b) / _count.toDouble();
    final finger = _grabs.isEmpty ? null : _grabs.values.last.at;
    var gaze = finger == null ? Offset.zero : finger - middle;
    if (gaze.distance > 1) {
      gaze = gaze / gaze.distance * min(gaze.distance * .1, _radius * .07);
    }
    final open = _blink < 0 ? .12 : 1.0;
    for (final side in const [-1, 1]) {
      final eye = middle + Offset(side * _radius * .3, -_radius * .08);
      canvas.drawOval(
        Rect.fromCenter(
          center: eye,
          width: _radius * .27,
          height: _radius * .33 * open,
        ),
        Paint()..color = Colors.white,
      );
      if (_blink >= 0) {
        canvas.drawCircle(
          eye + gaze,
          _radius * .085,
          Paint()..color = const Color(0xFF2A2440),
        );
      }
    }
    // Smiles at rest, and gasps while being stretched.
    final mouth = middle + Offset(0, _radius * .25);
    final ink = Paint()
      ..color = look.finish == Finish.glow
          ? look.color(3)
          : const Color(0xFF2A2440);
    if (finger != null) {
      canvas.drawOval(
        Rect.fromCenter(
          center: mouth,
          width: _radius * .16,
          height: _radius * .2,
        ),
        ink,
      );
    } else {
      canvas.drawArc(
        Rect.fromCenter(
          center: mouth - Offset(0, _radius * .06),
          width: _radius * .3,
          height: _radius * .22,
        ),
        .15 * pi,
        .7 * pi,
        false,
        ink
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = _radius * .045,
      );
    }
  }
}
