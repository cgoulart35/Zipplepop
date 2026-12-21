import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import 'toy_state.dart';

class Hedgehog extends StatefulWidget {
  const Hedgehog({super.key});

  @override
  State<Hedgehog> createState() => _HedgehogState();
}

/// Stroke it gently from nose to tail. Too rough and it curls into a ball.
class _HedgehogState extends ToyState<Hedgehog> {
  /// Happy from being stroked, 0 to 1: eyes close and spines lie flat.
  double _content = 0;
  double _upset = 0;

  /// Rolled up into a ball, 0 to 1, and how long it stays that way.
  double _curl = 0;
  double _hide = 0;
  double _sniff = 0;
  double _sinceSnuffle = 0;
  final _stroking = <int>{};

  Offset _center = Offset.zero;
  double _size = 100;

  @override
  String get semanticLabel =>
      'Stroke its back gently from head to tail. Too rough and it curls up.';

  @override
  void layout() {
    _size = min(size.width * .36, size.height * .26);
    _center = Offset(size.width / 2 - _size * .15, size.height * .55);
  }

  Offset get _nose => _center + Offset(_size * 1.35 * (1 - _curl), _size * .25);

  bool _onBack(Offset at) {
    final d = at - _center;
    final x = d.dx / (_size * 1.25), y = d.dy / (_size * .95);
    return x * x + y * y < 1.2 && d.dy < _size * .4;
  }

  @override
  void down(int pointer, Offset at) {
    if (_curl > .5) {
      feel.play(Sfx.shake, buzz: Buzz.light, volume: .3, pitch: 1.3);
      return wake();
    }
    if ((at - _nose).distance < _size * .35) {
      _sniff = 1;
      feel.play(Sfx.rub, buzz: Buzz.light, pitch: 2.0, volume: .3);
      return wake();
    }
    if (_onBack(at)) {
      _stroking.add(pointer);
      feel.play(Sfx.rub, buzz: Buzz.tick, pitch: 1.2, volume: .25);
    } else {
      feel.play(Sfx.tick, buzz: Buzz.light, volume: .3);
    }
    wake();
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    if (!_stroking.contains(pointer) || _curl > .2) return;
    if (!_onBack(at)) return;
    // It faces right, so its spines point back to the left.
    final withGrain = delta.dx < 0 && delta.dx.abs() > delta.dy.abs() * .6;
    final rough = delta.distance > _size * .22;
    if (withGrain && !rough) {
      _content = min(1, _content + delta.distance / (_size * 4));
      _upset = max(0, _upset - delta.distance / (_size * 6));
    } else if (delta.distance > 2) {
      _upset += delta.distance / (_size * (rough ? 1.2 : 2.2));
      _content = max(0, _content - .05);
      if (_upset > 1) _rollUp();
    }
    wake();
  }

  void _rollUp() {
    _upset = 0;
    _content = 0;
    _hide = 2.6;
    _stroking.clear();
    feel.play(Sfx.shake, buzz: Buzz.medium, pitch: 1.1, volume: .5);
    feel.play(Sfx.rub, buzz: Buzz.none, pitch: 1.9, volume: .25);
  }

  @override
  void up(int pointer) => _stroking.remove(pointer);

  @override
  bool step(double dt) {
    var moving = false;
    if (_stroking.isNotEmpty && _content > .05 && _curl == 0) {
      _sinceSnuffle += dt;
      if (_sinceSnuffle > .4 + random.nextDouble() * .3) {
        _sinceSnuffle = 0;
        // Little contented snuffles, never quite the same twice.
        feel.play(
          Sfx.rub,
          buzz: Buzz.tick,
          pitch: 1.6 + random.nextDouble() * .4,
          volume: .18 + random.nextDouble() * .1,
        );
      }
    }
    if (_hide > 0) {
      _curl = min(1, _curl + dt * 5);
      _hide -= dt;
      if (_hide <= 0) {
        feel.play(Sfx.rub, buzz: Buzz.light, pitch: 1.8, volume: .25);
      }
      moving = true;
    } else if (_curl > 0) {
      _curl = max(0, _curl - dt * .9);
      moving = true;
    }
    if (_stroking.isEmpty && _content > 0) {
      _content = max(0, _content - dt * .12);
      moving = true;
    }
    if (_upset > 0) {
      _upset = max(0, _upset - dt * .5);
      moving = true;
    }
    if (_sniff > 0) {
      _sniff = max(0, _sniff - dt * 2.5);
      if (_sniff < .5 && _sniff + dt * 2.5 >= .5) {
        feel.play(Sfx.rub, buzz: Buzz.tick, pitch: 2.1, volume: .25);
      }
      moving = true;
    }
    return moving || _stroking.isNotEmpty;
  }

