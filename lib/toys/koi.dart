import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import 'toy_state.dart';

class Koi extends StatefulWidget {
  const Koi({super.key});

  @override
  State<Koi> createState() => _KoiState();
}

class _Fish {
  _Fish(this.length, this.color, Offset at, this.heading)
    : spine = [
        for (var i = 0; i < _joints; i++)
          at - Offset.fromDirection(heading, i * length / (_joints - 1)),
      ];

  static const _joints = 8;

  final double length;
  final int color;

  /// From nose to tail. Each point trails the one before.
  final List<Offset> spine;
  double heading;
  double speed = 0;
  double beat = 0;
  Offset goal = Offset.zero;

  Offset get nose => spine.first;
}

class _Ripple {
  _Ripple(this.at, this.reach);

  final Offset at;
  final double reach;
  double age = 0;
}

class _Pad {
  _Pad(this.at, this.radius, this.turn);

  Offset at;
  Offset speed = Offset.zero;
  final double radius;
  final double turn;
}

/// Fish that come to your finger, and to the food you drop. They swim on for a
/// while, then rest.
class _KoiState extends ToyState<Koi> {
  var _fish = <_Fish>[];
  var _pads = <_Pad>[];
  final _ripples = <_Ripple>[];
  final _food = <Offset>[];
  final _fingers = <int, Offset>{};
  double _unit = 100;
  double _travel = 0;

  /// Seconds until they settle.
  double _lively = 0;

  @override
  String get semanticLabel =>
      'Tap to drop food. Hold a finger in the water and the fish will come.';

  @override
  void layout() {
    _unit = (sqrt(size.width * size.height) * .17).clamp(64.0, 170.0);
    Offset spot(double x, double y) => Offset(size.width * x, size.height * y);
    _fish = [
      _Fish(_unit * 1.25, 1, spot(.35, .3), .4),
      _Fish(_unit, 0, spot(.7, .45), 2.6),
      _Fish(_unit * 1.1, 2, spot(.3, .62), -.5),
      _Fish(_unit * .8, 5, spot(.62, .74), -2.4),
      _Fish(_unit * .7, 1, spot(.55, .2), 1.6),
    ];
    for (final fish in _fish) {
      _wander(fish);
    }
    _pads = [
      _Pad(spot(.14, .12), _unit * .42, .4),
      _Pad(spot(.86, .2), _unit * .32, 2.2),
      _Pad(spot(.88, .84), _unit * .46, 3.9),
      _Pad(spot(.12, .85), _unit * .3, 5.2),
    ];
    _ripples.clear();
    _food.clear();
    _fingers.clear();
  }

  void _wander(_Fish fish) => fish.goal = Offset(
    size.width * (.12 + random.nextDouble() * .76),
    size.height * (.12 + random.nextDouble() * .76),
  );

  void _stir(Offset at, double reach) {
    if (_ripples.length > 14) _ripples.removeAt(0);
    _ripples.add(_Ripple(at, reach));
    for (final pad in _pads) {
      final away = pad.at - at;
      if (away.distance < 1 || away.distance > _unit * 2.4) continue;
      pad.speed +=
          away / away.distance * (1 - away.distance / _unit / 2.4) * 90;
    }
    _lively = calm ? 5 : 14;
  }

  @override
  void down(int pointer, Offset at) {
    _fingers[pointer] = at;
    for (var i = 0; i < 3 && _food.length < 18; i++) {
      _food.add(
        at +
            Offset.fromDirection(i * 2.1 + at.dx, 8 + random.nextDouble() * 12),
      );
    }
    _stir(at, 1);
    feel.play(Sfx.splash, buzz: Buzz.medium, pitch: 1.3, volume: .5);
    wake();
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    _fingers[pointer] = at;
    _travel += delta.distance;
    if (_travel > _unit * .45) {
      _travel = 0;
      _stir(at, .6);
      feel.play(
        Sfx.splash,
        buzz: Buzz.light,
        pitch: 1.7 + random.nextDouble() * .3,
        volume: .18,
      );
    }
    wake();
  }

