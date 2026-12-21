import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import 'toy_state.dart';

class Hammer extends StatefulWidget {
  const Hammer({super.key});

  @override
  State<Hammer> createState() => _HammerState();
}

class _Nail {
  _Nail(this.lean);

  /// How far in it is: 0 to 1.
  double depth = .08;
  double lean;
  double shake = 0;
}

/// Drive the nails in with taps. The note climbs until the last thunk.
class _HammerState extends ToyState<Hammer> {
  List<_Nail> _nails = [];
  int _board = 0;
  int _target = 0;

  /// 1 as the hammer lands, then 0 once it is raised again.
  double _drop = 0;
  double _x = 0;
  final _fingers = <int, ({int nail, double rise})>{};
  int? _pulling;

  /// 0 with the face down to hammer, 1 turned over with the claw down to pull.
  double _flip = 0;
  double _wait = 0;

  /// The old board sinking and a new one rising: 1 down to 0.
  double _swap = 0;
  final _dust = <(Offset, Offset, double)>[];

  double _top = 400;
  double _long = 120;

  @override
  String get semanticLabel =>
      'Tap a nail to hammer it in. Drag it up to pull it out.';

  @override
  void layout() {
    _top = size.height * (size.height > size.width ? .62 : .7);
    _long = min(size.height * .3, size.width * .46);
    final count = (size.width / max(84, _long * .62)).floor().clamp(3, 7);
    if (count != _nails.length) _fresh(count);
    _x = _place(_target);
  }

  void _fresh(int count) {
    _nails = [
      for (var i = 0; i < count; i++) _Nail((random.nextDouble() - .5) * .16),
    ];
    _target = count ~/ 2;
  }

  double _place(int i) => size.width * (i + .5) / _nails.length;

  /// The top of nail [i].
  Offset _head(int i) {
    final out = _long * (1 - _nails[i].depth);
    return Offset(_place(i) + sin(_nails[i].lean) * out, _top - out);
  }

  @override
  void down(int pointer, Offset at) {
    if (_swap > 0) return;
    final i = (at.dx / size.width * _nails.length).floor().clamp(
      0,
      _nails.length - 1,
    );
    _fingers[pointer] = (nail: i, rise: 0);
    _target = i;
    _x = _place(i);
    _drop = 1;
    final nail = _nails[i];
    if (nail.depth >= 1) {
      feel.play(Sfx.thud, buzz: Buzz.light, volume: .6);
      return wake();
    }
    nail
      ..depth = min(1, nail.depth + .16 + random.nextDouble() * .09)
      ..lean = nail.lean * .5 + (random.nextDouble() - .5) * .1
      ..shake = 1;
    if (nail.depth >= 1) {
      nail.lean = 0;
      for (var n = calm ? 8 : 0; n < 14; n++) {
        final way = -pi * (.1 + .8 * random.nextDouble());
        _dust.add((
          Offset(_x, _top),
          Offset.fromDirection(way, 90 + random.nextDouble() * 150),
          1,
        ));
      }
      feel.play(Sfx.thud, buzz: Buzz.heavy, pitch: 1.1);
      feel.play(Sfx.clack, buzz: Buzz.none, pitch: .8);
      if (_nails.every((nail) => nail.depth >= 1)) {
        _wait = .7;
        feel.play(Sfx.chime, buzz: Buzz.none, volume: .6);
      }
    } else {
      feel.play(Sfx.clink, buzz: Buzz.medium, pitch: .75 + nail.depth * .75);
    }
    wake();
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    final finger = _fingers[pointer];
    if (finger == null || _swap > 0) return;
    final rise = finger.rise - delta.dy;
    _fingers[pointer] = (nail: finger.nail, rise: rise);
    final nail = _nails[finger.nail];
    if (rise < 16 || delta.dy >= 0 || nail.depth <= 0) return;
    if (_pulling != finger.nail) {
      // The hammer turns over and the claw takes hold.
      feel.play(Sfx.clack, buzz: Buzz.light, pitch: 1.3, volume: .5);
    }
    _pulling = finger.nail;
    _target = finger.nail;
    _x = _place(_target);
    _wait = 0;
    final before = nail.depth;
    nail.depth = max(0, nail.depth + delta.dy / _long);
    if ((before * 9).floor() != (nail.depth * 9).floor()) {
      feel.play(Sfx.squeak, buzz: Buzz.light, pitch: 1.2 - nail.depth * .5);
    }
    if (nail.depth == 0) feel.play(Sfx.pop, buzz: Buzz.heavy);
    wake();
  }