  @override
  void draw(Canvas canvas) {
    final s = _size;
    final curl = Curves.easeInOut.transform(_curl);
    final show = 1 - curl;
    final ground = _center.dy + s * .75;
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(_center.dx + s * .2, ground),
        width: s * 2.6,
        height: s * .25,
      ),
      Paint()..color = Colors.black.withValues(alpha: .08),
    );
    final belly = look.dark ? const Color(0xFFD8B894) : const Color(0xFFE9CDA8);
    final coatColor = look.dark
        ? const Color(0xFF6B4E39)
        : const Color(0xFF7A5A43);
    final ball = _center + Offset(s * .15 * curl, s * .2 * curl);
    if (show > 0) {
      for (final x in [-.6, .1, .55]) {
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(_center.dx + x * s, ground - s * .05),
            width: s * .3 * show,
            height: s * .16 * show,
          ),
          Paint()..color = shade(belly, -.2),
        );
      }
    }
    // The coat: a dome over its back, or all the way round when it's a ball.
    final wide = s * (1.05 - .25 * curl), tall = s * .8;
    final bottom = ball.dy + tall * (.35 + .65 * curl);
    final coat = Path.combine(
      PathOperation.intersect,
      Path()..addOval(
        Rect.fromCenter(
          center: ball,
          width: wide * 2,
          height: tall * 2 * (1 - .15 * show),
        ),
      ),
      Path()..addRect(
        Rect.fromLTRB(
          ball.dx - wide * 2,
          ball.dy - tall * 2,
          ball.dx + wide * 2,
          bottom,
        ),
      ),
    );
    look.solid(canvas, coat, coatColor, lift: 5);
    // Rows of spines that lie back toward the tail when it's happy and stand up
    // when it's cross.
    final bristle = (.45 + .5 * _upset.clamp(0, 1) - .35 * _content).clamp(
      .1,
      1.0,
    );
    final lean = (.25 + .8 * (1 - bristle)) * show;
    final from = pi * (1.0 - .95 * curl), to = pi * (2.0 + .95 * curl);
    final dark = shade(coatColor, -.25), tipColor = const Color(0xFFF3E6D2);
    for (final (row, count) in [(.42, 12), (.66, 18), (.9, 26)]) {
      for (var i = 0; i < count; i++) {
        final a = from + (to - from) * (i + (row == .66 ? .5 : 0)) / count;
        final base = ball + Offset(cos(a) * wide * row, sin(a) * tall * row);
        if (base.dy > bottom - s * .04) continue;
        final tip =
            base +
            Offset.fromDirection(
              a - lean,
              s * (.2 + .12 * bristle) * (.7 + .3 * row),
            );
        canvas.drawLine(base, tip, stroke(s * .05, dark));
        canvas.drawLine(
          Offset.lerp(base, tip, .6)!,
          tip,
          stroke(s * .035, tipColor),
        );
      }
    }
    if (show == 0) return;
    // Face, feet and belly fold away as it rolls up.
    canvas.save();
    canvas.translate(ball.dx, ball.dy);
    canvas.scale(show);
    canvas.translate(-ball.dx, -ball.dy);
    final face = Path()
      ..moveTo(_center.dx + s * .35, _center.dy - s * .3)
      ..quadraticBezierTo(
        _center.dx + s * 1.2,
        _center.dy - s * .05,
        _nose.dx,
        _nose.dy - s * .02,
      )
      ..quadraticBezierTo(
        _center.dx + s * 1.0,
        _center.dy + s * .62,
        _center.dx + s * .1,
        _center.dy + s * .62,
      )
      ..quadraticBezierTo(
        _center.dx + s * .2,
        _center.dy,
        _center.dx + s * .35,
        _center.dy - s * .3,
      )
      ..close();
    look.solid(canvas, face, belly, lift: 4);
    canvas.drawOval(
      Rect.fromCenter(
        center: _center + Offset(s * .48, -s * .22),
        width: s * .16,
        height: s * .2,
      ),
      Paint()..color = shade(belly, -.15),
    );
    // Dark on its pale face, or light where the look draws faces dark.
    final ink = look.on(belly);
    final nose = _nose + Offset(sin(_sniff * 25) * _sniff * s * .03, 0);
    canvas.drawCircle(nose, s * .085, Paint()..color = ink);
    final eye = _center + Offset(s * .78, s * .04);
    final shut = max(_content, _sniff * .3);
    if (shut > .6) {
      canvas.drawArc(
        Rect.fromCenter(center: eye, width: s * .14, height: s * .1),
        0,
        pi,
        false,
        stroke(2.4, ink),
      );
    } else {
      canvas.drawOval(
        Rect.fromCenter(
          center: eye,
          width: s * .11,
          height: s * .13 * (1 - shut),
        ),
        Paint()..color = ink,
      );
      canvas.drawCircle(
        eye + Offset(s * .02, -s * .025),
        s * .02,
        Paint()..color = Colors.white,
      );
    }
    canvas.drawCircle(
      eye + Offset(s * .04, s * .16),
      s * .06,
      Paint()..color = const Color(0x44FF7A90),
    );
    canvas.restore();
  }
}
