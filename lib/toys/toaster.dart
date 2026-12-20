import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import 'toy_state.dart';

class Toaster extends StatefulWidget {
  const Toaster({super.key});

  @override
  State<Toaster> createState() => _ToasterState();
}

class _Toast {
  double brown = 0;
  int bites = 0;

  /// How far above its slot it is, how fast it rises, and its flip.
  double up = 0, speed = 0, angle = 0, spin = 0;
  bool flying = false;
}

/// Push the lever until it catches, and wait for the pop.
class _ToasterState extends ToyState<Toaster> {
  static const _cooking = 4.2;

  final _toasts = [_Toast(), _Toast()];
  final _crumbs = <(Offset, Offset)>[];

  /// The lever: 0 is up, 1 is caught at the bottom.
  double _lever = 0;
  double _leverSpeed = 0;
  bool _latched = false;
  double _heat = 0;
  double _glow = 0;
  int _notch = 0;
  int? _finger;
  double _shake = 0;

  Rect _body = Rect.zero;
  double _bread = 80;
  double _track = 100;

  @override
  String get semanticLabel =>
      'Push the lever down and wait for the pop. Tap the toast to take a bite.';

  @override
  void layout() {
    final height = min(size.height * .36, size.width * .6);
    final width = min(size.width * .8, height * 1.75);
    _body = Rect.fromCenter(
      center: Offset(size.width / 2, size.height * .72),
      width: width,
      height: height,
    );
    _bread = min(width * .3, size.height * .2);
    _track = height * .52;
    for (final toast in _toasts) {
      if (toast.flying) _land(toast);
    }
  }

  double _slot(int i) =>
      _body.center.dx + (i == 0 ? -1 : 1) * _body.width * .19;

  /// Where the middle of toast [i] is.
  Offset _place(int i) {
    return Offset(
      _slot(i),
      _body.top - _bread * (.32 - .85 * _lever) - _toasts[i].up,
    );
  }

  @override
  void down(int pointer, Offset at) {
    for (var i = 0; i < 2; i++) {
      final toast = _toasts[i];
      if (_lever > .3 || toast.flying) continue;
      if ((_place(i) - at).distance < _bread * .62 && at.dy < _body.top) {
        return _bite(i, at);
      }
    }
    if (_latched) {
      // Too hungry to wait.
      return _pop();
    }
    if (_finger != null) return;
    _finger = pointer;
    _leverSpeed = 0;
    feel.play(Sfx.tick, buzz: Buzz.light);
    wake();
  }

  void _bite(int i, Offset at) {
    final toast = _toasts[i];
    toast.bites++;
    for (var n = calm ? 5 : 0; n < 10; n++) {
      _crumbs.add((
        at,
        Offset(random.nextDouble() * 260 - 130, -random.nextDouble() * 260),
      ));
    }
    feel.play(Sfx.rip, buzz: Buzz.medium, pitch: .9 + toast.bites * .12);
    if (toast.bites > 3) {
      // All gone, so a fresh slice drops in.
      _toasts[i] = _Toast()
        ..up = _body.top
        ..flying = true;
      feel.play(Sfx.pop, buzz: Buzz.heavy);
    }
    wake();
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    if (pointer != _finger || _latched) return;
    _lever = (_lever + delta.dy / _track).clamp(0, 1);
    final notch = (_lever * 8).floor();
    if (notch != _notch) {
      _notch = notch;
      feel.play(Sfx.tick, buzz: Buzz.tick, pitch: 1.3 - _lever * .5);
    }
    if (_lever == 1) {
      _latched = true;
      _heat = 0;
      _finger = null;
      feel.play(Sfx.clack, buzz: Buzz.heavy, pitch: .85);
    }
    wake();
  }

  @override
  void up(int pointer) {
    if (pointer != _finger) return;
    _finger = null;
    wake();
  }

  void _pop() {
    _latched = false;
    _lever = 0;
    _notch = 0;
    _shake = 1;
    for (var i = 0; i < 2; i++) {
      final toast = _toasts[i];
      final high =
          (_body.top - _bread * .75) *
          (calm ? .3 : .72 + random.nextDouble() * .24);
      toast
        ..flying = true
        ..up = 0
        ..speed = sqrt(2 * _gravity * max(30, high))
        ..spin = calm
            ? 0
            // Whole turns, so that it lands the right way up.
            : (random.nextBool() ? 1 : -1) *
                  2 *
                  pi *
                  _gravity /
                  (2 * toast.speed);
    }
    feel.play(Sfx.boing, buzz: Buzz.heavy, pitch: 1.15);
    feel.play(Sfx.clack, buzz: Buzz.none, pitch: 1.2);
    wake();
  }