  @override
  void up(int pointer) {
    final finger = _fingers.remove(pointer);
    if (finger?.nail == _pulling) _pulling = null;
    wake();
  }

  @override
  bool step(double dt) {
    var moving = false;
    if (_drop > 0 && _pulling == null) {
      _drop = max(0, _drop - dt * 6);
      moving = true;
    }
    final flip = _pulling == null ? 0.0 : 1.0;
    if (_flip != flip) {
      _flip = flip > _flip ? min(1, _flip + dt * 7) : max(0, _flip - dt * 7);
      moving = true;
    }
    for (final nail in _nails) {
      if (nail.shake < .02) {
        nail.shake = 0;
        continue;
      }
      nail.shake *= exp(-settle(9) * dt);
      moving = true;
    }
    for (var i = _dust.length - 1; i >= 0; i--) {
      final (at, speed, life) = _dust[i];
      _dust[i] = (
        at + speed * dt,
        speed + Offset(0, 620 * dt),
        life - dt * 1.9,
      );
      if (life <= 0) _dust.removeAt(i);
      moving = true;
    }
    if (_wait > 0) {
      _wait -= dt;
      if (_wait <= 0) {
        _wait = 0;
        _swap = 1;
      }
      moving = true;
    }
    if (_swap > 0) {
      final before = _swap;
      _swap = max(0, _swap - dt * 2);
      if (before > .5 && _swap <= .5) {
        _board++;
        _fresh(_nails.length);
        _x = _place(_target);
      }
      if (_swap == 0) feel.play(Sfx.thud, buzz: Buzz.medium, pitch: .9);
      moving = true;
    }
    return moving;
  }

  @override
  void draw(Canvas canvas) {
    // Turned over, the claw goes behind the nail and holds it under its head.
    if (_flip > .5) _drawHammer(canvas);
    canvas.save();
    if (_swap > 0) {
      final sunk = _swap > .5 ? (1 - _swap) * 2 : _swap * 2;
      canvas.translate(0, sunk * sunk * (size.height - _top + _long * 1.2));
    }
    for (var i = 0; i < _nails.length; i++) {
      _drawNail(canvas, i);
    }
    _drawBoard(canvas);
    canvas.restore();
    for (final (at, _, life) in _dust) {
      canvas.drawCircle(
        at,
        4.5 * life.clamp(0, 1),
        Paint()..color = const Color(0xFFC99B62),
      );
    }
    if (_flip <= .5) _drawHammer(canvas);
  }

