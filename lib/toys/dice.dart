import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import '../core/motion.dart';
import 'toy_state.dart';

class Dice extends StatefulWidget {
  const Dice({super.key});

  @override
  State<Dice> createState() => _DiceState();
}

class _Die {
  _Die(this.at, this.color, this.face, this.next, this.angle);

  Offset at;
  final int color;

  /// The side on top, and the one that's rolling up next to it.
  int face;
  int next;
  Offset speed = Offset.zero;
  double angle;
  double spin = 0;

  /// How far it has tipped onto the next side, from 0 to a quarter turn.
  double tip = 0;
  double height = 0;
  double rise = 0;

  bool get still =>
      speed == Offset.zero && tip == 0 && height == 0 && rise == 0;
}

/// A handful of dice that tumble when tapped, thrown or shaken.
class _DiceState extends ToyState<Dice> {
  var _dice = <_Die>[];
  double _side = 70;
  final _held = <int, _Die>{};
  final _grip = <int, Offset>{};
  final _across = Fling();
  final _down = Fling();
  Offset? _press;
  Vec3? _pull;
  double _rest = 0;

  @override
  String get semanticLabel => 'Tap to roll, throw one, or shake your phone.';

  @override
  Motion createMotion() => Motion(
    onGravity: (g) {
      final last = _pull ?? g;
      _pull = g;
      final jolt =
          (g.x - last.x).abs() + (g.y - last.y).abs() + (g.z - last.z).abs();
      if (jolt < 9 || _rest > 0 || size.isEmpty) return;
      _rest = .25;
      _dice.forEach(_roll);
      feel.play(Sfx.clack, buzz: Buzz.heavy);
      wake();
    },
  );

  @override
  void layout() {
    _side = (sqrt(size.width * size.height) * .145).clamp(46.0, 120.0);
    _held.clear();
    const places = [(.28, .24), (.72, .28), (.5, .5), (.27, .74), (.73, .76)];
    _dice = [
      for (final (i, (x, y)) in places.indexed)
        _Die(
          Offset(size.width * x, size.height * y),
          i,
          random.nextInt(6) + 1,
          random.nextInt(6) + 1,
          (random.nextDouble() - .5) * .9,
        ),
    ];
  }

  void _roll(_Die die, [Offset? thrown]) {
    final push = _side * (calm ? 5 : 9) * (.7 + random.nextDouble() * .6);
    die
      ..speed =
          thrown ?? Offset.fromDirection(random.nextDouble() * 2 * pi, push)
      ..spin = (random.nextDouble() - .5) * (calm ? 4 : 12)
      ..rise = calm ? 2 : 3.6 + random.nextDouble() * 1.6;
  }

  @override
  void down(int pointer, Offset at) {
    for (final die in _dice.reversed) {
      if ((die.at - at).distance > _side * .75) continue;
      _held[pointer] = die;
      _grip[pointer] = at;
      _press = at;
      _across.reset();
      _down.reset();
      feel.play(Sfx.tick, buzz: Buzz.light);
      return wake();
    }
    _dice.forEach(_roll);
    feel.play(Sfx.clack, buzz: Buzz.heavy);
    wake();
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    if (!_held.containsKey(pointer)) return;
    _grip[pointer] = at;
    _across.add(delta.dx, time);
    _down.add(delta.dy, time);
    wake();
  }

  @override
  void up(int pointer) {
    final die = _held.remove(pointer);
    final at = _grip.remove(pointer);
    if (die == null || at == null) return;
    var thrown = Offset(_across.velocity, _down.velocity);
    final most = _side * 22;
    if (thrown.distance > most) thrown *= most / thrown.distance;
    final tapped = _press != null && (at - _press!).distance < 12;
    if (tapped) {
      _roll(die);
      feel.play(Sfx.click, buzz: Buzz.medium);
    } else if (thrown.distance > _side * 2) {
      _roll(die, thrown);
    }
    wake();
  }

  @override
  bool step(double dt) {
    _rest = max(0, _rest - dt);
    _held.forEach((pointer, die) {
      die.speed = (_grip[pointer]! - die.at) * 16;
    });
    for (final die in _dice) {
      final held = _held.containsValue(die);
      die.at += die.speed * dt;
      if (die.height > 0 || die.rise > 0) {
        die.rise -= 15 * dt;
        die.height += die.rise * dt;
        if (die.height <= 0) {
          final hit = -die.rise;
          die
            ..height = 0
            ..rise = hit > 1.2 ? hit * .48 : 0
            ..spin *= .7;
          feel.play(
            Sfx.clack,
            buzz: hit > 2.5 ? Buzz.medium : Buzz.light,
            pitch: 1.3 + random.nextDouble() * .4,
            volume: (hit / 5).clamp(.15, .9),
          );
        }
      } else if (!held) {
        die.speed *= exp(-2.6 * dt);
        die.spin *= exp(-4 * dt);
      }
      die.angle += die.spin * dt;
      if (!held) _tumble(die, dt);
      _keepIn(die);
    }
    for (var i = 0; i < _dice.length; i++) {
      for (var j = i + 1; j < _dice.length; j++) {
        _collide(_dice[i], _dice[j]);
      }
    }
    return _held.isNotEmpty || _dice.any((die) => !die.still);
  }