  double get _gravity => size.height * 2.4;

  void _land(_Toast toast) => toast
    ..flying = false
    ..up = 0
    ..angle = 0
    ..spin = 0
    ..speed = 0;

  @override
  bool step(double dt) {
    var moving = false;
    if (_latched) {
      final before = _heat;
      _heat += dt;
      if ((_heat * 2).floor() != (before * 2).floor()) {
        feel.play(
          Sfx.tick,
          buzz: Buzz.tick,
          volume: .35,
          pitch: (_heat * 2).floor().isEven ? .8 : .9,
        );
      }
      for (final toast in _toasts) {
        toast.brown = min(1, toast.brown + dt / _cooking * .8);
      }
      if (_heat >= _cooking) _pop();
      moving = true;
    } else if (_finger == null && _lever > 0) {
      // Let go too soon, and it springs back up.
      _leverSpeed += dt * 30;
      _lever -= _leverSpeed * dt;
      if (_lever <= 0) {
        _lever = 0;
        _notch = 0;
        feel.play(Sfx.click, buzz: Buzz.medium);
      }
      moving = true;
    }
    final glow = _latched ? 1.0 : 0.0;
    if ((_glow - glow).abs() > .01) {
      _glow += (glow - _glow) * (1 - exp(-(_latched ? 2.2 : 5) * dt));
      moving = true;
    } else {
      _glow = glow;
    }
    if (_shake > .01) {
      _shake *= exp(-settle(6) * dt);
      moving = true;
    } else {
      _shake = 0;
    }
    for (final toast in _toasts) {
      if (!toast.flying) continue;
      moving = true;
      toast
        ..speed -= _gravity * dt
        ..up += toast.speed * dt
        ..angle += toast.spin * dt;
      if (toast.up <= 0 && toast.speed < 0) {
        final hard = toast.speed.abs() > size.height * .3;
        _land(toast);
        feel.play(
          Sfx.thud,
          buzz: hard ? Buzz.medium : Buzz.light,
          pitch: 1.2 + random.nextDouble() * .2,
        );
        _shake = max(_shake, .4);
      }
    }
    for (var i = _crumbs.length - 1; i >= 0; i--) {
      final (at, speed) = _crumbs[i];
      _crumbs[i] = (at + speed * dt, speed + Offset(0, 900 * dt));
      if (at.dy > size.height) _crumbs.removeAt(i);
      moving = true;
    }
    return moving;
  }

