import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import '../core/motion.dart';
import 'toy_state.dart';

class Glitter extends StatefulWidget {
  const Glitter({super.key});

  @override
  State<Glitter> createState() => _GlitterState();
}

class _Fleck {
  Offset at = Offset.zero;
  Offset velocity = Offset.zero;
  double size = 3;
  double phase = 0;
  double weight = 1;
  int color = 0;
}

class _GlitterState extends ToyState<Glitter> {
  final _flecks = List.generate(240, (_) => _Fleck());
  Rect _jar = Rect.zero;
  Vec3? _smooth;
  Offset _gravity = const Offset(0, 1);
  double _time = 0;
  double _shakeCooldown = 0;
  double _still = 0;

  @override
  String get semanticLabel =>
      'A glitter jar. Shake your device or swirl with a finger.';

  @override
  Motion createMotion() => Motion(
    onGravity: (g) {
      final old = _smooth ?? g;
      _smooth = (
        x: old.x + (g.x - old.x) * .12,
        y: old.y + (g.y - old.y) * .12,
        z: old.z + (g.z - old.z) * .12,
      );
      final before = _gravity;
      _gravity = Offset(-_smooth!.x, _smooth!.y) / 9.8;
      final jolt = Offset(-(g.x - old.x), g.y - old.y);
      final strength = sqrt(
        pow(g.x - old.x, 2) + pow(g.y - old.y, 2) + pow(g.z - old.z, 2),
      );
      if (strength > 5) {
        _stir(jolt * 26, strength * 22);
        if (_shakeCooldown <= 0) {
          _shakeCooldown = .3;
          feel.play(
            Sfx.clink,
            buzz: Buzz.medium,
            volume: (strength / 22).clamp(.3, 1),
            pitch: .9 + random.nextDouble() * .6,
          );
        }
      } else if ((before - _gravity).distance > .02) {
        _still = 0;
        wake();
      }
    },
  );

  void _stir(Offset push, double scatter) {
    for (final fleck in _flecks) {
      fleck.velocity +=
          push * (.4 + random.nextDouble() * .6) +
          Offset.fromDirection(
            random.nextDouble() * 2 * pi,
            scatter * random.nextDouble(),
          );
    }
    _still = 0;
    wake();
  }

  @override
  void layout() {
    final height = min(size.height * .84, 720.0);
    final width = min(min(size.width * .82, 520.0), height * 1.5);
    _jar = Rect.fromCenter(
      center: size.center(Offset(0, height * .03)),
      width: width,
      height: height,
    );
    for (var i = 0; i < _flecks.length; i++) {
      _flecks[i]
        ..at = Offset(
          _jar.left + random.nextDouble() * _jar.width,
          _jar.top + random.nextDouble() * _jar.height,
        )
        ..size = 2 + random.nextDouble() * 4
        ..phase = random.nextDouble() * 2 * pi
        ..weight = .5 + random.nextDouble()
        ..color = i;
    }
    _still = 0;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) wake();
    });
  }

  @override
  void down(int pointer, Offset at) {
    feel.play(Sfx.clink, volume: .4, pitch: 1 + random.nextDouble() * .5);
    _swirl(at, Offset.zero, 260);
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    _swirl(at, delta * 9, 0);
    if (random.nextDouble() < .1 && delta.distance > 3) {
      feel.play(
        Sfx.clink,
        buzz: Buzz.tick,
        volume: .2,
        pitch: 1.2 + random.nextDouble(),
      );
    }
  }

  void _swirl(Offset at, Offset push, double burst) {
    final reach = _jar.shortestSide * .3;
    for (final fleck in _flecks) {
      final away = fleck.at - at;
      final strength = exp(-pow(away.distance / reach, 2));
      fleck.velocity += push * strength;
      if (away.distance > 1) {
        fleck.velocity += away / away.distance * burst * strength;
      }
    }
    _still = 0;
    wake();
  }

  @override
  bool step(double dt) {
    _time += dt;
    _shakeCooldown -= dt;
    final inner = _jar.deflate(10);
    var moving = false;
    for (final fleck in _flecks) {
      final drift = calm ? 0.0 : sin(_time * 1.7 + fleck.phase) * 26;
      fleck.velocity += (_gravity * 130 * fleck.weight + Offset(drift, 0)) * dt;
      fleck.velocity *= exp(-1.9 * dt);
      final next = fleck.at + fleck.velocity * dt;
      fleck.at = Offset(
        next.dx.clamp(inner.left, inner.right),
        next.dy.clamp(inner.top, inner.bottom),
      );
      if (next.dy != fleck.at.dy) {
        fleck.velocity = Offset(fleck.velocity.dx * .8, 0);
      }
      if (fleck.velocity.distance > 12) moving = true;
    }
    _still = moving ? 0 : _still + dt;
    return _still < .5;
  }

  @override
  void draw(Canvas canvas) {
    final corner = _jar.shortestSide * .16;
    final glass = pill(_jar, corner);
    look.recess(canvas, glass);
    canvas.drawPath(
      glass,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            look.color(4).withValues(alpha: .2),
            look.color(5).withValues(alpha: .5),
          ],
        ).createShader(_jar),
    );
    canvas.save();
    canvas.clipPath(glass);
    final paint = Paint();
    for (final fleck in _flecks) {
      final twinkle = calm ? .8 : .55 + .45 * sin(_time * 5 + fleck.phase);
      paint.color = Color.lerp(
        look.color(fleck.color),
        Colors.white,
        twinkle * .6,
      )!;
      final s = fleck.size;
      canvas.drawPath(
        Path()
          ..moveTo(fleck.at.dx, fleck.at.dy - s * 1.5)
          ..lineTo(fleck.at.dx + s, fleck.at.dy)
          ..lineTo(fleck.at.dx, fleck.at.dy + s * 1.5)
          ..lineTo(fleck.at.dx - s, fleck.at.dy)
          ..close(),
        paint,
      );
    }
    canvas.restore();
    canvas.drawPath(
      pill(
        Rect.fromLTWH(
          _jar.left + corner * .4,
          _jar.top + corner,
          corner * .28,
          _jar.height * .45,
        ),
      ),
      Paint()..color = const Color(0x47FFFFFF),
    );
    look.solid(
      canvas,
      pill(
        Rect.fromLTWH(
          _jar.left + _jar.width * .1,
          _jar.top - _jar.height * .05,
          _jar.width * .8,
          _jar.height * .08,
        ),
        12,
      ),
      look.color(0),
    );
  }
}
