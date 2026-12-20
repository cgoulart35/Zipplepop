import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import 'toy_state.dart';

class Register extends StatefulWidget {
  const Register({super.key});

  @override
  State<Register> createState() => _RegisterState();
}

/// Ring up a sale on an old till: keys, pop-up flags, a bell and a drawer.
class _RegisterState extends ToyState<Register> {
  static const _keys = ['7', '8', '9', '4', '5', '6', '1', '2', '3', '0'];

  final _down = List.filled(11, 0.0);
  final _flags = List.filled(10, 0.0);
  final _raised = List.filled(10, false);
  final _held = <int, int>{};
  String _amount = '';

  /// The drawer: 0 shut, 1 all the way out.
  double _drawer = 0;
  double _drawerSpeed = 0;
  int? _pushing;
  final _coins = <(Offset, int)>[];
  double _bell = 0;

  Rect _body = Rect.zero;
  Rect _pad = Rect.zero;
  Rect _tray = Rect.zero;
  double _key = 50;

  @override
  String get semanticLabel =>
      'Tap the keys, then the big key. Push the drawer shut.';

  @override
  void layout() {
    final w = min(size.width * .9, size.height * .62);
    final h = min(size.height * .62, w * 1.05);
    _body = Rect.fromCenter(
      center: Offset(size.width / 2, size.height * .06 + h * .58),
      width: w,
      height: h,
    );
    _pad = Rect.fromLTRB(
      _body.left + w * .08,
      _body.top + h * .36,
      _body.right - w * .08,
      _body.bottom - h * .06,
    );
    _key = min(_pad.width / 4.3, _pad.height / 4.3);
    _tray = Rect.fromLTRB(
      _body.left + w * .03,
      _body.bottom,
      _body.right - w * .03,
      min(size.height - 10, _body.bottom + h * .4),
    );
    _coins.clear();
    for (var i = 0; i < 22; i++) {
      _coins.add((
        Offset(.06 + random.nextDouble() * .88, .2 + random.nextDouble() * .7),
        i % 5,
      ));
    }
  }

  /// The middle of key [i]: digits first, then the big key.
  Rect _keyBox(int i) {
    final gap = min(_pad.width - _key * 4, _pad.height - _key * 4) / 3;
    if (i == 10) {
      return Rect.fromLTWH(
        _pad.right - _key,
        _pad.top,
        _key,
        _key * 4 + gap * 3,
      ).deflate(3);
    }
    final row = i ~/ 3, column = i == 9 ? 1 : i % 3;
    return Rect.fromLTWH(
      _pad.left + column * (_key + gap),
      _pad.top + row * (_key + gap),
      _key,
      _key,
    ).deflate(3);
  }

  double get _out => _tray.height * .92;

  @override
  void down(int pointer, Offset at) {
    for (var i = 0; i < 11; i++) {
      if (!_keyBox(i).inflate(4).contains(at)) continue;
      _held[pointer] = i;
      _down[i] = 1;
      i == 10 ? _sale() : _type(i);
      return wake();
    }
    final drawer = _tray.shift(Offset(0, _drawer * _out * .62));
    if (_drawer > .05 && drawer.inflate(16).contains(at)) {
      _pushing = pointer;
      _drawerSpeed = 0;
      feel.play(Sfx.tick, buzz: Buzz.light);
      return wake();
    }
    feel.play(Sfx.tick, buzz: Buzz.light, pitch: .8);
    wake();
  }

  void _type(int i) {
    final digit = int.parse(_keys[i]);
    if (_amount.length >= 6) _amount = '';
    _amount += _keys[i];
    _flags[digit] = .01;
    _raised[digit] = true;
    feel.play(
      Sfx.clack,
      buzz: Buzz.medium,
      pitch: .9 + digit * .03 + random.nextDouble() * .05,
    );
  }

  void _sale() {
    _bell = 1;
    _drawerSpeed = 7;
    _raised.fillRange(0, 10, false);
    feel.play(Sfx.clack, buzz: Buzz.heavy, pitch: .7);
    feel.play(Sfx.chime, buzz: Buzz.none, pitch: 1.25);
    feel.play(Sfx.chime, buzz: Buzz.none, pitch: 1.9, volume: .5);
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    if (pointer != _pushing) return;
    _drawer = (_drawer + delta.dy / _out).clamp(0, 1);
    if (_drawer == 0) _shut();
    wake();
  }

  void _shut() {
    _pushing = null;
    _drawerSpeed = 0;
    _amount = '';
    feel.play(Sfx.thud, buzz: Buzz.heavy, pitch: 1.1);
    feel.play(Sfx.clink, buzz: Buzz.none, volume: .4);
  }

  @override
  void up(int pointer) {
    _held.remove(pointer);
    if (pointer == _pushing) {
      _pushing = null;
      // Let go of a half-shut drawer and it rolls shut.
      if (_drawer < .55) _drawerSpeed = -4;
    }
    wake();
  }

  @override
  bool step(double dt) {
    var moving = false;
    for (var i = 0; i < 11; i++) {
      final target = _held.containsValue(i) ? 1.0 : 0.0;
      if (_down[i] == target) continue;
      _down[i] = target == 1 ? 1 : max(0, _down[i] - dt * 9);
      moving = true;
    }
    for (var i = 0; i < 10; i++) {
      final target = _raised[i] ? 1.0 : 0.0;
      if ((_flags[i] - target).abs() < .01) {
        _flags[i] = target;
        continue;
      }
      _flags[i] +=
          (target - _flags[i]) * (1 - exp(-(target > 0 ? 18 : 9) * dt));
      moving = true;
    }
    if (_pushing == null && _drawerSpeed != 0) {
      _drawer += _drawerSpeed * dt;
      if (_drawer >= 1) {
        _drawer = 1;
        _drawerSpeed = 0;
        feel.play(Sfx.thud, buzz: Buzz.heavy, volume: .8);
        feel.play(Sfx.clink, buzz: Buzz.none, pitch: 1.2);
      } else if (_drawer <= 0) {
        _drawer = 0;
        _shut();
      }
      moving = true;
    }
    if (_bell > 0) {
      _bell = max(0, _bell - dt * 1.5);
      moving = true;
    }
    return moving;
  }