  void _drawNail(Canvas canvas, int i) {
    final nail = _nails[i];
    final out = _long * (1 - nail.depth);
    final wide = _long * .075;
    const steel = Color(0xFF9AA5B5);
    canvas.save();
    canvas.translate(_place(i), _top);
    canvas.rotate(nail.lean + sin(nail.shake * 26) * nail.shake * .09);
    canvas.drawRect(
      Rect.fromLTRB(-wide / 2, -out, wide / 2, 8),
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFFDDE3EB), steel, Color(0xFF6A7484)],
        ).createShader(Rect.fromLTRB(-wide / 2, 0, wide / 2, 1)),
    );
    look.solid(
      canvas,
      pill(
        Rect.fromLTRB(
          -wide * 2.1,
          -out - wide * .5,
          wide * 2.1,
          -out + wide * .6,
        ),
        wide * .5,
      ),
      look.color(i),
      lift: 2,
    );
    canvas.restore();
  }

  void _drawBoard(Canvas canvas) {
    final woods = look.dark
        ? const [Color(0xFF8A6242), Color(0xFF75513A), Color(0xFF97704A)]
        : const [Color(0xFFE3B67C), Color(0xFFCB9460), Color(0xFFF0CB95)];
    final wood = woods[_board % woods.length];
    final beam = Rect.fromLTRB(
      -20,
      _top,
      size.width + 20,
      min(size.height - 26, _top + _long * 1.15),
    );
    look.solid(canvas, pill(beam, 12), wood, lift: 10, light: true);
    canvas.save();
    canvas.clipRect(beam);
    final grain = stroke(2.2, shade(wood, -.16));
    for (var line = 0; line < 5; line++) {
      final y = beam.top + beam.height * (line + .6) / 5.2;
      final path = Path()..moveTo(-20, y);
      for (var x = 0.0; x <= size.width + 40; x += 24) {
        path.lineTo(x, y + sin(x * .011 + line * 2.1 + _board) * 5);
      }
      canvas.drawPath(path, grain);
    }
    final knot = Offset(
      size.width * (.2 + .13 * (_board * 3 % 5)),
      beam.center.dy + 4,
    );
    for (final r in const [17.0, 10.0, 4.0]) {
      canvas.drawOval(
        Rect.fromCenter(center: knot, width: r * 2.6, height: r * 1.5),
        Paint()..color = shade(wood, r > 15 ? 0 : -.1),
      );
      canvas.drawOval(
        Rect.fromCenter(center: knot, width: r * 2.6, height: r * 1.5),
        grain,
      );
    }
    canvas.restore();
    // The nails that are in, seen as bright studs on the edge.
    for (var i = 0; i < _nails.length; i++) {
      if (_nails[i].depth < 1) continue;
      look.solid(
        canvas,
        pill(
          Rect.fromCenter(
            center: Offset(_place(i), _top + 1),
            width: _long * .31,
            height: _long * .07,
          ),
        ),
        look.color(i),
        lift: 1,
      );
    }
  }

  void _drawHammer(Canvas canvas) {
    final head = _swap > 0
        ? Offset(_x, _top - _long)
        : _head(_target.clamp(0, _nails.length - 1));
    final s = _long;
    // Turned over, every height is mirrored: 1 face down, -1 claw down.
    final turn = 1 - 2 * _flip;
    Rect box(double l, double t, double r, double b) =>
        Rect.fromLTRB(l, min(t * turn, b * turn), r, max(t * turn, b * turn));
    // Face down, the face rests on the nail. Claw down, the claw's tip hooks
    // under the nail's head, and the hammer rocks back as the nail comes out.
    final origin = head + Offset(-s * .14 * _flip, -s * (.36 + .03 * _flip));
    final nail = _nails[_target.clamp(0, _nails.length - 1)];
    final rock = _flip * (1 - nail.depth) * .3;
    final eased = 1 - _drop * _drop;
    final lift = (1 - _flip) * eased * (calm ? .3 : .55);
    canvas.save();
    // It swings about the hand, which is out along the handle.
    final hand = origin + Offset(s * 1.35, s * .16 * turn);
    canvas.translate(hand.dx, hand.dy);
    canvas.rotate(lift);
    canvas.translate(-hand.dx, -hand.dy);
    final tip = head + Offset(0, s * .07);
    canvas.translate(tip.dx, tip.dy);
    canvas.rotate(rock);
    canvas.translate(origin.dx - tip.dx, origin.dy - tip.dy);
    look.solid(
      canvas,
      pill(box(0, -s * .07, s * 1.6, s * .07)),
      look.color(1),
      lift: 5,
    );
    look.solid(
      canvas,
      pill(box(s * .95, -s * .09, s * 1.62, s * .09)),
      look.color(4),
      lift: 0,
    );
    // The claw curls back on top, the face is below.
    const steel = Color(0xFF8E99AA);
    look.solid(
      canvas,
      Path()
        ..moveTo(-s * .1, 0)
        ..quadraticBezierTo(-s * .12, -s * .34 * turn, s * .14, -s * .46 * turn)
        ..quadraticBezierTo(s * .05, -s * .24 * turn, s * .1, 0)
        ..close(),
      steel,
      lift: 2,
    );
    look.solid(
      canvas,
      pill(box(-s * .13, -s * .12, s * .13, s * .22), s * .04),
      steel,
      lift: 5,
    );
    look.solid(
      canvas,
      pill(box(-s * .16, s * .2, s * .16, s * .33), s * .04),
      shade(steel, .25),
      lift: 2,
    );
    canvas.restore();
  }
}
