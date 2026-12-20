import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import 'toy_state.dart';

class Padlock extends StatefulWidget {
  const Padlock({super.key});

  @override
  State<Padlock> createState() => _PadlockState();
}

/// Slide the key in over the pins, then turn it.
class _PadlockState extends ToyState<Padlock> {
  static const _cuts = [.5, .85, .35, .7, .55];

  /// How far in the key is, and how far round: 0 to 1.
  double _in = 0;
  double _turn = 0;
  double _open = 0;
  int _pin = 0;
  int _notch = 0;
  final _pointers = <int>{};
  Rect _body = Rect.zero;
  double _shaft = 100;
  double _travel = 100;

  @override
  String get semanticLabel =>
      'Push the key up into the lock, then slide sideways to turn it.';

  @override
  void layout() {
    final height = size.height * .265;
    final width = min(size.width * .62, height * 1.4);
    // Centers the open shackle, the body and the whole key as one tall shape.
    final top = height * .4 + width * .34;
    final whole = top + height * 2.3;
    _body = Rect.fromLTWH(
      (size.width - width) / 2,
      (size.height - whole) / 2 + top,
      width,
      height,
    );
    _travel = height * .9;
    _shaft = height * .78;
  }

  @override
  void down(int pointer, Offset at) {
    _pointers.add(pointer);
    feel.play(Sfx.tick, buzz: Buzz.medium);
    wake();
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    if (pointer != _pointers.first) return;
    if (_turn == 0) _slide(-delta.dy / _travel);
    if (_in == 1) _rotate(delta.dx / (size.shortestSide * .42));
    wake();
  }

  void _slide(double by) {
    final before = _in;
    _in = (_in + by).clamp(0, 1);
    final pin = (_in * _cuts.length).floor();
    if (pin != _pin) {
      _pin = pin;
      feel.play(
        Sfx.click,
        buzz: Buzz.medium,
        pitch: .8 + _cuts[min(pin, _cuts.length - 1)] * .6,
      );
    }
    if (_in == 1 && before < 1) {
      feel.play(Sfx.clack, buzz: Buzz.heavy);
    }
  }

  void _rotate(double by) {
    final before = _turn;
    _turn = (_turn + by).clamp(0, 1);
    final notch = (_turn * 7).floor();
    if (notch != _notch) {
      _notch = notch;
      feel.play(Sfx.tick, buzz: Buzz.light, pitch: .6 + _turn * .5);
    }
    if (_turn == 1 && before < 1) {
      feel.play(Sfx.thud, buzz: Buzz.heavy, pitch: 1.2);
      feel.play(Sfx.chime, buzz: Buzz.none, volume: .5);
    } else if (_turn < .5 && before >= .5) {
      feel.play(Sfx.clack, buzz: Buzz.heavy, pitch: .8);
    }
  }

  @override
  void up(int pointer) => _pointers.remove(pointer);

  @override
  bool step(double dt) {
    // Pops open at the end of the turn, and stays until turned halfway back.
    final target = _turn == 1 || _open > .5 && _turn >= .5 ? 1.0 : 0.0;
    if ((_open - target).abs() < .004) {
      _open = target;
      return false;
    }
    _open += (target - _open) * (1 - exp(-16 * dt));
    return true;
  }

  @override
  void draw(Canvas canvas) {
    final width = _body.width;
    final height = _body.height;
    final center = _body.center.dx;
    // The shackle.
    final thick = width * .13;
    final rise = height * .24 * _open;
    final left = center - width * .28;
    final right = center + width * .28;
    final shoulder = _body.top - height * .16 - rise;
    final hoop = Path()
      ..moveTo(left, _body.top + height * .1 - rise * .5)
      ..lineTo(left, shoulder)
      ..arcToPoint(
        Offset(right, shoulder),
        radius: Radius.circular(width * .28),
      )
      ..lineTo(right, _body.top + height * .1 - rise * 1.1);
    Paint stroke(double width, Color color) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..color = color;
    canvas.drawPath(hoop, stroke(thick + 5, shade(look.color(4), -.4)));
    canvas.drawPath(hoop, stroke(thick, look.color(4)));
    canvas.drawPath(
      hoop.shift(Offset(-thick * .18, 0)),
      stroke(thick * .2, Colors.white.withValues(alpha: .45)),
    );

    // The key is behind the body, so it disappears as it goes in.
    final tip = _body.bottom + height * .05 - _travel * _in;
    final squash = max(.12, cos(_turn * pi / 2).abs());
    canvas.save();
    canvas.translate(center, tip);
    canvas.scale(squash, 1);
    _drawKey(canvas, height);
    canvas.restore();

    look.solid(canvas, pill(_body, width * .12), look.color(2), lift: 10);
    // A window onto the pins.
    final window = Rect.fromCenter(
      center: _body.center,
      width: width * .46,
      height: height * .74,
    );
    look.recess(canvas, pill(window, width * .05));
    canvas.save();
    canvas.clipPath(pill(window, width * .05));
    canvas.translate(center, tip);
    canvas.scale(squash, 1);
    _drawKey(canvas, height);
    canvas.restore();
    for (var i = 0; i < _cuts.length; i++) {
      // Pins are lifted by the key as it passes, from the bottom up.
      final passed = ((_in * _cuts.length) - i).clamp(0.0, 1.0);
      final y = window.bottom - window.height * (i + .5) / _cuts.length;
      final push = width * .1 * passed * _cuts[i];
      look.solid(
        canvas,
        pill(
          Rect.fromLTRB(
            center + width * .07 + push,
            y - height * .04,
            window.right - 3,
            y + height * .04,
          ),
          4,
        ),
        _turn == 1 ? look.color(3) : look.color(0),
        lift: 0,
        light: true,
      );
    }
  }

  /// The key with its tip at the origin, pointing up.
  void _drawKey(Canvas canvas, double height) {
    final half = height * .075;
    final shaft = Path()
      ..moveTo(-half, _shaft * 1.12)
      ..lineTo(-half, half)
      ..lineTo(0, 0);
    // Teeth down one side.
    for (var i = 0; i < _cuts.length; i++) {
      final from = _shaft * (.1 + i * .15);
      final out = half * (.5 + _cuts[_cuts.length - 1 - i]);
      shaft
        ..lineTo(out, from + _shaft * .05)
        ..lineTo(out, from + _shaft * .1)
        ..lineTo(half * .45, from + _shaft * .15);
    }
    shaft
      ..lineTo(half, _shaft * .9)
      ..lineTo(half, _shaft * 1.12)
      ..close();
    look.solid(canvas, shaft, look.color(1), lift: 3);
    final bow = Offset(0, _shaft * 1.12 + height * .17);
    look.solid(
      canvas,
      Path.combine(
        PathOperation.difference,
        disc(bow, height * .2),
        disc(bow.translate(0, height * .05), height * .075),
      ),
      look.color(1),
      lift: 5,
    );
  }
}