  @override
  void draw(Canvas canvas) {
    final wobble = sin(_shake * 24) * _shake * 5;
    canvas.save();
    canvas.translate(0, wobble);
    final width = _body.width, height = _body.height;
    // Feet, then the slots behind the toast.
    for (final side in const [-1, 1]) {
      look.solid(
        canvas,
        pill(
          Rect.fromCenter(
            center: Offset(
              _body.center.dx + side * width * .34,
              _body.bottom + height * .02,
            ),
            width: width * .14,
            height: height * .1,
          ),
        ),
        look.color(5),
        lift: 3,
      );
    }
    final top = Rect.fromLTRB(
      _body.left + width * .05,
      _body.top - height * .075,
      _body.right - width * .05,
      _body.top + height * .16,
    );
    look.solid(canvas, pill(top), shade(look.color(0), -.16), lift: 0);
    for (var i = 0; i < 2; i++) {
      final slot = Rect.fromCenter(
        center: Offset(_slot(i), _body.top - height * .015),
        width: _bread * 1.16,
        height: height * .07,
      );
      look.recess(canvas, pill(slot));
      if (_glow > 0) {
        canvas.drawPath(
          pill(slot),
          Paint()
            ..color = const Color(0xFFFF7A2E).withValues(alpha: _glow * .9),
        );
      }
    }
    canvas.restore();
    for (var i = 0; i < 2; i++) {
      _drawToast(canvas, i);
    }
    canvas.save();
    canvas.translate(0, wobble);
    look.solid(canvas, pill(_body, height * .24), look.color(0), lift: 9);
    if (_glow > 0) {
      canvas.drawPath(
        pill(_body, height * .24),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.center,
            colors: [
              const Color(0xFFFFB347).withValues(alpha: .55 * _glow),
              const Color(0x00FFB347),
            ],
          ).createShader(_body),
      );
    }
    _drawDial(canvas);
    _drawLever(canvas);
    canvas.restore();
    for (final (at, _) in _crumbs) {
      canvas.drawCircle(at, 3, Paint()..color = const Color(0xFFB9752F));
    }
  }

  void _drawDial(Canvas canvas) {
    // The dial winds down while it cooks.
    final at = Offset(_body.left + _body.width * .34, _body.center.dy + 4);
    final radius = _body.height * .2;
    for (var i = 0; i <= 8; i++) {
      final way = Offset.fromDirection(-pi * 1.2 + i / 8 * pi * 1.4);
      canvas.drawCircle(
        at + way * radius * 1.32,
        radius * .07,
        Paint()..color = look.on(look.color(0)).withValues(alpha: .7),
      );
    }
    look.circle(canvas, at, radius, look.color(2), lift: 4);
    final left = _latched ? 1 - _heat / _cooking : 0.0;
    final way = Offset.fromDirection(-pi * 1.2 + left * pi * 1.4);
    canvas.drawLine(
      at + way * radius * .25,
      at + way * radius * .75,
      stroke(radius * .17, look.on(look.color(2))),
    );
  }

  void _drawLever(Canvas canvas) {
    final x = _body.right - _body.width * .17;
    final top = _body.center.dy - _track * .5 + 2;
    look.recess(
      canvas,
      pill(Rect.fromLTRB(x - 6, top - 8, x + 6, top + _track + 8)),
    );
    look.solid(
      canvas,
      pill(
        Rect.fromCenter(
          center: Offset(x, top + _track * _lever),
          width: _body.width * .21,
          height: _body.height * .17,
        ),
      ),
      look.color(4),
      lift: 5 - _lever * 3,
    );
  }

  void _drawToast(Canvas canvas, int i) {
    final toast = _toasts[i];
    final at = _place(i);
    final r = _bread / 2;
    canvas.save();
    // Standing in its slot, the bottom is hidden inside the toaster.
    if (!toast.flying) {
      canvas.clipRect(
        Rect.fromLTRB(0, -400, size.width, _body.top - _body.height * .005),
      );
    }
    canvas.translate(at.dx, at.dy);
    canvas.rotate(toast.angle);
    var slice = Path()
      ..moveTo(-r * .84, r)
      ..lineTo(-r * .84, -r * .2)
      ..cubicTo(-r * 1.35, -r * .5, -r * .9, -r * 1.12, -r * .3, -r * 1.02)
      ..lineTo(r * .3, -r * 1.02)
      ..cubicTo(r * .9, -r * 1.12, r * 1.35, -r * .5, r * .84, -r * .2)
      ..lineTo(r * .84, r)
      ..close();
    var crumb = slice.transform(
      (Matrix4.identity()
            ..translateByDouble(0, r * .03, 0, 1)
            ..scaleByDouble(.84, .86, 1, 1))
          .storage,
    );
    for (var bite = 0; bite < toast.bites; bite++) {
      // A bite is three overlapping tooth marks.
      final x = const [.62, -.62, 0.0][bite % 3] * r;
      final y = const [-.8, -.78, -.72][bite % 3] * r;
      final marks = Path();
      for (var tooth = -1; tooth <= 1; tooth++) {
        marks.addPath(
          disc(
            Offset(x + tooth * r * .27, y + (tooth == 0 ? .1 : 0) * r),
            r * .3,
          ),
          Offset.zero,
        );
      }
      slice = Path.combine(PathOperation.difference, slice, marks);
      crumb = Path.combine(PathOperation.difference, crumb, marks);
    }
    final crust = Color.lerp(
      const Color(0xFFD9A05B),
      const Color(0xFF8A5122),
      toast.brown,
    )!;
    final soft = Color.lerp(
      const Color(0xFFFFEBC4),
      const Color(0xFFC98A43),
      toast.brown,
    )!;
    look.solid(canvas, slice, crust, lift: 4);
    canvas.drawPath(crumb, Paint()..color = soft);
    final hole = Paint()..color = shade(soft, -.1);
    for (final (x, y, big) in const [
      (-.4, -.45, .07),
      (.3, -.2, .05),
      (-.1, .1, .06),
      (.45, .3, .07),
      (-.5, .35, .05),
      (.1, -.6, .05),
    ]) {
      final spot = Offset(x * r, y * r);
      if (crumb.contains(spot)) canvas.drawCircle(spot, big * r, hole);
    }
    canvas.restore();
  }
}
