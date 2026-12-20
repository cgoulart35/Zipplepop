import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import 'toy_state.dart';

class Scratch extends StatefulWidget {
  const Scratch({super.key});

  @override
  State<Scratch> createState() => _ScratchState();
}

/// Scratch the coating off to find a pattern, then put it back.
class _ScratchState extends ToyState<Scratch> {
  static const _cell = 20.0;
  static const _maxPoints = 2600;

  final _lines = <List<Offset>>[];
  final _active = <int, List<Offset>>{};
  final _cleared = <int>{};
  int _points = 0;
  int _picture = 0;
  double _travel = 0;
  double _brush = 24;
  Rect _card = Rect.zero;
  Rect _button = Rect.zero;

  /// How far the new coating has rolled on, or null when it isn't.
  double? _roll;

  @override
  String get semanticLabel => 'Scratch it all off, then tap Again.';

  @override
  void layout() {
    _card = Rect.fromLTWH(
      14,
      10,
      max(40, size.width - 28),
      max(40, size.height - 84),
    );
    _button = Rect.fromCenter(
      center: Offset(size.width / 2, size.height - 38),
      width: 130,
      height: 46,
    );
    _brush = (size.shortestSide * .062).clamp(20.0, 38.0);
    _reset();
    _roll = null;
  }

  void _reset() {
    _lines.clear();
    _active.clear();
    _cleared.clear();
    _points = 0;
  }

  void _clear(Offset at) {
    for (var y = at.dy - _brush; y <= at.dy + _brush; y += _cell) {
      for (var x = at.dx - _brush; x <= at.dx + _brush; x += _cell) {
        if (!_card.contains(Offset(x, y))) continue;
        _cleared.add((y ~/ _cell) * 1000 + x ~/ _cell);
      }
    }
  }

  @override
  void down(int pointer, Offset at) {
    if (_roll != null) return;
    if (_lines.isNotEmpty && _button.inflate(6).contains(at)) {
      _roll = 0;
      _active.clear();
      feel.play(Sfx.thud, buzz: Buzz.heavy, volume: .6);
      return wake();
    }
    final line = [at];
    _active[pointer] = line;
    _lines.add(line);
    _points++;
    _clear(at);
    feel.play(Sfx.scrape, buzz: Buzz.medium);
    wake();
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    final line = _active[pointer];
    if (line == null || (line.last - at).distance < 4) return;
    final before = _cleared.length;
    line.add(at);
    _points++;
    _clear(at);
    _travel += delta.distance;
    if (_travel > 11) {
      _travel = 0;
      // Scraping fresh coating feels rougher than bare card.
      final fresh = _cleared.length > before;
      feel.play(
        Sfx.scrape,
        buzz: fresh ? Buzz.medium : Buzz.tick,
        pitch: (fresh ? .9 : .6) + random.nextDouble() * .3,
        volume: fresh ? 1 : .4,
      );
    }
    while (_points > _maxPoints && _lines.length > 1) {
      _lines.first.removeAt(0);
      _points--;
      if (_lines.first.isEmpty) _lines.removeAt(0);
    }
    wake();
  }

  @override
  void up(int pointer) => _active.remove(pointer);

  @override
  bool step(double dt) {
    final roll = _roll;
    if (roll == null) return false;
    final next = roll + dt * 1.6;
    if ((next * 14).floor() != (roll * 14).floor()) {
      feel.play(Sfx.zip, buzz: Buzz.light, pitch: .6 + next * .5);
    }
    _roll = next;
    if (next < 1) return true;
    _roll = null;
    _reset();
    _picture++;
    feel.play(Sfx.clack, buzz: Buzz.heavy, pitch: .9);
    return false;
  }

  void _drawPicture(Canvas canvas) {
    final c = _card.center;
    final reach = _card.longestSide * .6;
    final paint = Paint();
    switch (_picture % 4) {
      case 0: // Rings.
        for (var i = 11; i >= 0; i--) {
          canvas.drawCircle(
            c,
            reach * (i + 1) / 12,
            paint..color = look.color(i),
          );
        }
      case 1: // Sun rays.
        for (var i = 0; i < 18; i++) {
          canvas.drawPath(
            Path()..addPolygon([
              c,
              c + Offset.fromDirection(i * pi / 9, reach * 1.2),
              c + Offset.fromDirection((i + 1) * pi / 9, reach * 1.2),
            ], true),
            paint..color = look.color(i),
          );
        }
        canvas.drawCircle(
          c,
          _card.shortestSide * .2,
          paint..color = look.color(2),
        );
      case 2: // Diagonal stripes.
        paint.strokeWidth = 46;
        for (var i = -20; i < 40; i++) {
          final x = _card.left + i * 46.0 * 1.414;
          canvas.drawLine(
            Offset(x, _card.top - 30),
            Offset(x + _card.height + 60, _card.bottom + 30),
            paint..color = look.color(i + 24),
          );
        }
      default: // Dots.
        canvas.drawRect(_card, paint..color = look.color(5));
        var row = 0;
        for (var y = _card.top; y < _card.bottom + 30; y += 46, row++) {
          for (var x = _card.left; x < _card.right + 30; x += 54) {
            canvas.drawCircle(
              Offset(x + (row.isOdd ? 27 : 0), y),
              17,
              paint..color = look.color(row + x ~/ 54),
            );
          }
        }
    }
  }

  @override
  void draw(Canvas canvas) {
    final card = pill(_card, 26);
    look.solid(canvas, card, look.color(3));
    canvas.save();
    canvas.clipPath(card);
    _drawPicture(canvas);
    canvas.saveLayer(_card, Paint());
    final foil = look.dark ? const Color(0xFF8B90A8) : const Color(0xFFB9BCC8);
    final coating = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          shade(foil, .25),
          foil,
          shade(foil, .3),
          shade(foil, -.08),
          shade(foil, .2),
        ],
      ).createShader(_card);
    canvas.drawRect(_card, coating);
    final eraser = Paint()
      ..blendMode = BlendMode.clear
      ..style = PaintingStyle.stroke
      ..strokeWidth = _brush * 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (final line in _lines) {
      canvas.drawPath(
        Path()
          ..moveTo(line.first.dx, line.first.dy)
          ..lineTo(line.first.dx + .1, line.first.dy)
          ..addPolygon(line, false),
        eraser,
      );
    }
    if (_roll case final roll?) {
      canvas.drawRect(
        Rect.fromLTWH(_card.left, _card.top, _card.width, _card.height * roll),
        coating,
      );
    }
    canvas.restore();
    canvas.restore();
    if (_roll case final roll?) {
      look.solid(
        canvas,
        pill(
          Rect.fromCenter(
            center: Offset(_card.center.dx, _card.top + _card.height * roll),
            width: _card.width + 16,
            height: 34,
          ),
        ),
        look.color(0),
      );
    } else if (_lines.isNotEmpty) {
      look.solid(canvas, pill(_button), look.color(1), lift: 4);
      look.label(
        canvas,
        'Again',
        _button.center,
        19,
        color: look.on(look.color(1)),
      );
    }
  }
}