  @override
  void up(int pointer) => _fingers.remove(pointer);

  @override
  bool step(double dt) {
    _lively = max(0, _lively - dt);
    if (_fingers.isNotEmpty) _lively = calm ? 5 : 14;
    final pace = _food.isNotEmpty ? 1.0 : (_lively / 3).clamp(0.0, 1.0);
    for (final (i, fish) in _fish.indexed) {
      _swim(fish, i, pace, dt);
    }
    // They nudge each other aside rather than piling up.
    for (final a in _fish) {
      for (final b in _fish) {
        if (identical(a, b)) continue;
        for (final mine in const [0, 2, 4]) {
          for (final theirs in const [0, 2, 4]) {
            final gap = a.spine[mine] - b.spine[theirs];
            final room = (a.length + b.length) * .17;
            if (gap.distance >= room || gap.distance == 0) continue;
            final push =
                gap / gap.distance * (room - gap.distance) * 1.6 * pace * dt;
            for (var i = 0; i < a.spine.length; i++) {
              a.spine[i] += push;
            }
          }
        }
      }
    }
    for (final ripple in _ripples) {
      ripple.age += dt;
    }
    _ripples.removeWhere((ripple) => ripple.age > 1.6);
    for (final pad in _pads) {
      pad
        ..at += pad.speed * dt
        ..speed *= exp(-1.6 * dt);
      pad.at = Offset(
        pad.at.dx.clamp(0, size.width),
        pad.at.dy.clamp(0, size.height),
      );
      if (pad.speed.distance < 2) pad.speed = Offset.zero;
    }
    return pace > 0 ||
        _ripples.isNotEmpty ||
        _pads.any((pad) => pad.speed != Offset.zero);
  }

  void _swim(_Fish fish, int index, double pace, double dt) {
    var goal = fish.goal;
    var want = _unit * .55;
    if (_food.isNotEmpty) {
      goal = _food.reduce(
        (a, b) => (a - fish.nose).distance < (b - fish.nose).distance ? a : b,
      );
      want = _unit * 2;
      if ((goal - fish.nose).distance < fish.length * .16) {
        _food.remove(goal);
        _stir(goal, .35);
        feel.play(Sfx.pop, buzz: Buzz.light, pitch: 1.7, volume: .35);
      }
    } else if (_fingers.isNotEmpty) {
      // They circle the finger, each at its own distance.
      final finger = _fingers.values.first;
      final round = (fish.nose - finger).direction + .9;
      goal = finger + Offset.fromDirection(round, _unit * (.7 + index * .22));
      want = _unit * 1.3;
    } else if ((goal - fish.nose).distance < _unit * .5) {
      _wander(fish);
    }
    if (calm) want *= .6;
    final off = wrapAngle((goal - fish.nose).direction - fish.heading);
    // Turning hard slows it, so it can always reach what it's after.
    fish.heading += off.clamp(-1.0, 1.0) * (3.4 * pace) * dt;
    want *= pace * max(.22, cos(off));
    fish.speed += (want - fish.speed) * (1 - exp(-2.5 * dt));
    fish.beat += (2 + fish.speed / _unit * 5) * pace * dt;
    final sway = sin(fish.beat * 2) * .14 * pace;
    fish.spine[0] += Offset.fromDirection(fish.heading + sway, fish.speed * dt);
    final gap = fish.length / (_Fish._joints - 1);
    for (var i = 1; i < fish.spine.length; i++) {
      final back = fish.spine[i] - fish.spine[i - 1];
      fish.spine[i] =
          fish.spine[i - 1] +
          (back.distance < .01
              ? Offset.fromDirection(fish.heading + pi, gap)
              : back / back.distance * gap);
    }
  }

