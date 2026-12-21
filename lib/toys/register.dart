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

/// A note or coin on its way into the drawer.
class _Drop {
  _Drop(this.tray, this.wait);

  final int tray;

  /// Seconds before it starts to fall, then how far it has fallen: 0 to 1.
  double wait;
  double fall = 0;
}

/// Ring up a sale on an old till: keys, pop-up flags, a bell and a drawer.
class _RegisterState extends ToyState<Register> {
  static const _keys = ['7', '8', '9', '4', '5', '6', '1', '2', '3', '0'];

  final _down = List.filled(11, 0.0);
  final _flags = List.filled(10, 0.0);
  final _raised = List.filled(10, false);
  final _held = <int, int>{};
  String _amount = '';

  /// True once the amount on show has been rung up, so the next key starts a
  /// new sale.
  bool _rung = false;

  /// The drawer: 0 shut, 1 all the way out.
  double _drawer = 0;
  double _drawerSpeed = 0;
  int? _pushing;
  double _bell = 0;

  /// The drawer's trays: notes of 1, 5, 10 and 20 at the back, and coins of
  /// 1, 5, 10 and 25 cents at the front. Each sale adds what it rang up.
  static const _worth = [100, 500, 1000, 2000, 1, 5, 10, 25];
  final _count = [3, 2, 1, 1, 4, 3, 4, 3];
  final _drops = <_Drop>[];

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
      // Where there's room below, the drawer opens far enough to see into.
      min(size.height - 10, _body.bottom + h * .75),
    );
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
    if (_rung || _amount.length >= 6) _amount = '';
    _rung = false;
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
    // Every sale opens the drawer, even one held by a finger. One that's
    // already out is knocked in and springs out again.
    _pushing = null;
    _drawer = min(_drawer, .5);
    _drawerSpeed = 7;
    if (!_rung && _amount.isNotEmpty) _fill(int.parse(_amount));
    _rung = true;
    _raised.fillRange(0, 10, false);
    feel.play(Sfx.clack, buzz: Buzz.heavy, pitch: .7);
    feel.play(Sfx.chime, buzz: Buzz.none, pitch: 1.25);
    feel.play(Sfx.chime, buzz: Buzz.none, pitch: 1.9, volume: .5);
  }

  /// Drops the money for [cents] into its trays, biggest first, the way a
  /// cashier would.
  void _fill(int cents) {
    var left = cents, wait = .18;
    for (final tray in const [3, 2, 1, 0, 7, 6, 5, 4]) {
      final many = left ~/ _worth[tray];
      left -= many * _worth[tray];
      // A big sale drops a few of each, not hundreds.
      for (var i = 0; i < min(many, 3); i++) {
        _drops.add(_Drop(tray, wait));
        wait += .09;
      }
    }
  }

  void _land(_Drop drop, {bool quiet = false}) {
    final tray = drop.tray;
    _count[tray] = min(_count[tray] + 1, tray < 4 ? 8 : 12);
    if (quiet) return;
    if (tray < 4) {
      feel.play(Sfx.rub, buzz: Buzz.tick, volume: .35, pitch: 1.3);
    } else {
      feel.play(
        Sfx.clink,
        buzz: Buzz.light,
        volume: .55,
        pitch: const [1.2, 1.05, 1.35, .95][tray - 4],
      );
    }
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
    _rung = false;
    for (final drop in _drops) {
      _land(drop, quiet: true);
    }
    _drops.clear();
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
    for (final drop in [..._drops]) {
      if (drop.wait > 0) {
        drop.wait -= dt;
      } else {
        drop.fall += dt * 5;
        if (drop.fall >= 1) {
          _drops.remove(drop);
          _land(drop);
        }
      }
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

  /// Tray [tray] in the drawer, which moves with the drawer's front.
  Rect _cell(Rect inside, int tray) {
    final back = tray < 4;
    final width = inside.width / 4;
    final bottom = inside.bottom - (back ? _out * .33 : _out * .03);
    return Rect.fromLTWH(
      inside.left + width * (tray % 4) + 3,
      bottom - _out * .27,
      width - 6,
      _out * .27,
    );
  }

  /// The [k]th note or coin in a tray, a little askew so a pile looks real.
  void _drawMoney(Canvas canvas, Rect cell, int tray, int k, double grow) {
    if (tray < 4) {
      final note = Rect.fromCenter(
        center: cell.center + Offset((k * 7 % 5 - 2) * 1.5, -k * 1.6),
        width: cell.width * .84 * grow,
        height: cell.height * .66 * grow,
      );
      final paper = look.dark
          ? const Color(0xFF6FB27F)
          : const Color(0xFF8FD19E);
      canvas.drawRRect(
        RRect.fromRectAndRadius(note, const Radius.circular(3)),
        Paint()..color = shade(paper, k.isEven ? 0 : -.06),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(note.deflate(2.5), const Radius.circular(2)),
        stroke(1.2, shade(paper, -.3)),
      );
      if (k == _count[tray] - 1 && note.height > 16) {
        look.label(
          canvas,
          '${_worth[tray] ~/ 100}',
          note.center,
          note.height * .5,
          color: shade(paper, -.55),
        );
      }
      return;
    }
    // Coins scatter round their cup.
    final spin = k * 2.4;
    final spread =
        min(cell.width, cell.height) * (k == 0 ? 0 : .18 + k % 3 * .06);
    final at =
        cell.center + Offset(cos(spin) * spread, sin(spin) * spread * .7);
    final size =
        min(cell.width, cell.height) *
        const [.19, .23, .17, .26][tray - 4] *
        grow;
    look.circle(
      canvas,
      at,
      size,
      tray == 4 ? const Color(0xFFC77B4A) : const Color(0xFFC9D0DA),
      lift: 1,
      light: true,
    );
  }

  void _drawDrawer(Canvas canvas) {
    final out = _drawer * _out;
    final front = Rect.fromLTRB(
      _tray.left,
      _tray.top - 6 + out * .62,
      _tray.right,
      _tray.top + min(_tray.height * .3, _key * .8) + out * .62,
    );
    if (out > 1) {
      // Looking down into it: notes at the back, coins in their cups in front.
      final inside = Rect.fromLTRB(
        _tray.left + 8,
        _tray.top - 4,
        _tray.right - 8,
        front.top + 6,
      );
      look.recess(canvas, pill(inside, 8));
      canvas.save();
      canvas.clipRect(inside);
      for (var tray = 0; tray < 8; tray++) {
        final cell = _cell(inside, tray);
        canvas.drawRRect(
          RRect.fromRectAndRadius(cell, const Radius.circular(6)),
          Paint()..color = shade(look.well, -.08),
        );
        for (var k = 0; k < _count[tray]; k++) {
          _drawMoney(canvas, cell, tray, k, 1);
        }
      }
      for (final drop in _drops) {
        if (drop.wait > 0) continue;
        final cell = _cell(inside, drop.tray);
        final k = min(_count[drop.tray], drop.tray < 4 ? 7 : 11);
        canvas.save();
        canvas.translate(0, -(1 - drop.fall) * (1 - drop.fall) * _out * .5);
        _drawMoney(canvas, cell, drop.tray, k, .7 + drop.fall * .3);
        canvas.restore();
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
