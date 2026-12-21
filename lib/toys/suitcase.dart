import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import '../core/shapes.dart';
import 'toy_state.dart';

class Suitcase extends StatefulWidget {
  const Suitcase({super.key});

  @override
  State<Suitcase> createState() => _SuitcaseState();
}

class _Thing {
  _Thing(this.kind, this.slot, this.color, this.lean);

  final int kind;
  final int slot;
  final Color color;
  final double lean;
  Offset at = Offset.zero;
  Offset from = Offset.zero;
  int? finger;

  /// On its way into the case from 0, and packed at 1. Null while it's out.
  double? going;
}

/// Pack it, squash the lid down, and snap both latches.
class _SuitcaseState extends ToyState<Suitcase> {
  static final _kinds = _pictures.length;

  List<_Thing> _things = [];
  int _case = 0;

  /// The lid: 0 is open, 1 is closed.
  double _lid = 0;
  double _lidSpeed = 0;
  int? _lidFinger;

  /// How far the stuffing holds a closed lid up: 1 down to 0.
  double _puff = 1;
  final _pressing = <int>{};
  final _latched = [false, false];
  final _snap = [0.0, 0.0];
  double _wiggle = 0;

  /// The old case leaving and a new one arriving: 1 down to 0.
  double _swap = 0;

  Rect _tray = Rect.zero;
  Rect _room = Rect.zero;
  double _big = 40;

  bool get _packed => _things.every((thing) => thing.going == 1);
  bool get _shut => _lid >= 1;

  @override
  String get semanticLabel =>
      'Tap things to pack them, pull the lid down, then press the latches.';

  @override
  void layout() {
    final w = size.width, h = size.height;
    double wide;
    Offset middle;
    if (h >= w) {
      wide = min(w * .84, h * .42);
      final tall = wide * .68;
      final top = (h - tall * 2 - wide * .62) * .3;
      middle = Offset(w / 2, top + tall * 1.5);
      _room = Rect.fromLTRB(14, middle.dy + tall * .62, w - 14, h - 14);
    } else {
      wide = min(w * .46, (h - 48) / 2 / .68);
      final tall = wide * .68;
      middle = Offset(w * .29, (h - tall * 2) / 2 - 8 + tall * 1.5);
      _room = Rect.fromLTRB(middle.dx + wide * .62, 14, w - 14, h - 14);
    }
    _tray = Rect.fromCenter(center: middle, width: wide, height: wide * .68);
    _big = min(wide * .145, min(_room.width / 6.6, _room.height / 4.4));
    if (_things.isEmpty) _things = _fresh();
    _scatter();
  }

  List<_Thing> _fresh() {
    final kinds = [for (var i = 0; i < _kinds; i++) i]..shuffle(random);
    final slots = [for (var i = 0; i < 6; i++) i]..shuffle(random);
    return [
      for (var i = 0; i < 6; i++)
        _Thing(
          kinds[i],
          slots[i],
          look.color(i + _case),
          (random.nextDouble() - .5) * .7,
        ),
    ];
  }

  void _scatter() {
    for (var i = 0; i < _things.length; i++) {
      final thing = _things[i];
      thing
        ..finger = null
        ..at = Offset(
          _room.left + _room.width * (i % 3 + .5) / 3,
          _room.top + _room.height * (i ~/ 3 + .5) / 2,
        );
    }
  }

  Offset _slot(int i) => Offset(
    _tray.left + _tray.width * (.5 + (i % 3 - 1) * .295),
    _tray.top + _tray.height * (.5 + (i ~/ 3 - .5) * .44),
  );

  Offset _latch(int i) => Offset(
    _tray.center.dx + (i == 0 ? -1 : 1) * _tray.width * .27,
    _tray.bottom - _tray.height * .03,
  );