  void _tumble(_Die die, double dt) {
    final fast = die.speed.distance;
    final slow = fast < _side * .9 && die.height == 0 && die.rise == 0;
    if (slow && die.tip == 0) {
      die
        ..speed = Offset.zero
        ..spin = 0;
      return;
    }
    // Once it's slow it just finishes tipping over.
    die.tip += max(slow ? 5.0 : 0.0, fast / _side * 1.25) * dt;
    if (die.tip < pi / 2) return;
    die
      // A hard throw can roll it over more than once in a frame.
      ..tip = slow ? 0 : die.tip % (pi / 2)
      ..face = die.next
      ..next = _beside(die.next);
    if (slow) {
      die
        ..speed = Offset.zero
        ..spin = 0;
      feel.play(Sfx.click, buzz: Buzz.light, pitch: 1.2, volume: .6);
    }
  }

  /// Opposite sides add up to seven, so those two can never be next.
  int _beside(int face) {
    final next = random.nextInt(6) + 1;
    return next == face || next == 7 - face ? (face % 6) + 1 : next;
  }

  void _keepIn(_Die die) {
    final r = _side * .62;
    final kept = Offset(
      die.at.dx.clamp(r, max(r, size.width - r)),
      die.at.dy.clamp(r, max(r, size.height - r)),
    );
    if (kept == die.at) return;
    final hit = die.speed.distance;
    die.speed = Offset(
      kept.dx == die.at.dx ? die.speed.dx : -die.speed.dx * .6,
      kept.dy == die.at.dy ? die.speed.dy : -die.speed.dy * .6,
    );
    die.at = kept;
    if (hit > _side * 2) {
      feel.play(Sfx.thud, buzz: Buzz.light, pitch: 1.5, volume: .4);
    }
  }

  void _collide(_Die a, _Die b) {
    final gap = b.at - a.at;
    final reach = _side * 1.2;
    if (gap.distance >= reach || gap.distance == 0) return;
    final way = gap / gap.distance;
    final push = way * (reach - gap.distance) / 2;
    a.at -= push;
    b.at += push;
    final relative = b.speed - a.speed;
    final closing = -(relative.dx * way.dx + relative.dy * way.dy);
    if (closing <= _side * .4) return;
    a.speed -= way * closing * .8;
    b.speed += way * closing * .8;
    feel.play(
      Sfx.clack,
      buzz: Buzz.light,
      pitch: 1.7,
      volume: (closing / _side / 12).clamp(.1, .7),
    );
  }

  static const _pips = {
    1: [(0, 0)],
    2: [(-1, -1), (1, 1)],
    3: [(-1, -1), (0, 0), (1, 1)],
    4: [(-1, -1), (1, -1), (-1, 1), (1, 1)],
    5: [(-1, -1), (1, -1), (0, 0), (-1, 1), (1, 1)],
    6: [(-1, -1), (1, -1), (-1, 0), (1, 0), (-1, 1), (1, 1)],
  };

  @override
  void draw(Canvas canvas) {
    for (final die in _dice) {
      final size = _side * (1 + die.height * (calm ? .12 : .32));
      canvas.save();
      canvas.translate(die.at.dx, die.at.dy);
      canvas.rotate(die.angle);
      canvas.drawPath(
        pill(
          Rect.fromCenter(
            center: Offset(die.height * 14, 6 + die.height * 26),
            width: _side,
            height: _side,
          ),
          _side * .2,
        ),
        Paint()..color = Colors.black.withValues(alpha: .2),
      );
      // A cube seen from above as it tips: one side narrows as another widens.
      final near = cos(die.tip) * size, far = sin(die.tip) * size;
      final left = -(near + far) / 2;
      if (die.tip != 0) {
        // Fills the notch where the two rounded sides meet.
        canvas.drawPath(
          pill(
            Rect.fromLTWH(left, -size / 2, near + far, size),
            min(min(near, far) / 2, size * .18),
          ),
          Paint()..color = shade(look.color(die.color), -.3),
        );
      }
      _drawSide(canvas, die, die.face, left, near, size);
      _drawSide(canvas, die, die.next, left + near, far, size);
      canvas.restore();
    }
  }

  void _drawSide(
    Canvas canvas,
    _Die die,
    int face,
    double left,
    double width,
    double size,
  ) {
    if (width < 3) return;
    final box = Rect.fromLTWH(left, -size / 2, width, size);
    final color = look.color(die.color);
    look.solid(
      canvas,
      pill(box, min(width / 2, size * .18)),
      color,
      lift: 0,
      light: die.tip != 0,
    );
    final pip = Paint()..color = look.on(color);
    for (final (x, y) in _pips[face]!) {
      canvas.drawOval(
        Rect.fromCenter(
          center: box.center + Offset(x * width * .26, y * size * .26),
          width: width * .18,
          height: size * .18,
        ),
        pip,
      );
    }
  }
}
