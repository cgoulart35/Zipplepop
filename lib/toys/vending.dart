import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import '../core/shapes.dart';
import 'toy_state.dart';

class Vending extends StatefulWidget {
  const Vending({super.key});

  @override
  State<Vending> createState() => _VendingState();
}

class _Snack {
  _Snack(this.kind, this.color);

  final int kind;
  final Color color;
}

class _Drop {
  _Drop(this.snack, this.at, this.angle);

  final _Snack snack;
  Offset at;
  double angle;
  double speed = 0;
  double spin = 0;
  bool landed = false;

  /// Lifted out of the flap: 0 to 1.
  double taken = 0;
}

/// Pick something, watch the spiral turn, and hear it clunk down.
class _VendingState extends ToyState<Vending> {
  static const _kinds = 5;

  int _columns = 3, _rows = 4;
  List<List<_Snack>> _shelves = [];

  /// How far each spiral has turned this time, from 0 to 1.
  List<double> _twist = [];
  final _drops = <_Drop>[];
  final _refill = <int, double>{};
  Rect _glass = Rect.zero;
  Rect _flap = Rect.zero;
  Size _cell = Size.zero;

  @override
  String get semanticLabel =>
      'Tap a snack to buy it, then tap the flap to take it out.';

  @override
  void layout() {
    final tall = size.height >= size.width;
    _columns = tall ? 3 : 5;
    _rows = tall ? 4 : 2;
    final body = Rect.fromLTRB(12, 8, size.width - 12, size.height - 10);
    _flap = Rect.fromLTRB(
      body.left + body.width * .12,
      body.bottom - body.height * (tall ? .14 : .22),
      body.right - body.width * .12,
      body.bottom - body.height * .03,
    );
    _glass = Rect.fromLTRB(
      body.left + 14,
      body.top + 14,
      body.right - 14,
      _flap.top - body.height * .05,
    );
    _cell = Size(_glass.width / _columns, _glass.height / _rows);
    if (_shelves.length != _columns * _rows) {
      _shelves = [for (var i = 0; i < _columns * _rows; i++) _stock(i)];
      _twist = List.filled(_shelves.length, 0);
    }
    _drops.clear();
  }

  List<_Snack> _stock(int i) => [
    for (var n = 0; n < 3; n++)
      _Snack((i * 3 + i ~/ _columns) % _kinds, look.color(i + i ~/ _columns)),
  ];

  Offset _place(int i) => Offset(
    _glass.left + _cell.width * (i % _columns + .5),
    _glass.top + _cell.height * (i ~/ _columns + .48),
  );

  @override
  void down(int pointer, Offset at) {
    for (final drop in _drops) {
      if (drop.landed && drop.taken == 0 && _flap.inflate(10).contains(at)) {
        drop.taken = .01;
        feel.play(Sfx.pop, buzz: Buzz.medium);
        return wake();
      }
    }
    if (_glass.contains(at)) {
      final column = ((at.dx - _glass.left) / _cell.width).floor();
      final row = ((at.dy - _glass.top) / _cell.height).floor();
      final i =
          row.clamp(0, _rows - 1) * _columns + column.clamp(0, _columns - 1);
      if (_shelves[i].isNotEmpty && _twist[i] == 0) {
        _twist[i] = .001;
        feel.play(Sfx.click, buzz: Buzz.medium, pitch: 1.2);
        return wake();
      }
    }
    feel.play(Sfx.tick, buzz: Buzz.light, pitch: .8);
    wake();
  }