  @override
  void down(int pointer, Offset at) {
    if (_swap > 0) return;
    if (_shut) {
      _pressing.add(pointer);
      for (var i = 0; i < 2; i++) {
        if ((_latch(i) - at).distance < _tray.width * .15) return _press(i);
      }
      feel.play(Sfx.thud, buzz: Buzz.medium, volume: .6, pitch: 1.2);
      return wake();
    }
    _Thing? near;
    for (final thing in _things) {
      if (thing.going != null || thing.finger != null) continue;
      final gap = (thing.at - at).distance;
      if (gap < _big * 1.9 &&
          gap < (near == null ? 999 : (near.at - at).distance)) {
        near = thing;
      }
    }
    if (near != null) {
      near.finger = pointer;
      feel.play(Sfx.pop, buzz: Buzz.light, pitch: 1.1);
    } else {
      feel.play(Sfx.tick, buzz: Buzz.light);
      if (_packed) _lidFinger = pointer;
    }
    wake();
  }

  void _press(int i) {
    _snap[i] = 1;
    if (_latched[i]) {
      _latched[i] = false;
      feel.play(Sfx.click, buzz: Buzz.medium, pitch: .9);
    } else if (_puff > .35) {
      // Still too full. It won't reach.
      feel.play(Sfx.boing, buzz: Buzz.medium, volume: .6);
    } else {
      _latched[i] = true;
      feel.play(Sfx.clack, buzz: Buzz.heavy, pitch: i == 0 ? 1 : 1.15);
      if (_latched[1 - i]) {
        _wiggle = 1;
        feel.play(Sfx.fanfare, buzz: Buzz.none, volume: .6);
      }
    }
    wake();
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    for (final thing in _things) {
      if (thing.finger == pointer) thing.at += delta;
    }
    if (pointer == _lidFinger && !_shut) {
      final before = _lid;
      _lid = (_lid + delta.dy / (_tray.height * 1.5)).clamp(0, 1);
      _lidSpeed = 0;
      if ((before * 7).floor() != (_lid * 7).floor()) {
        feel.play(Sfx.tick, buzz: Buzz.tick, pitch: .7 + _lid * .4);
      }
      if (_shut) _slam();
    }
    wake();
  }

  void _slam() {
    _lid = 1;
    _lidSpeed = 0;
    _lidFinger = null;
    _puff = 1;
    feel.play(Sfx.thud, buzz: Buzz.heavy, pitch: .9);
  }

  @override
  void up(int pointer) {
    for (final thing in _things) {
      if (thing.finger != pointer) continue;
      thing
        ..finger = null
        ..from = thing.at
        ..going = 0;
      feel.play(Sfx.zip, buzz: Buzz.none, volume: .4, pitch: 1.2);
    }
    if (pointer == _lidFinger) _lidFinger = null;
    if (_pressing.remove(pointer) && _puff > .35 && _pressing.isEmpty) {
      feel.play(Sfx.boing, buzz: Buzz.light, volume: .35, pitch: 1.2);
    }
    wake();
  }

  @override
  bool step(double dt) {
    var moving = false;
    for (final thing in _things) {
      final going = thing.going;
      if (going == null || going == 1) continue;
      moving = true;
      thing.going = min(1, going + dt * 3.6);
      final t = thing.going!;
      final to = _slot(thing.slot);
      thing.at =
          Offset.lerp(thing.from, to, 1 - (1 - t) * (1 - t))! -
          Offset(0, sin(t * pi) * _big * 1.4);
      if (t == 1) {
        feel.play(
          Sfx.thud,
          buzz: Buzz.medium,
          pitch: 1.1 + thing.slot * .07,
          volume: .8,
        );
        if (_packed) feel.play(Sfx.chime, buzz: Buzz.none, volume: .35);
      }
    }
    // A lid that isn't held falls the way it leans.
    if (!_shut && _lid > 0 && _lidFinger == null) {
      _lidSpeed += (_lid > .45 ? 1 : -1) * dt * 9;
      _lid += _lidSpeed * dt;
      if (_lid >= 1) {
        _slam();
      } else if (_lid <= 0) {
        _lid = 0;
        _lidSpeed = 0;
        feel.play(Sfx.thud, buzz: Buzz.light, volume: .5);
      }
      moving = true;
    }
    if (_shut) {
      final done = _latched[0] || _latched[1];
      final before = _puff;
      if (_pressing.isNotEmpty || done) {
        _puff = max(0, _puff - dt * 2.6);
        if (before > .35 && _puff <= .35) {
          feel.play(Sfx.click, buzz: Buzz.heavy, pitch: .7);
        }
      } else if (_puff > .35) {
        // Let go too soon, and the clothes push it back up.
        _puff = min(1, _puff + dt * 5);
      }
      if (_puff != before) moving = true;
    }
    for (var i = 0; i < 2; i++) {
      if (_snap[i] > 0) {
        _snap[i] = max(0, _snap[i] - dt * 5);
        moving = true;
      }
    }
    if (_wiggle > 0) {
      _wiggle = max(0, _wiggle - dt * 1.6);
      if (_wiggle == 0 && _latched[0] && _latched[1]) {
        _swap = 1;
        feel.play(Sfx.zip, buzz: Buzz.medium, pitch: .8);
      }
      moving = true;
    }
    if (_swap > 0) {
      final before = _swap;
      _swap = max(0, _swap - dt * 1.6);
      if (before > .5 && _swap <= .5) {
        _case++;
        _lid = 0;
        _puff = 1;
        _latched.fillRange(0, 2, false);
        _pressing.clear();
        _things = _fresh();
        _scatter();
      }
      if (_swap == 0) feel.play(Sfx.thud, buzz: Buzz.medium);
      moving = true;
    }
    return moving;
  }

