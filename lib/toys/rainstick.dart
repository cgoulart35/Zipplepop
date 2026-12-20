import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import '../core/motion.dart';
import 'toy_state.dart';

class Rainstick extends StatefulWidget {
  const Rainstick({super.key});

  @override
  State<Rainstick> createState() => _RainstickState();
}

class _Bead {
  _Bead(this.slot, this.color, this.size);

  /// Its place in the heap at either end.
  final int slot;
  final int color;
  final double size;

  /// Position along the tube and across it, from the middle.
  double along = 0;
  double across = 0;
  double lane = 0;
  double speed = 0;
  int row = 0;
}

/// Beads trickle past pegs inside a tube whenever it is tipped over.
class _RainstickState extends ToyState<Rainstick> {
  static const _count = 70;
  static const _perRow = 7;

  var _beads = <_Bead>[];
  double _length = 600;
  double _half = 50;
  double _rowGap = 30;

  /// The tube's angle, and the one it is turning to. Flips are half turns.
  double _angle = 0;
  double _target = 0;
  Offset _gravity = const Offset(0, 1);
  Offset _wokenAt = const Offset(0, 1);
  double _still = 0;

  @override
  String get semanticLabel => 'Turn your phone over, or tap to flip the stick.';

  @override
  Motion createMotion() => Motion(
    onGravity: (g) {
      final pull = Offset(-g.x, g.y) / 9.8;
      // Lying flat, the beads stay where they are.
      if (pull.distance < .3) return;
      _gravity = pull;
      if ((pull - _wokenAt).distance > .25) {
        _wokenAt = pull;
        _still = 0;
        wake();
      }
    },
  );

  @override
  void layout() {
    _length = size.height * .9;
    _half = min(size.width * .17, _length * .14).clamp(26.0, 90.0);
    _rowGap = _length / 18;
    _beads = [
      for (var i = 0; i < _count; i++)
        _Bead(i, i, _half * (.085 + (i * 7 % 5) * .012)),
    ];
    for (final bead in _beads) {
      bead
        ..along = _end(bead)
        ..across = _heapAcross(bead);
    }
  }

  double _end(_Bead bead) =>
      _length / 2 - _half * .45 - (bead.slot ~/ _perRow) * _half * .24;

  double _heapAcross(_Bead bead) {
    final row = bead.slot ~/ _perRow;
    final nudge = row.isOdd ? .5 : 0;
    return (bead.slot % _perRow - (_perRow - 1) / 2 + nudge - .25) *
        _half *
        .24;
  }

  @override
  void down(int pointer, Offset at) {
    _target += pi;
    _still = 0;
    feel.play(Sfx.clack, buzz: Buzz.heavy, pitch: .7, volume: .6);
    wake();
  }

  @override
  bool step(double dt) {
    final turning = (_target - _angle).abs() > .004;
    if (turning) {
      _angle += (_target - _angle) * (1 - exp(-6 * dt));
    } else {
      _angle = _target = _target % (2 * pi);
    }
    // Gravity along the tube, which runs up and down the screen at angle 0.
    final pull = _gravity.dx * -sin(_angle) + _gravity.dy * cos(_angle);
    var moving = false;
    var taps = 0;
    for (final bead in _beads) {
      final end = _end(bead);
      bead.speed += pull * 1500 * dt;
      bead.speed *= exp(-1.2 * dt);
      final before = bead.along;
      bead.along = (before + bead.speed * dt).clamp(-end, end);
      if (bead.along == before) {
        bead.speed = 0;
        bead.lane = _heapAcross(bead);
      } else {
        moving = true;
        final row = (bead.along / _rowGap).floor();
        if (row != bead.row && bead.along.abs() < end) {
          bead
            ..row = row
            // Knocked sideways and slowed by every peg.
            ..speed *= .25 + random.nextDouble() * .3
            ..lane = (random.nextDouble() * 2 - 1) * _half * .78;
          taps++;
        }
      }
      bead.across += (bead.lane - bead.across) * (1 - exp(-14 * dt));
    }
    if (taps > 0) {
      feel.play(
        taps.isEven ? Sfx.tick : Sfx.grain,
        buzz: taps > 3 ? Buzz.light : Buzz.tick,
        pitch: .7 + random.nextDouble() * .9,
        volume: (.35 + taps * .12).clamp(0, 1),
      );
    }
    _still = moving || turning ? 0 : _still + dt;
    return _still < .4;
  }

  @override
  void draw(Canvas canvas) {
    final center = size.center(Offset.zero);
    canvas.translate(center.dx, center.dy);
    canvas.rotate(_angle);
    final tube = Rect.fromCenter(
      center: Offset.zero,
      width: _half * 2,
      height: _length,
    );
    look.recess(canvas, pill(tube, _half * .5));
    canvas.drawPath(
      pill(tube, _half * .5),
      Paint()
        ..color = look.color(4).withValues(alpha: .16)
        ..style = PaintingStyle.fill,
    );
    final peg = Paint()..color = look.ink.withValues(alpha: .3);
    for (var row = -7; row <= 7; row++) {
      for (var i = 0; i < 3; i++) {
        final x = (i - 1 + (row.isOdd ? .5 : 0)) * _half * .62;
        if (x.abs() > _half * .9) continue;
        canvas.drawCircle(Offset(x, row * _rowGap), _half * .06, peg);
      }
    }
    for (final bead in _beads) {
      look.circle(
        canvas,
        Offset(bead.across, bead.along),
        bead.size,
        look.color(bead.color),
        lift: 0,
        light: true,
      );
    }
    for (final (side, color) in [(-1, 0), (1, 5)]) {
      look.solid(
        canvas,
        pill(
          Rect.fromCenter(
            center: Offset(0, side * (_length / 2 - _half * .08)),
            width: _half * 2.4,
            height: _half * .5,
          ),
          _half * .18,
        ),
        look.color(color),
        lift: 4,
      );
    }
    canvas.drawPath(
      pill(
        Rect.fromLTWH(-_half * .8, -_length * .4, _half * .16, _length * .8),
      ),
      Paint()..color = const Color(0x40FFFFFF),
    );
  }
}