  @override
  bool step(double dt) {
    var moving = false;
    for (var i = 0; i < _twist.length; i++) {
      final twist = _twist[i];
      if (twist == 0) continue;
      moving = true;
      final next = min(1.0, twist + dt * .9);
      if ((next * 10).floor() != (twist * 10).floor()) {
        feel.play(Sfx.rub, buzz: Buzz.tick, volume: .5, pitch: .7);
      }
      _twist[i] = next;
      if (twist < .78 && next >= .78) {
        // Over the edge it goes.
        final snack = _shelves[i].removeAt(0);
        _drops.add(
          _Drop(snack, _place(i).translate(0, _cell.height * .08), 0)
            ..spin = (random.nextDouble() - .5) * 8,
        );
        feel.play(Sfx.zip, buzz: Buzz.none, volume: .4, pitch: .7);
      }
      if (next == 1) {
        _twist[i] = 0;
        if (_shelves[i].isEmpty) _refill[i] = 2.5;
      }
    }
    for (final i in _refill.keys.toList()) {
      _refill[i] = _refill[i]! - dt;
      if (_refill[i]! > 0) continue;
      _refill.remove(i);
      _shelves[i] = _stock(i);
      feel.play(Sfx.thud, buzz: Buzz.light, volume: .4, pitch: 1.4);
    }
    if (_refill.isNotEmpty) moving = true;
    final floor = _flap.bottom - _cell.height * .26;
    for (final drop in _drops) {
      if (drop.taken > 0) {
        drop.taken = min(1, drop.taken + dt * 3);
        moving = true;
        continue;
      }
      if (drop.landed) continue;
      moving = true;
      drop
        ..speed += size.height * 3 * dt
        ..at += Offset(0, drop.speed * dt)
        ..angle += drop.spin * dt;
      // Snacks in front fall behind the glass, so they go down the middle.
      final lane =
          (_flap.left + _flap.width * .2) +
          (_drops.indexOf(drop) % 4) * _flap.width * .2;
      drop.at += Offset((lane - drop.at.dx) * min(1, dt * 3), 0);
      if (drop.at.dy >= floor) {
        drop
          ..at = Offset(drop.at.dx, floor)
          ..landed = true
          ..angle = (random.nextDouble() - .5) * .5;
        feel.play(
          Sfx.thud,
          buzz: Buzz.heavy,
          pitch: .85 + drop.snack.kind * .06,
        );
      }
    }
    _drops.removeWhere((drop) => drop.taken >= 1);
    // Only a few fit in the flap.
    while (_drops.where((drop) => drop.landed).length > 4) {
      _drops.remove(_drops.firstWhere((drop) => drop.landed));
    }
    return moving;
  }

