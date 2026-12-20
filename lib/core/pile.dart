import 'dart:math';
import 'dart:ui';

/// A round thing that falls, rolls and piles up.
class Bit {
  Bit(this.at, this.radius, {this.velocity = Offset.zero, this.angle = 0});

  Offset at;
  Offset velocity;
  double radius;
  double angle;
  Offset _before = Offset.zero;
}

/// Falling things that rest on each other, such as popcorn or prizes.
///
/// Positions are corrected directly, and the speed follows from them, so that
/// a pile settles instead of trembling.
class Pile {
  final bits = <Bit>[];
  Offset gravity = const Offset(0, 1700);

  /// How much speed is left after a second in the air, and after rubbing.
  double drag = .8;
  double grip = .12;

  /// Moves [dt] on and returns whether anything still moves. [contain] pushes a
  /// bit back inside the walls. [onHit] hears about knocks, with their speed.
  bool step(
    double dt,
    void Function(Bit bit) contain, {
    void Function(Bit bit, double speed)? onHit,
  }) {
    const parts = 3;
    final t = dt / parts;
    if (t <= 0) return true;
    var moving = false;
    final air = pow(drag, t).toDouble();
    for (var part = 0; part < parts; part++) {
      for (final bit in bits) {
        bit._before = bit.at;
        bit.velocity = (bit.velocity + gravity * t) * air;
        bit.at += bit.velocity * t;
      }
      for (var again = 0; again < 3; again++) {
        _separate();
        bits.forEach(contain);
      }
      for (final bit in bits) {
        final was = bit.velocity;
        var now = (bit.at - bit._before) / t;
        final lost = (was - now).distance;
        if (lost > 60) {
          // Rubbing against something slows it down.
          now *= 1 - grip;
          if (lost > 150 && onHit != null) onHit(bit, lost);
        }
        // Squeezed apart, not thrown.
        final most = max(was.distance, 260.0);
        if (now.distance > most) now *= most / now.distance;
        if (lost > 4 && now.distance < 14) {
          bit.at = bit._before;
          now = Offset.zero;
        } else {
          moving = true;
          bit.angle += now.dx * t / bit.radius;
        }
        bit.velocity = now;
      }
    }
    return moving;
  }

  void _separate() {
    for (var i = 0; i < bits.length; i++) {
      final a = bits[i];
      for (var j = i + 1; j < bits.length; j++) {
        final b = bits[j];
        final reach = a.radius + b.radius;
        final dx = b.at.dx - a.at.dx;
        if (dx > reach || dx < -reach) continue;
        final dy = b.at.dy - a.at.dy;
        final square = dx * dx + dy * dy;
        if (square >= reach * reach) continue;
        final gap = sqrt(square);
        final way = gap < .01 ? const Offset(0, 1) : Offset(dx, dy) / gap;
        // The smaller one gives way more.
        final share = b.radius * b.radius;
        final total = share + a.radius * a.radius;
        final push = way * ((reach - gap) * .9);
        a.at -= push * (share / total);
        b.at += push * (1 - share / total);
      }
    }
  }
}