  @override
  void draw(Canvas canvas) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = look.color(4).withValues(alpha: look.dark ? .22 : .34),
    );
    for (final fish in _fish) {
      _drawFish(canvas, fish);
    }
    for (final food in _food) {
      canvas.drawCircle(
        food,
        _unit * .045,
        Paint()..color = shade(look.color(1), -.25),
      );
    }
    for (final ripple in _ripples) {
      for (final late in const [0.0, .25]) {
        final t = (ripple.age - late) / 1.35;
        if (t <= 0 || t >= 1) continue;
        canvas.drawCircle(
          ripple.at,
          _unit * 1.3 * ripple.reach * Curves.easeOut.transform(t),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3 * (1 - t) + .5
            ..color = Colors.white.withValues(alpha: .6 * (1 - t)),
        );
      }
    }
    for (final pad in _pads) {
      final r = pad.radius;
      look.solid(
        canvas,
        Path()
          ..moveTo(pad.at.dx, pad.at.dy)
          ..arcTo(
            Rect.fromCircle(center: pad.at, radius: r),
            pad.turn + .3,
            2 * pi - .6,
            false,
          )
          ..close(),
        look.color(3),
        lift: 4,
      );
    }
  }

  void _drawFish(Canvas canvas, _Fish fish) {
    const width = [.07, .125, .15, .14, .11, .075, .045, .02];
    final left = <Offset>[], right = <Offset>[];
    for (var i = 0; i < fish.spine.length; i++) {
      final ahead = fish.spine[max(0, i - 1)];
      final behind = fish.spine[min(fish.spine.length - 1, i + 1)];
      final line = ahead - behind;
      final side = line.distance == 0
          ? Offset.zero
          : Offset(-line.dy, line.dx) / line.distance * fish.length * width[i];
      left.add(fish.spine[i] + side);
      right.add(fish.spine[i] - side);
    }
    Path smooth(List<Offset> points) {
      final path = Path();
      final count = points.length;
      final start = (points[count - 1] + points[0]) / 2;
      path.moveTo(start.dx, start.dy);
      for (var i = 0; i < count; i++) {
        final mid = (points[i] + points[(i + 1) % count]) / 2;
        path.quadraticBezierTo(points[i].dx, points[i].dy, mid.dx, mid.dy);
      }
      return path..close();
    }

    final color = look.color(fish.color);
    final fin = Paint()..color = shade(color, .35).withValues(alpha: .7);
    final tail = fish.spine.last;
    final back = (tail - fish.spine[fish.spine.length - 3]).direction;
    final flick = sin(fish.beat * 2 - 2) * .3;
    final swish = fish.length * .3;
    canvas.drawPath(
      smooth([
        tail,
        tail + Offset.fromDirection(back + flick + .55, swish),
        tail + Offset.fromDirection(back + flick, swish * .6),
        tail + Offset.fromDirection(back + flick - .55, swish),
      ]),
      fin,
    );
    final way = (fish.spine[1] - fish.spine[3]).direction;
    for (final side in const [-1, 1]) {
      final root = side > 0 ? left[2] : right[2];
      canvas.drawPath(
        smooth([
          root,
          root + Offset.fromDirection(way + side * 2, fish.length * .2),
          root + Offset.fromDirection(way + side * 2.6, fish.length * .22),
        ]),
        fin,
      );
    }
    look.solid(canvas, smooth([...left, ...right.reversed]), color, lift: 5);
    // Patches, and eyes.
    final patch = Paint()..color = Colors.white.withValues(alpha: .75);
    canvas.drawCircle((fish.spine[2] + left[2]) / 2, fish.length * .07, patch);
    canvas.drawCircle(
      (fish.spine[4] + right[4]) / 2,
      fish.length * .055,
      patch,
    );
    final eye = Paint()..color = const Color(0xFF1C1726);
    for (final side in [left, right]) {
      canvas.drawCircle(
        Offset.lerp(side[0], side[1], .55)!,
        fish.length * .02,
        eye,
      );
    }
  }
}