  @override
  void draw(Canvas canvas) {
    canvas.save();
    if (_swap > 0) {
      final out = _swap > .5 ? (1 - _swap) * 2 : -_swap * 2;
      canvas.translate(out * out.abs() * (size.width + _tray.width * .4), 0);
    }
    if (_wiggle > 0 && !calm) {
      canvas.translate(_tray.center.dx, _tray.bottom);
      canvas.rotate(sin(_wiggle * 22) * .035 * _wiggle);
      canvas.translate(-_tray.center.dx, -_tray.bottom);
    }
    _drawCase(canvas);
    for (final thing in _things) {
      if (thing.going == 1) _drawThing(canvas, thing);
    }
    _drawLid(canvas);
    canvas.restore();
    for (final thing in _things) {
      if (thing.going != 1) _drawThing(canvas, thing);
    }
  }

  Color get _outside => look.color(const [4, 0, 3, 5, 1][_case % 5]);
  Color get _lining => Color.lerp(
    look.color(const [2, 4, 1, 2, 5][_case % 5]),
    Colors.white,
    look.dark ? .2 : .55,
  )!;

  void _drawCase(Canvas canvas) {
    final round = _tray.width * .07;
    // The handle folds out at the front.
    final grip = Rect.fromCenter(
      center: _tray.bottomCenter.translate(0, _tray.height * .05),
      width: _tray.width * .27,
      height: _tray.height * .17,
    );
    canvas.drawPath(
      pill(grip, grip.height * .45),
      stroke(_tray.height * .065, shade(_outside, -.35)),
    );
    look.solid(canvas, pill(_tray, round), _outside, lift: 8);
    final inside = _tray.deflate(_tray.width * .035);
    look.recess(canvas, pill(inside, round * .7));
    canvas.drawPath(
      pill(inside.deflate(3), round * .65),
      Paint()..color = _lining,
    );
    canvas.save();
    canvas.clipPath(pill(inside.deflate(3), round * .65));
    final dot = Paint()..color = shade(_lining, -.09);
    final gap = _tray.width * .075;
    for (var y = 0; y < 9; y++) {
      for (var x = 0; x < 15; x++) {
        canvas.drawCircle(
          inside.topLeft + Offset((x + (y.isOdd ? .5 : 0)) * gap, y * gap),
          gap * .1,
          dot,
        );
      }
    }
    canvas.restore();
  }

