import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import 'toy_state.dart';

class Lava extends StatefulWidget {
  const Lava({super.key});

  @override
  State<Lava> createState() => _LavaState();
}

class _Glob {
  _Glob(this.radius, this.phase, this.pace, this.lane);

  final double radius;
  double phase;
  final double pace;
  final double lane;

  /// How far it has been pushed from its usual path.
  Offset shove = Offset.zero;
  Offset velocity = Offset.zero;
}

/// Touching the lamp warms it up. It slowly cools and settles afterwards.
class _LavaState extends ToyState<Lava> {
  final _globs = [
    _Glob(.2, 0, .5, -.3),
    _Glob(.15, 1.3, .72, .35),
    _Glob(.12, 2.2, .95, -.05),
    _Glob(.17, 3.4, .6, .15),
    _Glob(.1, 4.1, 1.1, -.45),
    _Glob(.13, 5.2, .82, .5),
    _Glob(.09, 5.9, 1.25, .05),
  ];
  Rect _glass = Rect.zero;
  double _heat = 0;
  double _travel = 0;

  @override
  String get semanticLabel => 'Touch to warm the lava. Poke it and stir it.';

  @override
  void layout() {
    final height = size.height * .84;
    final width = min(size.width * .72, height * 1.5);
    _glass = Rect.fromCenter(
      center: size.center(Offset.zero),
      width: width,
      height: height,
    );
  }

  double get _unit => _glass.shortestSide;

  Offset _place(_Glob glob) {
    final room = _glass.height / 2 - glob.radius * _unit * .8;
    final side = _glass.width / 2 - glob.radius * _unit;
    final at =
        _glass.center +
        Offset(
          glob.lane * side + sin(glob.phase * 1.7) * side * .25,
          cos(glob.phase) * room,
        ) +
        glob.shove;
    return Offset(
      at.dx.clamp(_glass.left, _glass.right),
      at.dy.clamp(_glass.top, _glass.bottom),
    );
  }

  void _poke(Offset at, Offset push, double force) {
    _heat = 1;
    for (final glob in _globs) {
      final away = _place(glob) - at;
      final near = exp(-pow(away.distance / (_unit * .35), 2));
      final way = away.distance < 1
          ? const Offset(0, -1)
          : away / away.distance;
      glob.velocity += (push + way * force) * near;
    }
    wake();
  }

  @override
  void down(int pointer, Offset at) {
    _poke(at, Offset.zero, _unit * 1.3);
    feel.play(
      Sfx.splash,
      buzz: Buzz.medium,
      pitch: .5 + random.nextDouble() * .12,
      volume: .6,
    );
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    _poke(at, delta * 5, 10);
    _travel += delta.distance;
    if (_travel < 45) return;
    _travel = 0;
    feel.play(Sfx.thud, buzz: Buzz.light, pitch: .6, volume: .2);
  }

  @override
  bool step(double dt) {
    _heat *= exp(-.07 * dt);
    if (_heat < .03) _heat = 0;
    var busiest = 0.0;
    for (final glob in _globs) {
      glob
        ..phase += glob.pace * _heat * dt * (calm ? .25 : .55)
        ..velocity += (glob.shove * -5 - glob.velocity * 2.2) * dt
        ..shove += glob.velocity * dt;
      busiest = max(busiest, glob.velocity.distance + glob.shove.distance);
    }
    return _heat > 0 || busiest > 1;
  }

  @override
  void draw(Canvas canvas) {
    final corner = _unit * .24;
    final glass = pill(_glass, corner);
    look.recess(canvas, glass);
    canvas.drawPath(
      glass,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            look.color(5).withValues(alpha: .45),
            look.color(4).withValues(alpha: .3),
          ],
        ).createShader(_glass),
    );
    canvas.save();
    canvas.clipPath(glass);
    // Soft circles add up where they meet. Sharpening the result afterwards
    // makes neighbors melt together.
    final color = Color.lerp(look.color(1), look.color(0), .35 + _heat * .4)!;
    canvas.saveLayer(
      _glass,
      Paint()
        ..colorFilter = const ColorFilter.matrix([
          1, 0, 0, 0, 0, //
          0, 1, 0, 0, 0,
          0, 0, 1, 0, 0,
          0, 0, 0, 22, -10 * 255,
        ]),
    );
    void soft(Offset at, double radius) {
      final box = Rect.fromCircle(center: at, radius: radius * 1.9);
      canvas.drawCircle(
        at,
        radius * 1.9,
        Paint()
          ..shader = RadialGradient(
            colors: [color, color.withValues(alpha: 0)],
            stops: const [.12, 1],
          ).createShader(box),
      );
    }

    for (final glob in _globs) {
      soft(_place(glob), glob.radius * _unit);
    }
    for (var i = 0; i < 5; i++) {
      soft(
        Offset(_glass.left + _glass.width * i / 4, _glass.bottom + _unit * .06),
        _unit * .19,
      );
    }
    canvas.restore();
    canvas.restore();
    canvas.drawPath(
      pill(
        Rect.fromLTWH(
          _glass.left + _unit * .09,
          _glass.top + _unit * .2,
          _unit * .05,
          _glass.height * .42,
        ),
      ),
      Paint()..color = const Color(0x55FFFFFF),
    );
    for (final (y, high) in [(_glass.top, .06), (_glass.bottom, .08)]) {
      look.solid(
        canvas,
        pill(
          Rect.fromCenter(
            center: Offset(_glass.center.dx, y),
            width: _glass.width * .8,
            height: _glass.height * high,
          ),
          12,
        ),
        look.color(5),
      );
    }
  }
}
