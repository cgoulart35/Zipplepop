import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import 'toy_state.dart';

class Pottery extends StatefulWidget {
  const Pottery({super.key});

  @override
  State<Pottery> createState() => _PotteryState();
}

/// Lean on the spinning clay to shape it. Then glaze it.
class _PotteryState extends ToyState<Pottery> {
  static const _rows = 40;

  /// How wide the clay is at each height, from the bottom, as a share of its
  /// widest start. The height is how many rows are in use.
  List<double> _shape = [];
  double _height = 0;
  double _clay = 0;
  double _spin = 0;
  double _speed = 0;
  final _fingers = <int, Offset>{};
  double _sinceSound = 0;
  Color? _glaze;
  double _gloss = 0;
  int _pot = 0;

  Offset _foot = Offset.zero;
  double _unit = 100;
  Rect _glazeButton = Rect.zero;
  Rect _newButton = Rect.zero;

  @override
  String get semanticLabel =>
      'Press on the clay while it spins to shape it, then tap Glaze.';

  @override
  void initState() {
    super.initState();
    _lump();
  }

  void _lump() {
    _shape = [
      for (var i = 0; i < _rows; i++) i < 16 ? 1 - pow(i / 16, 3) * .25 : 0,
    ];
    _height = 16;
    _clay = _volume();
    _glaze = null;
    _gloss = 0;
  }

  double _volume() {
    var total = 0.0;
    for (var i = 0; i < _height.ceil(); i++) {
      total += _shape[i] * _shape[i];
    }
    return total;
  }

  @override
  void layout() {
    final tall = size.height >= size.width;
    _unit = min(size.width * (tall ? .3 : .22), size.height * .26);
    _foot = Offset(
      size.width * (tall ? .5 : .42),
      size.height * (tall ? .74 : .8),
    );
    _glazeButton = Rect.fromCenter(
      center: tall
          ? Offset(size.width / 2 - 78, size.height - 38)
          : Offset(size.width - 90, size.height * .4),
      width: 130,
      height: 46,
    );
    _newButton = _glazeButton.shift(
      tall ? const Offset(156, 0) : const Offset(0, 64),
    );
  }

  double get _row => _unit * 1.9 / _rows * 2.2;

  @override
  void down(int pointer, Offset at) {
    if (_glazeButton.inflate(6).contains(at)) {
      _glaze = look.color(_pot++);
      _gloss = 0;
      feel.play(Sfx.splash, buzz: Buzz.medium, pitch: 1.2);
      feel.play(Sfx.chime, buzz: Buzz.none, volume: .4);
      return wake();
    }
    if (_newButton.inflate(6).contains(at)) {
      _lump();
      feel.play(Sfx.thud, buzz: Buzz.heavy, pitch: .8);
      return wake();
    }
    _fingers[pointer] = at;
    feel.play(Sfx.rub, buzz: Buzz.light, pitch: .8);
    wake();
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    if (!_fingers.containsKey(pointer)) return;
    _fingers[pointer] = at;
    wake();
  }

  @override
  void up(int pointer) {
    _fingers.remove(pointer);
    wake();
  }

  /// Hands push the clay in where they touch, and it rises to make up for it.
  void _shapeUnder(Offset at, double dt) {
    final row = (_foot.dy - at.dy) / _row;
    final reach = (at.dx - _foot.dx).abs() / _unit;
    if (row < 0 || row > _height + 1.5) return;
    final rows = _height.ceil();
    if (row > _height - .8 && reach < _shape[rows - 1] && _height > 5) {
      // Pressing down on the top flattens it, and it spreads out.
      final before = _volume();
      _height = max(5, _height - dt * 6);
      final after = _volume();
      final grow = sqrt(before / max(.01, after));
      for (var i = 0; i < _height.ceil(); i++) {
        _shape[i] = min(1.6, _shape[i] * grow);
      }
      _clay = _volume();
      return _whir(dt);
    }
    var touched = false;
    for (var i = 0; i < _height.ceil(); i++) {
      final near = exp(-pow((i - row) / 2.2, 2));
      if (near < .05) continue;
      final r = _shape[i];
      if (reach >= r) continue;
      // Pushes in no further than a thin wall at the middle.
      _shape[i] = max(.08, r + (reach - r) * min(1, dt * 7 * near));
      touched = true;
    }
    if (!touched) return;
    // The squeezed clay goes up, so the amount of clay stays the same.
    var spare = _clay - _volume();
    while (spare > .001 && _height < _rows - 1) {
      final top = _height.floor();
      final width = max(.08, _shape[max(0, top - 1)] * .98);
      final room = width * width * (top + 1 - _height);
      if (spare < room) {
        _height += spare / (width * width);
        _shape[top] = width;
        spare = 0;
      } else {
        _shape[top] = width;
        _height = top + 1.0;
        spare -= room;
      }
    }
    _whir(dt);
  }

