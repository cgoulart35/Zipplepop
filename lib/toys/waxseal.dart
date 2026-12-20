import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import '../core/shapes.dart';
import 'toy_state.dart';

class WaxSeal extends StatefulWidget {
  const WaxSeal({super.key});

  @override
  State<WaxSeal> createState() => _WaxSealState();
}

class _Wax {
  _Wax(this.at, this.color, this.emblem, this.seed);

  final Offset at;
  final Color color;
  final double seed;
  Emblem emblem;
  double radius = 6;

  /// How deep the stamp has gone in: 0 to 1.
  double pressed = 0;

  /// Wobbles as wax is added or pushed about.
  double wobble = 0;
}

/// Pour a pool of wax, press the stamp in, and lift it off.
class _WaxSealState extends ToyState<WaxSeal> {
  static const _emblems = [
    Emblem.heart,
    Emblem.star,
    Emblem.paw,
    Emblem.moon,
    Emblem.crown,
    Emblem.flower,
  ];

  final _seals = <_Wax>[];
  final _pouring = <int, _Wax>{};
  final _stamping = <int, _Wax>{};
  final _since = <int, double>{};

  /// Stamps on their way back up, with how high they are.
  final _lifting = <(Offset, double)>[];
  int _next = 0;
  int _letter = 0;
  double _swap = 0;

  Rect _paper = Rect.zero;
  Rect _button = Rect.zero;
  double _most = 50;

  @override
  String get semanticLabel =>
      'Hold to pour some wax, then press the stamp into it.';

  @override
  void layout() {
    final before = _paper;
    _button = Rect.fromCenter(
      center: Offset(size.width / 2, size.height - 38),
      width: 150,
      height: 46,
    );
    final room = size.height - 92;
    final width = min(size.width - 36, room * 1.5);
    final height = min(room, width * 1.45);
    _paper = Rect.fromCenter(
      center: Offset(size.width / 2, 14 + room / 2),
      width: width,
      height: height,
    );
    _most = (_paper.shortestSide * .19).clamp(36.0, 84.0);
    // Seals stay where they were on the letter when the phone is turned.
    if (before.isEmpty) return;
    _pouring.clear();
    _stamping.clear();
    for (var i = 0; i < _seals.length; i++) {
      final old = _seals[i];
      _seals[i] =
          _Wax(
              _paper.topLeft +
                  Offset(
                    (old.at.dx - before.left) / before.width * _paper.width,
                    (old.at.dy - before.top) / before.height * _paper.height,
                  ),
              old.color,
              old.emblem,
              old.seed,
            )
            ..radius = min(old.radius, _most)
            ..pressed = old.pressed;
    }
  }

  @override
  void down(int pointer, Offset at) {
    if (_swap > 0) return;
    if (_seals.isNotEmpty && _button.inflate(6).contains(at)) {
      _swap = 1;
      _pouring.clear();
      _stamping.clear();
      feel.play(Sfx.zip, buzz: Buzz.heavy, pitch: .8);
      return wake();
    }
    for (final wax in _seals.reversed) {
      if ((wax.at - at).distance > wax.radius + 12) continue;
      if (wax.pressed > .9) {
        // Warm enough to stamp again with something else.
        wax
          ..pressed = .25
          ..emblem = _emblems[_next++ % _emblems.length];
      }
      _stamping[pointer] = wax;
      feel.play(Sfx.thud, buzz: Buzz.heavy, pitch: 1.05);
      return wake();
    }
    if (!_paper.deflate(20).contains(at)) {
      feel.play(Sfx.tick, buzz: Buzz.light);
      return wake();
    }
    final wax = _Wax(
      at,
      look.color(const [0, 4, 5, 3, 1, 2][_next % 6]),
      _emblems[_next % _emblems.length],
      random.nextDouble() * 6,
    );
    _next++;
    _seals.add(wax);
    if (_seals.length > 24) _seals.removeAt(0);
    _pouring[pointer] = wax;
    _since[pointer] = 0;
    feel.play(Sfx.splash, buzz: Buzz.light, pitch: .8, volume: .35);
    wake();
  }

  @override
  void up(int pointer) {
    final wax = _pouring.remove(pointer);
    if (wax != null && wax.radius < _most * .5) {
      // One drop still spreads far enough to stamp.
      wax.wobble = 1;
    }
    final stamped = _stamping.remove(pointer);
    if (stamped != null) {
      _lifting.add((stamped.at, 0));
      stamped.wobble = .7;
      feel.play(Sfx.peel, buzz: Buzz.tick);
      feel.play(Sfx.pop, buzz: Buzz.medium, pitch: .85);
    }
    wake();
  }

