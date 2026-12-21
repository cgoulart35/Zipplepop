import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import '../core/motion.dart';
import '../core/pile.dart';
import 'toy_state.dart';

class Popcorn extends StatefulWidget {
  const Popcorn({super.key});

  @override
  State<Popcorn> createState() => _PopcornState();
}

class _Corn extends Bit {
  _Corn(super.at, super.radius, this.toughness, this.shape, this.big);

  /// How much heat it takes before it pops.
  final double toughness;
  final int shape;

  /// How big it gets, next to the others.
  final double big;
  double heat = 0;

  /// 0 for a kernel, growing to 1 as it bursts open.
  double popped = 0;
}

/// Hold a finger on the kernels until they can't take it any more.
class _PopcornState extends ToyState<Popcorn> {
  static const _count = 46;

  final _pile = Pile()
    ..drag = .55
    ..grip = .25;
  final _fingers = <int, Offset>{};
  final _shapes = <Path>[];
  Vec3? _pull;
  double _rest = 0;
  Rect _pot = Rect.zero;
  Rect _button = Rect.zero;
  double _big = 22;

  /// Tipping the old popcorn out, from 0 to 1.
  double? _pour;

  List<_Corn> get _corn => _pile.bits.cast<_Corn>();

  @override
  String get semanticLabel => 'Hold a finger on the kernels to make them pop.';

  @override
  Motion createMotion() => Motion(
    onGravity: (g) {
      final last = _pull ?? g;
      _pull = g;
      final jolt =
          (g.x - last.x).abs() + (g.y - last.y).abs() + (g.z - last.z).abs();
      if (jolt < 9 || _rest > 0 || size.isEmpty) return;
      _rest = .25;
      _toss(size.height * .9);
    },
  );

  @override
  void initState() {
    super.initState();
    for (var i = 0; i < 6; i++) {
      // Three to five lumps in one piece, round a middle.
      final lumps = 3 + i % 3;
      var shape = disc(Offset.zero, .55);
      for (var n = 0; n < lumps; n++) {
        shape = Path.combine(
          PathOperation.union,
          shape,
          disc(
            Offset.fromDirection(
              n * 2 * pi / lumps + i,
              .5 + random.nextDouble() * .12,
            ),
            .42 + random.nextDouble() * .16,
          ),
        );
      }
      _shapes.add(shape);
    }
  }

  @override
  void layout() {
    final side = max(14.0, (size.width - size.height * .95) / 2);
    _button = Rect.fromCenter(
      center: Offset(size.width / 2, size.height - 38),
      width: 130,
      height: 46,
    );
    _pot = Rect.fromLTRB(
      side,
      size.height * .12,
      size.width - side,
      size.height - 78,
    );
    _big = sqrt(_pot.width * _pot.height * .5 / (pi * _count));
    _fill();
    _settle();
  }

  void _fill() {
    _pile.bits.clear();
    for (var i = 0; i < _count; i++) {
      _pile.bits.add(
        _Corn(
          Offset(
            _pot.left + _pot.width * (.1 + .8 * random.nextDouble()),
            _pot.bottom - _pot.height * random.nextDouble() * .6,
          ),
          _big * .4,
          .5 + random.nextDouble() * 1.5,
          i % _shapes.length,
          .8 + random.nextDouble() * .4,
        )..angle = random.nextDouble() * 6,
      );
    }
  }

  /// Lets the kernels land before anyone looks.
  void _settle() {
    for (var i = 0; i < 200 && _pile.step(1 / 60, _contain); i++) {}
  }

  bool get _allPopped => _corn.every((corn) => corn.popped > 0);

  void _toss(double speed) {
    for (final corn in _corn) {
      corn.velocity += Offset(
        (random.nextDouble() - .5) * speed * .6,
        -speed * (.4 + random.nextDouble() * .6),
      );
    }
    feel.play(Sfx.shake, buzz: Buzz.medium);
    wake();
  }