  @override
  void draw(Canvas canvas) {
    final w = _body.width, h = _body.height;
    _drawDrawer(canvas);
    // Flags stand up out of the top as their keys are pressed.
    final flagWidth = w * .084;
    for (var i = 0; i < 10; i++) {
      final up = _flags[i];
      if (up <= .01) continue;
      final x = _body.left + w * (.1 + i * .089);
      final top = _body.top - h * .2 * up;
      canvas.drawLine(
        Offset(x + flagWidth / 2, top),
        Offset(x + flagWidth / 2, _body.top + 4),
        stroke(3, const Color(0xFF9AA5B5)),
      );
      final flag = Rect.fromLTWH(
        x,
        top - flagWidth * .1,
        flagWidth,
        flagWidth * 1.1,
      );
      look.solid(canvas, pill(flag, 4), look.color(i), lift: 2);
      look.label(
        canvas,
        '$i',
        flag.center,
        flagWidth * .7,
        color: look.on(look.color(i)),
      );
    }
    look.solid(canvas, pill(_body, w * .08), look.color(1), lift: 10);
    // The bell's little window and the amount.
    final screen = Rect.fromLTRB(
      _body.left + w * .1,
      _body.top + h * .08,
      _body.right - w * .1,
      _body.top + h * .26,
    );
    look.recess(canvas, pill(screen, 10));
    look.label(
      canvas,
      _amount.isEmpty ? '0.00' : _money(_amount),
      screen.center,
      screen.height * .55,
      color: look.dark ? const Color(0xFF9CFFB5) : const Color(0xFF2B7A4B),
    );
    for (var i = 0; i < 11; i++) {
      _drawKey(canvas, i);
    }
    if (_bell > 0 && !calm) {
      // The bell shivers as it rings.
      final ding = Offset(
        _body.right - w * .02 + sin(_bell * 60) * 3 * _bell,
        _body.top + h * .04,
      );
      look.circle(canvas, ding, w * .06, const Color(0xFFF2C14E), lift: 3);
    }
  }

  String _money(String amount) {
    final whole = amount.padLeft(3, '0');
    final cut = whole.length - 2;
    return '${int.parse(whole.substring(0, cut))}.${whole.substring(cut)}';
  }

  void _drawKey(Canvas canvas, int i) {
    final box = _keyBox(i).shift(Offset(0, _down[i] * 4));
    final color = i == 10 ? look.color(3) : look.color(5);
    look.solid(canvas, pill(box, _key * .22), color, lift: 6 - _down[i] * 4);
    if (i == 10) {
      canvas.save();
      canvas.translate(box.center.dx, box.center.dy);
      canvas.rotate(-pi / 2);
      look.label(
        canvas,
        'SALE',
        Offset.zero,
        _key * .34,
        color: look.on(color),
      );
      canvas.restore();
    } else {
      look.label(
        canvas,
        _keys[i],
        box.center,
        _key * .44,
        color: look.on(color),
      );
    }
  }

  void _drawDrawer(Canvas canvas) {
    final out = _drawer * _out;
    final front = Rect.fromLTRB(
      _tray.left,
      _tray.top - 6 + out * .62,
      _tray.right,
      _tray.top + _tray.height * .3 + out * .62,
    );
    if (out > 1) {
      // Looking down into it: coins and notes in their dips.
      final inside = Rect.fromLTRB(
        _tray.left + 8,
        _tray.top - 4,
        _tray.right - 8,
        front.top + 6,
      );
      look.recess(canvas, pill(inside, 8));
      canvas.save();
      canvas.clipRect(inside);
      for (var i = 0; i < 5; i++) {
        final cell = Rect.fromLTWH(
          inside.left + inside.width * i / 5 + 3,
          inside.bottom - _out * .6,
          inside.width / 5 - 6,
          _out * .6,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(cell, const Radius.circular(6)),
          Paint()..color = shade(look.well, -.08),
        );
      }
      for (final (at, kind) in _coins) {
        final cell = (at.dx * 5).floor();
        final spot = Offset(
          inside.left + inside.width * at.dx,
          inside.bottom - _out * .6 * at.dy,
        );
        if (cell < 2) {
          // Notes lie flat.
          canvas.drawRect(
            Rect.fromCenter(
              center: spot,
              width: inside.width / 5 - 16,
              height: _out * .12,
            ),
            Paint()..color = const Color(0xFF8FD19E),
          );
        } else {
          look.circle(
            canvas,
            spot,
            inside.width * (.026 + kind * .004),
            kind.isEven ? const Color(0xFFF2C14E) : const Color(0xFFC9D0DA),
            lift: 1,
            light: true,
          );
        }
      }
      canvas.restore();
    }
    look.solid(canvas, pill(front, 10), shade(look.color(1), -.18), lift: 6);
    look.solid(
      canvas,
      pill(
        Rect.fromCenter(
          center: front.center,
          width: front.width * .24,
          height: front.height * .26,
        ),
      ),
      look.color(4),
      lift: 2,
    );
  }
}