  @override
  bool step(double dt) {
    var moving = _pouring.isNotEmpty;
    for (final MapEntry(key: pointer, value: wax) in _pouring.entries) {
      if (wax.radius < _most) {
        wax.radius = min(
          _most,
          wax.radius + dt * _most * 18 / (wax.radius + 14),
        );
        final wait = _since[pointer]! + dt;
        _since[pointer] = wait;
        if (wait > .16) {
          _since[pointer] = 0;
          wax.wobble = max(wax.wobble, .5);
          feel.play(
            Sfx.bead,
            buzz: Buzz.tick,
            volume: .55,
            pitch: 1.1 - wax.radius / _most * .5,
          );
        }
      }
    }
    for (final wax in _seals) {
      if (!_pouring.containsValue(wax) && wax.radius < _most * .5) {
        wax.radius = min(_most * .5, wax.radius + dt * _most * 1.5);
        moving = true;
      }
      if (wax.wobble > .02) {
        wax.wobble *= exp(-settle(4) * dt);
        moving = true;
      } else {
        wax.wobble = 0;
      }
    }
    for (final wax in _stamping.values) {
      if (wax.pressed >= 1) continue;
      final before = wax.pressed;
      wax.pressed = min(1, wax.pressed + dt * 3.2);
      // It gives way softly, then stops.
      if (before < .5 && wax.pressed >= .5) {
        feel.play(Sfx.rub, buzz: Buzz.light, pitch: .7);
      }
      if (wax.pressed >= 1) feel.play(Sfx.click, buzz: Buzz.heavy, pitch: .8);
      moving = true;
    }
    for (var i = _lifting.length - 1; i >= 0; i--) {
      final (at, high) = _lifting[i];
      _lifting[i] = (at, high + dt * 3.4);
      if (high > 1) _lifting.removeAt(i);
      moving = true;
    }
    if (_swap > 0) {
      final before = _swap;
      _swap = max(0, _swap - dt * 2);
      if (before > .5 && _swap <= .5) {
        _seals.clear();
        _letter++;
      }
      if (_swap == 0) feel.play(Sfx.thud, buzz: Buzz.light, volume: .6);
      moving = true;
    }
    return moving;
  }

  @override
  void draw(Canvas canvas) {
    canvas.save();
    if (_swap > 0) {
      final out = _swap > .5 ? (1 - _swap) * 2 : -_swap * 2;
      canvas.translate(out * out.abs() * (size.width + 30), 0);
    }
    _drawLetter(canvas);
    for (final wax in _seals) {
      _drawWax(canvas, wax);
    }
    canvas.restore();
    for (final wax in _pouring.values) {
      _drawStick(canvas, wax);
    }
    for (final wax in _stamping.values) {
      _drawStamp(canvas, wax.at, wax.radius, (1 - wax.pressed) * .12);
    }
    for (final (at, high) in _lifting) {
      _drawStamp(canvas, at, _most, high * 1.2);
    }
    if (_seals.isNotEmpty && _swap == 0) {
      look.button(canvas, _button, 'New letter', look.color(4));
    }
  }

  void _drawLetter(Canvas canvas) {
    final papers = look.dark
        ? const [Color(0xFFE9DFC8), Color(0xFFD9DEEA), Color(0xFFE8D3D3)]
        : const [Color(0xFFFFF8E7), Color(0xFFF1F5FF), Color(0xFFFFF0F1)];
    final paper = papers[_letter % papers.length];
    look.solid(canvas, pill(_paper, 14), paper, lift: 7);
    canvas.save();
    canvas.clipPath(pill(_paper, 14));
    final fold = shade(paper, -.14);
    final middle = Offset(_paper.center.dx, _paper.top + _paper.height * .5);
    for (final corner in [_paper.bottomLeft, _paper.bottomRight]) {
      canvas.drawLine(corner, middle, stroke(2, fold));
    }
    final flap = Path()
      ..moveTo(_paper.left - 4, _paper.top - 4)
      ..lineTo(middle.dx - 16, middle.dy + 4)
      ..quadraticBezierTo(
        middle.dx,
        middle.dy + 18,
        middle.dx + 16,
        middle.dy + 4,
      )
      ..lineTo(_paper.right + 4, _paper.top - 4)
      ..close();
    canvas.drawPath(
      flap.shift(const Offset(0, 5)),
      Paint()..color = Colors.black.withValues(alpha: .1),
    );
    canvas.drawPath(flap, Paint()..color = shade(paper, -.035));
    canvas.drawPath(flap, stroke(2, fold));
    canvas.restore();
  }