  @override
  void down(int pointer, Offset at) {
    if (_pour != null) return;
    if (_allPopped && _button.inflate(6).contains(at)) {
      _pour = 0;
      _fingers.clear();
      feel.play(Sfx.thud, buzz: Buzz.heavy, volume: .7);
      return wake();
    }
    _fingers[pointer] = at;
    feel.play(Sfx.tick, buzz: Buzz.light);
    wake();
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    if (!_fingers.containsKey(pointer)) return;
    _fingers[pointer] = at;
    // Popped corn can be stirred and thrown about.
    for (final corn in _corn) {
      final near = (corn.at - at).distance;
      if (near < _big * 2) {
        corn.velocity += delta * (14 * (1 - near / _big / 2));
      }
    }
    wake();
  }

  @override
  void up(int pointer) => _fingers.remove(pointer);

  void _burst(_Corn corn) {
    corn.popped = .01;
    final jump = size.height * (calm ? .5 : 1.1);
    corn.velocity = Offset(
      (random.nextDouble() - .5) * jump * .8,
      -jump * (.5 + random.nextDouble() * .5),
    );
    feel.play(
      Sfx.pop,
      buzz: random.nextInt(3) == 0 ? Buzz.heavy : Buzz.medium,
      pitch: .8 + random.nextDouble() * .7,
      volume: .6 + random.nextDouble() * .4,
    );
    if (_allPopped) feel.play(Sfx.fanfare, buzz: Buzz.none, volume: .5);
  }

  void _contain(Bit bit) {
    final r = bit.radius;
    // The sides carry on up past the rim, so nothing is ever lost.
    if (bit.at.dx < _pot.left + r) bit.at = Offset(_pot.left + r, bit.at.dy);
    if (bit.at.dx > _pot.right - r) bit.at = Offset(_pot.right - r, bit.at.dy);
    if (_pour == null && bit.at.dy > _pot.bottom - r) {
      bit.at = Offset(bit.at.dx, _pot.bottom - r);
    }
  }

  @override
  bool step(double dt) {
    _rest = max(0, _rest - dt);
    var moving = _rest > 0;
    for (final corn in _corn) {
      if (corn.popped > 0) {
        if (corn.popped < 1) {
          corn.popped = min(1, corn.popped + dt * 11);
          corn.radius = _big * (.4 + (corn.big * .95 - .4) * corn.popped);
          moving = true;
        }
        continue;
      }
      for (final at in _fingers.values) {
        final near = (corn.at - at).distance;
        // The whole pot warms up a little, so none are left at the end.
        corn.heat += dt * max(.2, 1.15 - near / (_pot.width * .42));
        moving = true;
      }
      if (corn.heat > corn.toughness) _burst(corn);
    }
    if (_pour case final pour?) {
      _pour = pour + dt * 1.1;
      if (_pour! >= 1) {
        _pour = null;
        _fill();
        feel.play(Sfx.shake, buzz: Buzz.heavy);
      }
      moving = true;
    }
    final falling = _pile.step(
      dt,
      _contain,
      onHit: (bit, speed) {
        if (speed < 260 || random.nextInt(5) > 0) return;
        feel.play(
          Sfx.bead,
          buzz: Buzz.none,
          volume: min(.5, speed / 1800),
          pitch: (bit as _Corn).popped > 0 ? .7 : 1.4,
        );
      },
    );
    return falling || moving;
  }

