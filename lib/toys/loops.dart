import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import 'toy_state.dart';

class LoopDrawer extends StatefulWidget {
  const LoopDrawer({super.key});

  @override
  State<LoopDrawer> createState() => _LoopDrawerState();
}

/// A toothed wheel rolls round inside a ring, and a pen in it draws loops.
class _LoopDrawerState extends ToyState<LoopDrawer> {
  /// Each wheel's size against the ring, and how far out its pen sits.
  static const _wheels = [
    (5 / 12, .78),
    (3 / 7, .7),
    (2 / 5, .86),
    (4 / 9, .6),
    (3 / 10, .8),
  ];
  static const _teeth = 48;
  static const _most = 24000;

  final _lines = <(Color, List<Offset>)>[];
  int _wheel = 0;
  int _ink = 0;
  double _turn = 0;
  double _drawn = 0;
  int? _finger;
  double? _angle;
  int _tooth = 0;
  int _loops = 0;

  Offset _center = Offset.zero;
  double _ring = 100;
  Rect _swap = Rect.zero;
  Rect _clear = Rect.zero;

  @override
  String get semanticLabel =>
      'Drag round and round to draw loops. Tap Wheel to swap the wheel.';

  @override
  void layout() {
    final tall = size.height >= size.width;
    if (tall) {
      _center = Offset(size.width / 2, (size.height - 80) / 2);
      _ring = min(size.width * .45, (size.height - 80) * .45);
      _swap = Rect.fromCenter(
        center: Offset(size.width / 2 - 78, size.height - 38),
        width: 130,
        height: 46,
      );
      _clear = _swap.shift(const Offset(156, 0));
    } else {
      _center = Offset((size.width - 160) / 2, size.height / 2);
      _ring = min((size.width - 160) * .45, size.height * .45);
      _swap = Rect.fromCenter(
        center: Offset(size.width - 82, size.height / 2 - 34),
        width: 130,
        height: 46,
      );
      _clear = _swap.shift(const Offset(0, 68));
    }
    _lines.clear();
  }

  double get _small => _ring * _wheels[_wheel].$1;

  Offset _pen(double turn) {
    final small = _small;
    final roll = -turn * (_ring - small) / small;
    return _center +
        Offset.fromDirection(turn, _ring - small) +
        Offset.fromDirection(roll, small * _wheels[_wheel].$2);
  }

  @override
  void down(int pointer, Offset at) {
    if (_swap.inflate(6).contains(at)) {
      _wheel = (_wheel + 1) % _wheels.length;
      feel.play(Sfx.clack, buzz: Buzz.medium, pitch: 1.1);
      return wake();
    }
    if (_clear.inflate(6).contains(at)) {
      _lines.clear();
      feel.play(Sfx.peel, buzz: Buzz.medium);
      return wake();
    }
    if (_finger != null) return;
    _finger = pointer;
    _angle = (at - _center).direction;
    _lines.add((look.color(_ink++), [_pen(_turn)]));
    _drawn = 0;
    _loops = 0;
    feel.play(Sfx.tick, buzz: Buzz.light);
    wake();
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    if (pointer != _finger) return;
    if ((at - _center).distance < 12) return;
    final angle = (at - _center).direction;
    final turned = wrapAngle(angle - (_angle ?? angle));
    _angle = angle;
    final line = _lines.last.$2;
    final steps = (turned.abs() / .015).ceil();
    for (var i = 0; i < steps; i++) {
      _turn += turned / steps;
      line.add(_pen(_turn));
    }
    _drawn += turned;
    _trim();
    final tooth = (_turn / (2 * pi) * _teeth).floor();
    if (tooth != _tooth) {
      _tooth = tooth;
      feel.play(
        Sfx.tick,
        buzz: Buzz.tick,
        volume: .3,
        pitch: 1.5 + random.nextDouble() * .2,
      );
    }
    // The pattern closes once the wheel is back where it started.
    final whole = _closes(_wheels[_wheel].$1);
    final loops = (_drawn.abs() / (2 * pi * whole)).floor();
    if (loops > _loops) {
      _loops = loops;
      feel.play(Sfx.chime, buzz: Buzz.medium, volume: .6);
    }
    wake();
  }

  /// How many times round the ring before a wheel of [small] meets its start.
  int _closes(double small) {
    for (var turns = 1; turns <= 12; turns++) {
      final x = turns / small;
      if ((x - x.round()).abs() < 1e-6) return turns;
    }
    return 12;
  }

  void _trim() {
    var total = _lines.fold(0, (sum, line) => sum + line.$2.length);
    while (total > _most && _lines.length > 1) {
      total -= _lines.removeAt(0).$2.length;
    }
  }

  @override
  void up(int pointer) {
    if (pointer == _finger) {
      _finger = null;
      _angle = null;
    }
  }

  @override
  bool step(double dt) => false;

  @override
  void draw(Canvas canvas) {
    final paper = look.dark ? const Color(0xFF1E2230) : const Color(0xFFFFFCF4);
    look.solid(
      canvas,
      pill(Rect.fromCircle(center: _center, radius: _ring * 1.12), _ring * .12),
      paper,
      lift: 6,
      light: true,
    );
    for (final (color, points) in _lines) {
      if (points.length < 2) continue;
      canvas.drawPath(Path()..addPolygon(points, false), stroke(2, color));
    }
    // The ring, with its teeth on the inside, see-through like plastic.
    final plastic = look.color(4).withValues(alpha: .28);
    final ring = Path()
      ..fillType = PathFillType.evenOdd
      ..addOval(Rect.fromCircle(center: _center, radius: _ring * 1.1))
      ..addPolygon([
        for (var i = 0; i < 192; i++)
          _center +
              Offset.fromDirection(
                i * 2 * pi / 192,
                _ring + (i.isEven ? 0 : _ring * .025),
              ),
      ], true);
    canvas.drawPath(ring, Paint()..color = plastic);
    canvas.drawPath(ring, stroke(1.2, look.color(4).withValues(alpha: .5)));
    final small = _small;
    final hub = _center + Offset.fromDirection(_turn, _ring - small);
    final roll = -_turn * (_ring - small) / small;
    final wheel = Path()
      ..addPolygon([
        for (var i = 0; i < 72; i++)
          hub +
              Offset.fromDirection(
                roll + i * 2 * pi / 72,
                small * (i.isEven ? 1 : .97),
              ),
      ], true);
    canvas.drawPath(
      wheel,
      Paint()..color = look.color(2).withValues(alpha: .35),
    );
    canvas.drawPath(
      wheel,
      stroke(1.2, shade(look.color(2), -.3).withValues(alpha: .6)),
    );
    for (var k = 1; k < 4; k++) {
      final hole = hub + Offset.fromDirection(roll + k * 2.1, small * .22 * k);
      canvas.drawCircle(
        hole,
        3,
        Paint()..color = shade(look.color(2), -.3).withValues(alpha: .5),
      );
    }
    final pen = _pen(_turn);
    canvas.drawCircle(
      pen,
      6,
      Paint()..color = _lines.isEmpty ? look.ink : _lines.last.$1,
    );
    canvas.drawCircle(pen, 6, stroke(1.5, Colors.white.withValues(alpha: .8)));
    look.button(canvas, _swap, 'Wheel', look.color(1));
    look.button(canvas, _clear, 'New', look.color(3));
  }
}