  Path _blob(_Wax wax, double radius) {
    final points = <Offset>[];
    for (var i = 0; i < 40; i++) {
      final way = i * pi / 20;
      final edge =
          1 +
          .045 * sin(way * 2 + wax.seed) +
          .035 * sin(way * 3 - wax.seed * 2) +
          .02 * sin(way * 7 + wax.seed * 3) +
          .05 * wax.wobble * sin(way * 4 + wax.wobble * 14);
      points.add(wax.at + Offset.fromDirection(way, radius * edge));
    }
    return Path()..addPolygon(points, true);
  }

  void _drawWax(Canvas canvas, _Wax wax) {
    // Pressing pushes the wax outwards.
    final radius = wax.radius * (1 + .13 * wax.pressed);
    look.solid(canvas, _blob(wax, radius), wax.color, lift: 5);
    canvas.drawArc(
      Rect.fromCircle(center: wax.at, radius: radius * .84),
      -2.7,
      .8,
      false,
      stroke(radius * .07, Colors.white.withValues(alpha: .55)),
    );
    if (wax.pressed <= 0) return;
    final deep = wax.pressed;
    final dish = disc(wax.at, radius * .7);
    canvas.drawPath(
      dish,
      Paint()..color = shade(wax.color, -.17).withValues(alpha: deep),
    );
    final ring = Rect.fromCircle(center: wax.at, radius: radius * .7);
    canvas.drawArc(
      ring,
      pi * .8,
      pi * .95,
      false,
      stroke(radius * .06, shade(wax.color, -.45).withValues(alpha: .7 * deep)),
    );
    canvas.drawArc(
      ring,
      -pi * .2,
      pi * .95,
      false,
      stroke(radius * .06, shade(wax.color, .5).withValues(alpha: .7 * deep)),
    );
    // The picture stands up out of the dish.
    final by = radius * .03;
    final size = radius * .43;
    for (final (shift, color) in [
      (by, shade(wax.color, -.45)),
      (-by, shade(wax.color, .55)),
      (0.0, shade(wax.color, .08)),
    ]) {
      canvas.drawPath(
        wax.emblem.at(wax.at.translate(shift, shift), size),
        Paint()..color = color.withValues(alpha: deep),
      );
    }
  }

  void _drawStick(Canvas canvas, _Wax wax) {
    final tip = wax.at.translate(_most * .5, -_most * 2.3);
    canvas.drawLine(tip, wax.at, stroke(9, shade(wax.color, -.12)));
    canvas.drawLine(
      tip.translate(-2, 0),
      wax.at.translate(-2, 0),
      stroke(2.5, Colors.white.withValues(alpha: .45)),
    );
    canvas.save();
    canvas.translate(tip.dx, tip.dy);
    canvas.rotate(.45);
    look.solid(
      canvas,
      pill(
        Rect.fromLTRB(-_most * .2, -_most * 2.6, _most * .2, _most * .08),
        _most * .1,
      ),
      wax.color,
      lift: 6,
    );
    canvas.restore();
  }

  /// The stamp, from above: [high] lifts it towards the player.
  void _drawStamp(Canvas canvas, Offset at, double radius, double high) {
    final fade = (1.25 - high).clamp(0.0, 1.0);
    final big = radius * (1 + high * .5);
    final up = at.translate(0, -high * radius * 1.6);
    canvas.saveLayer(
      null,
      Paint()..color = Colors.white.withValues(alpha: fade),
    );
    canvas.drawCircle(
      at.translate(0, 8 + high * 40),
      big * .8,
      Paint()..color = Colors.black.withValues(alpha: .22 / (1 + high)),
    );
    look.circle(canvas, up, big * .8, const Color(0xFFD9A93F), lift: 0);
    look.circle(
      canvas,
      up.translate(0, -radius * .22),
      big * .56,
      look.color(1),
      lift: 5,
    );
    look.circle(
      canvas,
      up.translate(0, -radius * .42),
      big * .4,
      shade(look.color(1), .12),
      lift: 4,
    );
    canvas.restore();
  }
}