  @override
  void draw(Canvas canvas) {
    final glass = Path()
      ..moveTo(_pot.left - 4, _pot.top)
      ..lineTo(_pot.left - 4, _pot.bottom - 10)
      ..quadraticBezierTo(
        _pot.left - 4,
        _pot.bottom + 5,
        _pot.left + 14,
        _pot.bottom + 5,
      )
      ..lineTo(_pot.right - 14, _pot.bottom + 5)
      ..quadraticBezierTo(
        _pot.right + 4,
        _pot.bottom + 5,
        _pot.right + 4,
        _pot.bottom - 10,
      )
      ..lineTo(_pot.right + 4, _pot.top);
    look.recess(canvas, glass);
    // The pot glows under each finger.
    for (final at in _fingers.values) {
      final reach = _pot.width * .42;
      canvas.save();
      canvas.clipPath(glass);
      canvas.drawCircle(
        at,
        reach,
        Paint()
          ..shader = RadialGradient(
            colors: [
              const Color(0xFFFF7A2E).withValues(alpha: .5),
              const Color(0x00FF7A2E),
            ],
          ).createShader(Rect.fromCircle(center: at, radius: reach)),
      );
      canvas.restore();
    }
    final hull = Color.lerp(look.color(1), look.color(2), .6)!;
    for (final corn in _corn) {
      if (corn.popped == 0) _drawKernel(canvas, corn, hull);
    }
    for (final corn in _corn) {
      if (corn.popped > 0) _drawPopped(canvas, corn, hull);
    }
    canvas.drawPath(glass, stroke(7, look.color(0)));
    final rim = Rect.fromLTRB(
      _pot.left - 13,
      _pot.top - 7,
      _pot.left + 9,
      _pot.top + 7,
    );
    look.solid(canvas, pill(rim), look.color(0), lift: 2);
    look.solid(
      canvas,
      pill(rim.shift(Offset(_pot.width + 4, 0))),
      look.color(0),
      lift: 2,
    );
    if (_allPopped && _pour == null) {
      look.button(canvas, _button, 'More', look.color(3));
    }
  }

  void _drawKernel(Canvas canvas, _Corn corn, Color hull) {
    final ready = (corn.heat / corn.toughness).clamp(0.0, 1.0);
    final shiver = calm ? 0.0 : ready * ready * 2.4;
    canvas.save();
    canvas.translate(
      corn.at.dx + (random.nextDouble() - .5) * shiver,
      corn.at.dy + (random.nextDouble() - .5) * shiver,
    );
    canvas.rotate(corn.angle);
    final r = corn.radius * (1 + ready * .12);
    look.solid(
      canvas,
      Path()
        ..moveTo(0, -r * 1.05)
        ..cubicTo(r * .7, -r * .9, r * 1.15, r * .2, r * .62, r * .85)
        ..quadraticBezierTo(0, r * 1.15, -r * .62, r * .85)
        ..cubicTo(-r * 1.15, r * .2, -r * .7, -r * .9, 0, -r * 1.05),
      Color.lerp(hull, const Color(0xFFFF6A1F), ready * .5)!,
      lift: 1.5,
      light: true,
    );
    canvas.drawCircle(
      Offset(0, -r * .55),
      r * .24,
      Paint()..color = Colors.white.withValues(alpha: .7),
    );
    canvas.restore();
  }

  void _drawPopped(Canvas canvas, _Corn corn, Color hull) {
    final r = _big * (.45 + (corn.big * 1.1 - .45) * corn.popped);
    final turn = Matrix4.identity()
      ..translateByDouble(corn.at.dx, corn.at.dy, 0, 1)
      ..rotateZ(corn.angle)
      ..scaleByDouble(r, r, 1, 1);
    look.solid(
      canvas,
      _shapes[corn.shape].transform(turn.storage),
      const Color(0xFFFFF4D6),
      lift: 2,
      light: true,
    );
    // A bit of hull is left in the middle.
    canvas.save();
    canvas.translate(corn.at.dx, corn.at.dy);
    canvas.rotate(corn.angle);
    canvas.drawArc(
      Rect.fromCircle(center: Offset(r * .06, 0), radius: r * .3),
      .4,
      2.6,
      false,
      stroke(r * .12, shade(hull, -.08).withValues(alpha: .85)),
    );
    canvas.drawArc(
      Rect.fromCircle(center: Offset(-r * .42, -r * .3), radius: r * .26),
      2.6,
      2.2,
      false,
      stroke(r * .07, const Color(0x33B07A2A)),
    );
    canvas.restore();
  }
}
