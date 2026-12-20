import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import 'toy_state.dart';

class Loom extends StatefulWidget {
  const Loom({super.key});

  @override
  State<Loom> createState() => _LoomState();
}

/// Slide the shuttle across and back. Each pass weaves a row of cloth.
class _LoomState extends ToyState<Loom> {
  static const _most = 400;

  int _warps = 16;
  final _rows = <int>[];
  int _spool = 0;

  /// Where the shuttle is, from 0 (left) to 1 (right), and the side it set off from.
  double _shuttle = 0;
  bool _fromLeft = true;
  int? _finger;
  double _beat = 0;
  double _sinceSound = 0;

  Rect _frame = Rect.zero;
  double _row = 10;
  final _spools = <Rect>[];

  @override
  String get semanticLabel =>
      'Drag the shuttle across and back to weave. Tap a spool for a new color.';

  @override
  void layout() {
    final tall = size.height >= size.width;
    _spools.clear();
    final spool = min(56.0, size.width / 8);
    if (tall) {
      _frame = Rect.fromLTRB(22, 18, size.width - 22, size.height - spool - 34);
      for (var i = 0; i < 6; i++) {
        _spools.add(
          Rect.fromCenter(
            center: Offset(
              size.width * (i + .5) / 6,
              size.height - spool / 2 - 12,
            ),
            width: spool,
            height: spool,
          ),
        );
      }
    } else {
      _frame = Rect.fromLTRB(
        22,
        14,
        size.width - spool * 2 - 40,
        size.height - 14,
      );
      for (var i = 0; i < 6; i++) {
        _spools.add(
          Rect.fromCenter(
            center: Offset(
              size.width - spool * (i.isEven ? 1.6 : .6) - 14,
              size.height * (i ~/ 2 + .5) / 3,
            ),
            width: spool,
            height: spool,
          ),
        );
      }
    }
    _warps = (_frame.width / 22).floor().clamp(10, 30);
    _row = _frame.width / _warps * .9;
  }

  double get _fell => _frame.top + _frame.height * .36;

  @override
  void down(int pointer, Offset at) {
    for (var i = 0; i < _spools.length; i++) {
      if (!_spools[i].inflate(6).contains(at)) continue;
      _spool = i;
      feel.play(Sfx.pop, buzz: Buzz.medium, pitch: 1 + i * .05);
      return wake();
    }
    _finger ??= pointer;
    feel.play(Sfx.tick, buzz: Buzz.light);
    wake();
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    if (pointer != _finger) return;
    final before = _shuttle;
    _shuttle = (_shuttle + delta.dx / (_frame.width * .9)).clamp(0, 1);
    _sinceSound += (delta.dx).abs();
    if (_sinceSound > 18) {
      _sinceSound = 0;
      feel.play(Sfx.rub, buzz: Buzz.tick, volume: .5, pitch: 1.3);
    }
    // Across to the far side lays down a row.
    final arrived = _fromLeft
        ? before < 1 && _shuttle == 1
        : before > 0 && _shuttle == 0;
    if (arrived) _weave();
    wake();
  }

  void _weave() {
    _fromLeft = !_fromLeft;
    _rows.add(_spool);
    if (_rows.length > _most) _rows.removeAt(0);
    _beat = 1;
    // The beater packs the row in.
    feel.play(Sfx.thud, buzz: Buzz.heavy, pitch: 1.1);
    feel.play(Sfx.clack, buzz: Buzz.none, volume: .5, pitch: .8);
  }

  @override
  void up(int pointer) {
    if (pointer == _finger) _finger = null;
    wake();
  }

  @override
  bool step(double dt) {
    if (_beat <= 0) return false;
    _beat = max(0, _beat - dt * 5);
    return true;
  }

  Color _thread(int spool) => look.color(spool);

  @override
  void draw(Canvas canvas) {
    look.solid(
      canvas,
      pill(_frame, 18),
      const Color(0xFFD9A46A),
      lift: 8,
      light: true,
    );
    final inside = _frame.deflate(_frame.width * .05);
    look.recess(canvas, pill(inside, 10));
    final gap = inside.width / _warps;
    // Cloth is woven up to the fell line and rolls on down from there.
    final shown = ((_fell - inside.top + inside.height) / _row).ceil();
    final warp = look.dark ? const Color(0xFFE9E2D5) : const Color(0xFFF7F1E3);
    canvas.save();
    canvas.clipRect(inside);
    for (var w = 0; w < _warps; w++) {
      final x = inside.left + gap * (w + .5);
      canvas.drawLine(
        Offset(x, inside.top),
        Offset(x, inside.bottom),
        stroke(gap * .3, shade(warp, -.08)),
      );
    }
    final packed = _fell + _beat * _row * .6;
    for (var r = 0; r < min(shown, _rows.length); r++) {
      final row = _rows.length - 1 - r;
      final y = packed + r * _row;
      if (y > inside.bottom) break;
      final color = _thread(_rows[row]);
      canvas.drawRect(
        Rect.fromLTRB(inside.left, y, inside.right, y + _row),
        Paint()..color = color,
      );
      // Over and under: the warp shows on every other crossing.
      for (var w = 0; w < _warps; w++) {
        if ((w + row).isEven) continue;
        final x = inside.left + gap * (w + .5);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(x, y + _row / 2),
              width: gap * .5,
              height: _row * .92,
            ),
            Radius.circular(gap * .2),
          ),
          Paint()..color = warp,
        );
      }
      canvas.drawLine(
        Offset(inside.left, y + _row),
        Offset(inside.right, y + _row),
        stroke(1, shade(color, -.25)),
      );
    }
    canvas.restore();
    // The beater bar and the shuttle above the cloth.
    final beater = _fell - _row * .6 + _beat * _row * .6;
    look.solid(
      canvas,
      pill(
        Rect.fromLTRB(
          _frame.left + 6,
          beater - 9,
          _frame.right - 6,
          beater + 3,
        ),
      ),
      shade(const Color(0xFFD9A46A), -.15),
      lift: 4,
    );
    final shuttleX = inside.left + inside.width * (.05 + .9 * _shuttle);
    final shuttleY = _fell - _row * 3.2;
    final body = Path()
      ..moveTo(shuttleX - gap * 2.4, shuttleY)
      ..quadraticBezierTo(
        shuttleX,
        shuttleY - gap * .9,
        shuttleX + gap * 2.4,
        shuttleY,
      )
      ..quadraticBezierTo(
        shuttleX,
        shuttleY + gap * .9,
        shuttleX - gap * 2.4,
        shuttleY,
      )
      ..close();
    // A thread trails back to the cloth's edge.
    canvas.drawLine(
      Offset(shuttleX, shuttleY),
      Offset(_fromLeft ? inside.left : inside.right, _fell),
      stroke(2, _thread(_spool)),
    );
    look.solid(canvas, body, const Color(0xFFB07A48), lift: 6);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(shuttleX, shuttleY),
        width: gap * 1.6,
        height: gap * .5,
      ),
      Paint()..color = _thread(_spool),
    );
    for (var i = 0; i < _spools.length; i++) {
      final box = _spools[i];
      final chosen = i == _spool;
      look.solid(
        canvas,
        pill(box.deflate(box.width * (chosen ? .02 : .1)), box.width * .2),
        _thread(i),
        lift: chosen ? 2 : 5,
      );
      final band = stroke(2, shade(_thread(i), -.25));
      for (var k = 1; k < 4; k++) {
        final y = box.top + box.height * k / 4;
        canvas.drawLine(
          Offset(box.left + box.width * .18, y),
          Offset(box.right - box.width * .18, y),
          band,
        );
      }
    }
  }
}