  void _whir(double dt) {
    _sinceSound += dt;
    if (_sinceSound > .09) {
      _sinceSound = 0;
      feel.play(
        Sfx.rub,
        buzz: Buzz.tick,
        volume: .55,
        pitch: .8 + random.nextDouble() * .2,
      );
    }
  }

  @override
  bool step(double dt) {
    var moving = false;
    final target = _fingers.isEmpty ? 0.0 : 6.0;
    _speed += (target - _speed) * (1 - exp(-(target > 0 ? 4 : 1.2) * dt));
    if (_speed < .05 && _fingers.isEmpty) {
      _speed = 0;
    } else {
      _spin += _speed * dt;
      moving = true;
    }
    for (final at in _fingers.values) {
      _shapeUnder(at, dt);
    }
    if (_glaze != null && _gloss < 1) {
      _gloss = min(1, _gloss + dt * 1.5);
      moving = true;
    }
    return moving;
  }

  @override
  void draw(Canvas canvas) {
    // The wheel head and the tray around it.
    final wheel = Rect.fromCenter(
      center: _foot.translate(0, _unit * .1),
      width: _unit * 3.2,
      height: _unit * .5,
    );
    look.solid(
      canvas,
      Path()..addOval(wheel.inflate(_unit * .12)),
      look.color(4),
      lift: 8,
    );
    look.solid(
      canvas,
      Path()..addOval(wheel),
      const Color(0xFFB9C2CF),
      lift: 2,
    );
    // Spokes show the wheel turning.
    canvas.save();
    canvas.clipPath(Path()..addOval(wheel));
    for (var i = 0; i < 6; i++) {
      final x = sin(_spin + i * pi / 3);
      if (cos(_spin + i * pi / 3) < 0) continue;
      canvas.drawLine(
        Offset(_foot.dx + x * wheel.width / 2, wheel.top),
        Offset(_foot.dx + x * wheel.width / 2, wheel.bottom),
        stroke(3, Colors.black.withValues(alpha: .12)),
      );
    }
    canvas.restore();
    final clay = look.dark ? const Color(0xFFB87A55) : const Color(0xFFC98D62);
    final color = _glaze == null ? clay : Color.lerp(clay, _glaze, _gloss)!;
    final right = <Offset>[], left = <Offset>[];
    final rows = _height.ceil();
    for (var i = 0; i <= rows; i++) {
      final r = _shape[min(i, rows - 1)] * _unit;
      final y = _foot.dy - min(i.toDouble(), _height) * _row;
      right.add(Offset(_foot.dx + r, y));
      left.add(Offset(_foot.dx - r, y));
    }
    final body = Path()..addPolygon([...right, ...left.reversed], true);
    look.solid(canvas, body, color, lift: 4);
    canvas.save();
    canvas.clipPath(body);
    // Throwing rings run round it as it spins.
    final ring = stroke(2.2, shade(color, -.18).withValues(alpha: .6));
    for (var i = 1; i < rows; i += 2) {
      final r = _shape[i] * _unit;
      final y = _foot.dy - i * _row;
      final wobble = sin(_spin * 3 + i) * r * .15;
      canvas.drawLine(
        Offset(_foot.dx - r, y + wobble * .05),
        Offset(_foot.dx + r, y - wobble * .05),
        ring,
      );
    }
    // A wet shine, or the glaze's gloss.
    canvas.drawRect(
      Rect.fromLTWH(_foot.dx - _unit * .55, 0, _unit * .2, size.height),
      Paint()..color = Colors.white.withValues(alpha: .16 + .2 * _gloss),
    );
    canvas.restore();
    // The rim seen from above.
    final top = _foot.dy - _height * _row;
    final rim = _shape[max(0, rows - 1)] * _unit;
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(_foot.dx, top),
        width: rim * 2,
        height: rim * .4,
      ),
      Paint()..color = shade(color, -.12),
    );
    if (rim > _unit * .25) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(_foot.dx, top + 1),
          width: rim * 1.5,
          height: rim * .26,
        ),
        Paint()..color = shade(color, -.35),
      );
    }
    for (final at in _fingers.values) {
      canvas.drawCircle(
        at,
        16,
        Paint()..color = look.ink.withValues(alpha: .12),
      );
    }
    look.button(canvas, _glazeButton, 'Glaze', look.color(1));
    look.button(canvas, _newButton, 'New', look.color(3));
  }
}