  void _drawLid(Canvas canvas) {
    // Seen from above, a turning lid gets short, then long again.
    final lean = -cos(_lid * pi);
    final bulge = _shut ? _puff : 1.0;
    final round = _tray.width * .07;
    final lifted = sin(_lid * pi);
    canvas.save();
    canvas.translate(_tray.center.dx, _tray.top);
    final wide = 1 + .1 * lifted + (_shut ? .035 * bulge : 0);
    canvas.scale(
      wide,
      (lean.abs() < .03 ? .03 * lean.sign : lean) *
          (_shut ? 1 + .04 * bulge : 1),
    );
    final box = Rect.fromLTWH(-_tray.width / 2, 0, _tray.width, _tray.height);
    if (_shut && _puff > .05) {
      // A sleeve sticks out while it's overfull.
      for (final (x, i) in [(-.5, 0), (.5, 3)]) {
        look.solid(
          canvas,
          pill(
            Rect.fromCenter(
              center: Offset(x * _tray.width, _tray.height * (.4 + i * .1)),
              width: _tray.width * .1 * bulge,
              height: _tray.height * .13,
            ),
          ),
          look.color(i + _case),
          lift: 2,
        );
      }
    }
    look.solid(
      canvas,
      pill(box, round),
      _outside,
      lift: lean > 0 ? 6 + 10 * bulge : 5,
    );
    if (lean <= 0) {
      final inside = box.deflate(_tray.width * .035);
      canvas.drawPath(pill(inside, round * .7), Paint()..color = _lining);
      // A net pocket in the lid.
      final net = stroke(2, shade(_lining, -.18));
      final pocket = Rect.fromLTRB(
        inside.left + 14,
        inside.top + inside.height * .1,
        inside.right - 14,
        inside.top + inside.height * .55,
      );
      canvas.save();
      canvas.clipPath(pill(pocket, 10));
      for (var x = -10; x < 24; x++) {
        final at = pocket.left + x * 18.0;
        canvas.drawLine(
          Offset(at, pocket.top),
          Offset(at + pocket.height, pocket.bottom),
          net,
        );
        canvas.drawLine(
          Offset(at, pocket.bottom),
          Offset(at + pocket.height, pocket.top),
          net,
        );
      }
      canvas.restore();
      canvas.drawPath(pill(pocket, 10), stroke(3, shade(_lining, -.25)));
    } else {
      _drawOutside(canvas, box);
    }
    canvas.restore();
    if (_shut) {
      for (var i = 0; i < 2; i++) {
        _drawLatch(canvas, i);
      }
    }
  }

  void _drawOutside(Canvas canvas, Rect box) {
    final strap = shade(_outside, -.3);
    for (final side in const [-1, 1]) {
      look.solid(
        canvas,
        Path()..addRect(
          Rect.fromCenter(
            center: Offset(side * box.width * .27, box.center.dy),
            width: box.width * .085,
            height: box.height,
          ),
        ),
        strap,
        lift: 0,
      );
    }
    // Stickers from everywhere it has been.
    for (final (x, y, emblem, i, turn) in const [
      (0.0, .32, Emblem.star, 2, .2),
      (-.39, .7, Emblem.flower, 1, -.3),
      (.39, .34, Emblem.heart, 5, .25),
      (.02, .68, Emblem.moon, 3, -.2),
      (-.4, .28, Emblem.paw, 4, .1),
    ]) {
      final at = Offset(x * box.width, y * box.height);
      final r = box.height * .12;
      canvas.drawCircle(at, r, Paint()..color = const Color(0xFFFFFBF0));
      canvas.drawCircle(at, r * .88, Paint()..color = look.color(i + _case));
      canvas.drawPath(
        emblem.at(at, r * .6, turn),
        Paint()..color = const Color(0xFFFFFBF0),
      );
    }
  }

  void _drawLatch(Canvas canvas, int i) {
    final at = _latch(i);
    final s = _tray.width * .075;
    const brass = Color(0xFFF2C14E);
    look.solid(
      canvas,
      pill(Rect.fromCenter(center: at, width: s * 1.7, height: s * 2), s * .3),
      shade(brass, -.12),
      lift: 3,
    );
    // The tongue stands out until it is snapped down.
    final open = _latched[i] ? _snap[i] * .15 : 1 - _snap[i] * .3;
    look.solid(
      canvas,
      pill(
        Rect.fromCenter(
          center: at.translate(0, s * (.1 + .75 * open)),
          width: s * 1.05,
          height: s * (1.2 + .25 * open),
        ),
        s * .25,
      ),
      _latched[i] ? look.color(3) : brass,
      lift: 1 + 4 * open,
    );
  }

  void _drawThing(Canvas canvas, _Thing thing) {
    final t = thing.going ?? 0;
    final held = thing.finger != null;
    canvas.save();
    canvas.translate(thing.at.dx, thing.at.dy);
    canvas.rotate(thing.lean * (1 - t));
    final fit = min(_tray.width * .137, _tray.height * .205);
    final s = (_big * 1.12 * (1 - t) + fit * t) * (held ? 1.12 : 1);
    _pictures[thing.kind](canvas, look, thing.color, s, held ? 9 : 4 - t * 2);
    canvas.restore();
  }