  @override
  void draw(Canvas canvas) {
    final body = Rect.fromLTRB(4, 0, size.width - 4, size.height - 4);
    look.solid(canvas, pill(body, 26), look.color(4), lift: 8);
    look.recess(canvas, pill(_glass.inflate(6), 14));
    for (var i = 0; i < _shelves.length; i++) {
      _drawShelf(canvas, i);
    }
    // Falling snacks are behind the glass.
    for (final drop in _drops) {
      if (drop.landed) continue;
      _drawSnack(canvas, drop.snack, drop.at, drop.angle, 1);
    }
    canvas.drawPath(
      pill(_glass.inflate(6), 14),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withValues(alpha: .28),
            Colors.white.withValues(alpha: 0),
            Colors.white.withValues(alpha: .12),
          ],
          stops: const [0, .5, 1],
        ).createShader(_glass),
    );
    look.recess(canvas, pill(_flap, 14));
    for (final drop in _drops) {
      if (!drop.landed) continue;
      final up = drop.taken;
      _drawSnack(
        canvas,
        drop.snack,
        drop.at.translate(0, -up * size.height * .3),
        drop.angle,
        1 - up,
      );
    }
    // The flap itself covers the lower half.
    final cover = Rect.fromLTRB(
      _flap.left,
      _flap.top + _flap.height * .55,
      _flap.right,
      _flap.bottom,
    );
    look.solid(canvas, pill(cover, 12), shade(look.color(4), -.2), lift: 2);
    look.label(
      canvas,
      'PUSH',
      cover.center,
      cover.height * .45,
      color: look.on(shade(look.color(4), -.2)),
    );
  }

  void _drawShelf(Canvas canvas, int i) {
    final at = _place(i);
    final shelf = at.dy + _cell.height * .36;
    canvas.drawLine(
      Offset(at.dx - _cell.width * .46, shelf),
      Offset(at.dx + _cell.width * .46, shelf),
      stroke(4, shade(look.well, -.2)),
    );
    final twist = _twist[i];
    final row = _shelves[i];
    // The spiral pushes everything forward as it turns.
    for (var n = row.length - 1; n >= 0; n--) {
      final forward = n - (twist < .78 ? twist / .78 : 0);
      final scale = 1 - forward * .12;
      final spot = at.translate(0, -forward * _cell.height * .08);
      _drawSnack(canvas, row[n], spot, 0, scale.clamp(.5, 1.2));
    }
    // The spiral, seen from the front, as a turning zigzag of wire.
    final wire = Path();
    final wide = _cell.width * .42;
    for (var k = 0; k <= 40; k++) {
      final x = at.dx - wide + wide * 2 * k / 40;
      final y =
          shelf -
          _cell.height * .1 +
          sin(k / 40 * pi * 6 - twist * 2 * pi) * _cell.height * .07;
      k == 0 ? wire.moveTo(x, y) : wire.lineTo(x, y);
    }
    canvas.drawPath(wire, stroke(3, const Color(0xFFB9C2CF)));
    final tag = Rect.fromCenter(
      center: Offset(at.dx, shelf + _cell.height * .07),
      width: _cell.width * .3,
      height: _cell.height * .1,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(tag, const Radius.circular(4)),
      Paint()..color = const Color(0xFFFFFBF0),
    );
    look.label(
      canvas,
      '${String.fromCharCode(65 + i ~/ _columns)}${i % _columns + 1}',
      tag.center,
      tag.height * .75,
      color: const Color(0xFF3A2F45),
    );
  }

  void _drawSnack(
    Canvas canvas,
    _Snack snack,
    Offset at,
    double angle,
    double fade,
  ) {
    if (fade <= 0) return;
    final s = min(_cell.width, _cell.height) * .33 * (.6 + .4 * fade);
    final color = snack.color;
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.rotate(angle);
    switch (snack.kind) {
      case 0: // A crinkly bag of crisps.
        final bag = Path()
          ..moveTo(-s * .8, -s)
          ..lineTo(s * .8, -s)
          ..quadraticBezierTo(s * 1.05, 0, s * .8, s)
          ..lineTo(-s * .8, s)
          ..quadraticBezierTo(-s * 1.05, 0, -s * .8, -s)
          ..close();
        look.solid(canvas, bag, color, lift: 3);
        for (final y in [-s * .9, s * .9]) {
          canvas.drawLine(
            Offset(-s * .75, y),
            Offset(s * .75, y),
            stroke(s * .12, shade(color, -.2)),
          );
        }
        look.circle(
          canvas,
          Offset.zero,
          s * .4,
          const Color(0xFFF2C14E),
          lift: 1,
        );
      case 1: // A can.
        final can = Rect.fromCenter(
          center: Offset.zero,
          width: s * 1.1,
          height: s * 1.9,
        );
        look.solid(canvas, pill(can, s * .2), color, lift: 3);
        canvas.drawLine(
          Offset(-s * .5, -s * .1),
          Offset(s * .5, -s * .1),
          stroke(s * .3, Colors.white.withValues(alpha: .75)),
        );
      case 2: // A chocolate bar.
        final bar = Rect.fromCenter(
          center: Offset.zero,
          width: s * 1.9,
          height: s * 1.05,
        );
        look.solid(canvas, pill(bar, s * .15), color, lift: 3);
        canvas.drawRect(
          Rect.fromCenter(center: Offset.zero, width: s * .7, height: s * 1.05),
          Paint()..color = Colors.white.withValues(alpha: .7),
        );
      case 3: // A bouncy ball in a capsule.
        look.circle(canvas, Offset.zero, s * .95, color, lift: 3);
        canvas.drawPath(
          Emblem.star.at(Offset.zero, s * .5),
          Paint()..color = look.on(color),
        );
      default: // A cookie in its wrapper.
        look.circle(canvas, Offset.zero, s * .9, color, lift: 3);
        look.circle(
          canvas,
          Offset.zero,
          s * .62,
          const Color(0xFFD9A05B),
          lift: 1,
        );
        final chip = Paint()..color = const Color(0xFF5A3A28);
        for (var n = 0; n < 5; n++) {
          canvas.drawCircle(
            Offset.fromDirection(n * 1.3, s * .32),
            s * .08,
            chip,
          );
        }
    }
    canvas.restore();
  }
}