  /// Each thing drawn about the origin, reaching [s] each way.
  static final _pictures =
      <void Function(Canvas, Look, Color, double s, double lift)>[
        // A T-shirt, folded out flat.
        (canvas, look, color, s, lift) {
          look.solid(
            canvas,
            Path()..addPolygon([
              Offset(-s * .4, -s * .85),
              Offset(-s * .18, -s * .68),
              Offset(s * .18, -s * .68),
              Offset(s * .4, -s * .85),
              Offset(s, -s * .45),
              Offset(s * .78, -s * .02),
              Offset(s * .56, -s * .16),
              Offset(s * .56, s * .88),
              Offset(-s * .56, s * .88),
              Offset(-s * .56, -s * .16),
              Offset(-s * .78, -s * .02),
              Offset(-s, -s * .45),
            ], true),
            color,
            lift: lift,
          );
          canvas.drawPath(
            Emblem.star.at(Offset(0, s * .16), s * .3),
            Paint()..color = look.on(color).withValues(alpha: .85),
          );
        },
        // A pair of flip-flops.
        (canvas, look, color, s, lift) {
          for (final side in const [-1, 1]) {
            canvas.save();
            canvas.translate(side * s * .46, 0);
            canvas.rotate(side * .08);
            look.solid(
              canvas,
              pill(
                Rect.fromCenter(
                  center: Offset.zero,
                  width: s * .72,
                  height: s * 1.85,
                ),
              ),
              color,
              lift: lift,
            );
            canvas.drawPath(
              Path()
                ..moveTo(-s * .27, s * .12)
                ..quadraticBezierTo(-s * .12, -s * .4, 0, -s * .52)
                ..quadraticBezierTo(s * .12, -s * .4, s * .27, s * .12),
              stroke(s * .12, look.on(color).withValues(alpha: .8)),
            );
            canvas.restore();
          }
        },
        // A sun hat.
        (canvas, look, color, s, lift) {
          look.circle(canvas, Offset.zero, s * .98, color, lift: lift);
          look.circle(
            canvas,
            Offset.zero,
            s * .56,
            shade(color, -.28),
            lift: 0,
            light: true,
          );
          look.circle(
            canvas,
            Offset(0, -s * .03),
            s * .47,
            shade(color, .12),
            lift: 0,
          );
        },
        // A book.
        (canvas, look, color, s, lift) {
          final box = Rect.fromCenter(
            center: Offset.zero,
            width: s * 1.5,
            height: s * 1.86,
          );
          look.solid(canvas, pill(box, s * .12), color, lift: lift);
          canvas.drawLine(
            box.topLeft + Offset(s * .24, s * .06),
            box.bottomLeft + Offset(s * .24, -s * .06),
            stroke(s * .06, shade(color, -.3)),
          );
          canvas.drawPath(
            Emblem.moon.at(Offset(s * .12, -s * .1), s * .38, -.4),
            Paint()..color = look.on(color).withValues(alpha: .85),
          );
        },
        // A camera.
        (canvas, look, color, s, lift) {
          look.solid(
            canvas,
            pill(Rect.fromLTRB(-s * .36, -s * .82, s * .36, 0), s * .16),
            shade(color, -.2),
            lift: 1,
          );
          look.solid(
            canvas,
            pill(Rect.fromLTRB(-s * .96, -s * .58, s * .96, s * .7), s * .22),
            color,
            lift: lift,
          );
          look.circle(
            canvas,
            Offset(0, s * .07),
            s * .46,
            const Color(0xFF3A4152),
            lift: 1,
          );
          look.circle(
            canvas,
            Offset(0, s * .07),
            s * .28,
            const Color(0xFF7FB6E8),
            lift: 0,
          );
          canvas.drawCircle(
            Offset(-s * .1, -s * .04),
            s * .08,
            Paint()..color = Colors.white,
          );
        },
        // A teddy bear's head.
        (canvas, look, color, s, lift) {
          const fur = Color(0xFFC08A55);
          for (final side in const [-1, 1]) {
            look.circle(
              canvas,
              Offset(side * s * .62, -s * .58),
              s * .32,
              fur,
              lift: lift,
            );
          }
          look.circle(canvas, Offset(0, s * .06), s * .86, fur, lift: lift);
          look.circle(
            canvas,
            Offset(0, s * .36),
            s * .37,
            const Color(0xFFF2D7AE),
            lift: 0,
          );
          final dark = Paint()..color = const Color(0xFF3B2A22);
          canvas.drawCircle(Offset(-s * .33, -s * .08), s * .09, dark);
          canvas.drawCircle(Offset(s * .33, -s * .08), s * .09, dark);
          canvas.drawOval(
            Rect.fromCenter(
              center: Offset(0, s * .24),
              width: s * .24,
              height: s * .16,
            ),
            dark,
          );
        },
        // Rolled-up socks.
        (canvas, look, color, s, lift) {
          look.circle(canvas, Offset.zero, s * .84, color, lift: lift);
          canvas.drawArc(
            Rect.fromCircle(center: Offset.zero, radius: s * .52),
            .4,
            4.6,
            false,
            stroke(s * .13, look.on(color).withValues(alpha: .55)),
          );
          canvas.drawArc(
            Rect.fromCircle(center: Offset(s * .03, 0), radius: s * .22),
            2.4,
            4.2,
            false,
            stroke(s * .13, look.on(color).withValues(alpha: .55)),
          );
        },
        // Sunglasses.
        (canvas, look, color, s, lift) {
          canvas.drawLine(
            Offset(-s * .3, -s * .1),
            Offset(s * .3, -s * .1),
            stroke(s * .16, color),
          );
          for (final side in const [-1, 1]) {
            final lens = Rect.fromCenter(
              center: Offset(side * s * .52, 0),
              width: s * .92,
              height: s * .84,
            );
            look.solid(canvas, pill(lens, s * .3), color, lift: lift);
            canvas.drawPath(
              pill(lens.deflate(s * .12), s * .22),
              Paint()..color = const Color(0xFF2C3346),
            );
            canvas.drawLine(
              lens.center + Offset(-s * .2, s * .06),
              lens.center + Offset(-s * .02, -s * .2),
              stroke(s * .07, Colors.white.withValues(alpha: .7)),
            );
          }
        },
        // A rubber duck.
        (canvas, look, color, s, lift) {
          const yellow = Color(0xFFFFCF33);
          look.solid(
            canvas,
            Path()
              ..moveTo(-s * .95, -s * .12)
              ..quadraticBezierTo(-s * .5, s * .12, -s * .2, 0)
              ..lineTo(s * .7, s * .05)
              ..quadraticBezierTo(s * .85, s * .85, 0, s * .86)
              ..quadraticBezierTo(-s * .9, s * .86, -s * .95, -s * .12),
            yellow,
            lift: lift,
          );
          look.circle(
            canvas,
            Offset(s * .28, -s * .3),
            s * .48,
            yellow,
            lift: lift * .6,
          );
          look.solid(
            canvas,
            pill(Rect.fromLTRB(s * .62, -s * .34, s * 1.05, -s * .1)),
            const Color(0xFFFF8A2B),
            lift: 1,
          );
          canvas.drawCircle(
            Offset(s * .4, -s * .42),
            s * .08,
            Paint()..color = const Color(0xFF3B2A22),
          );
        },
        // A wash bag with a zip.
        (canvas, look, color, s, lift) {
          final bag = Rect.fromCenter(
            center: Offset(0, s * .05),
            width: s * 1.9,
            height: s * 1.3,
          );
          look.solid(canvas, pill(bag, s * .3), color, lift: lift);
          canvas.drawLine(
            Offset(-s * .72, -s * .3),
            Offset(s * .72, -s * .3),
            stroke(s * .1, shade(color, -.35)),
          );
          look.circle(
            canvas,
            Offset(s * .5, -s * .3),
            s * .13,
            const Color(0xFFF2C14E),
            lift: 1,
          );
          canvas.drawPath(
            Emblem.drop.at(Offset(0, s * .25), s * .28),
            Paint()..color = look.on(color).withValues(alpha: .8),
          );
        },
      ];
}
