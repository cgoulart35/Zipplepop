import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import 'toy_state.dart';

class BeatGrid extends StatefulWidget {
  const BeatGrid({super.key});

  @override
  State<BeatGrid> createState() => _BeatGridState();
}

/// Tap squares on and off. The beat goes round a few times, then rests.
class _BeatGridState extends ToyState<BeatGrid> {
  static const _steps = 8;
  static const _beat = .26;
  static const _rounds = 4;

  /// Each row's sound, from high to low: always in tune together.
  static const _sounds = [
    (Sfx.chime, 1.5, Buzz.none),
    (Sfx.note, 1.335, Buzz.none),
    (Sfx.pluck, 1.0, Buzz.tick),
    (Sfx.clack, 1.0, Buzz.light),
    (Sfx.thud, 1.0, Buzz.medium),
  ];

  final _on = List.generate(_sounds.length, (_) => List.filled(_steps, false));
  final _glow = List.generate(_sounds.length, (_) => List.filled(_steps, 0.0));
  final _painting = <int, bool>{};
  int _at = -1;
  double _clock = 0;
  int _left = 0;

  Rect _grid = Rect.zero;
  bool _across = true;
  Rect _clear = Rect.zero;

  @override
  String get semanticLabel => 'Tap squares to build a beat that plays itself.';

  @override
  void initState() {
    super.initState();
    for (final i in [0, 4]) {
      _on[4][i] = true;
    }
    for (final i in [2, 6]) {
      _on[3][i] = true;
    }
  }

  @override
  void layout() {
    _across = size.width >= size.height * .9;
    final rows = _across ? _sounds.length : _steps;
    final cols = _across ? _steps : _sounds.length;
    final cell = min((size.width - 32) / cols, (size.height - 110) / rows);
    _grid = Rect.fromCenter(
      center: Offset(size.width / 2, (size.height - 70) / 2),
      width: cell * cols,
      height: cell * rows,
    );
    _clear = Rect.fromCenter(
      center: Offset(size.width / 2, size.height - 38),
      width: 130,
      height: 46,
    );
  }

  double get _cell =>
      _across ? _grid.width / _steps : _grid.width / _sounds.length;

  Rect _box(int row, int step) {
    final (x, y) = _across ? (step, row) : (row, step);
    return Rect.fromLTWH(
      _grid.left + x * _cell,
      _grid.top + y * _cell,
      _cell,
      _cell,
    ).deflate(_cell * .07);
  }

  (int, int)? _under(Offset at) {
    if (!_grid.contains(at)) return null;
    final x = ((at.dx - _grid.left) / _cell).floor(),
        y = ((at.dy - _grid.top) / _cell).floor();
    return _across ? (y, x) : (x, y);
  }

  @override
  void down(int pointer, Offset at) {
    if (_clear.inflate(6).contains(at)) {
      for (final row in _on) {
        row.fillRange(0, _steps, false);
      }
      feel.play(Sfx.rub, buzz: Buzz.medium);
      return wake();
    }
    final cell = _under(at);
    if (cell == null) {
      feel.play(Sfx.tick, buzz: Buzz.light);
      _play();
      return;
    }
    final turnOn = !_on[cell.$1][cell.$2];
    _painting[pointer] = turnOn;
    _set(cell, turnOn);
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    final turnOn = _painting[pointer];
    final cell = _under(at);
    if (turnOn == null || cell == null) return;
    if (_on[cell.$1][cell.$2] != turnOn) _set(cell, turnOn);
  }

  @override
  void up(int pointer) => _painting.remove(pointer);

  void _set((int, int) cell, bool turnOn) {
    final (row, at) = cell;
    _on[row][at] = turnOn;
    if (turnOn) {
      _hit(row, at, .7);
    } else {
      feel.play(Sfx.tick, buzz: Buzz.light, volume: .4);
    }
    _play();
  }

  /// Plays round again from wherever it is.
  void _play() {
    if (_left == 0) {
      _at = -1;
      _clock = _beat;
    }
    _left = _rounds * _steps;
    wake();
  }

  void _hit(int row, int at, double volume) {
    final (sound, pitch, buzz) = _sounds[row];
    feel.play(sound, buzz: buzz, pitch: pitch, volume: volume);
    _glow[row][at] = 1;
  }

  @override
  bool step(double dt) {
    var moving = false;
    for (final row in _glow) {
      for (var i = 0; i < _steps; i++) {
        if (row[i] > 0) {
          row[i] = max(0, row[i] - dt * 3.5);
          moving = true;
        }
      }
    }
    if (_left > 0) {
      _clock += dt;
      while (_clock >= _beat && _left > 0) {
        _clock -= _beat;
        _at = (_at + 1) % _steps;
        _left--;
        for (var row = 0; row < _sounds.length; row++) {
          if (_on[row][_at]) _hit(row, _at, row < 2 ? .5 : .6);
        }
      }
      if (_left == 0) _at = -1;
      moving = true;
    }
    return moving;
  }

  @override
  void draw(Canvas canvas) {
    look.solid(
      canvas,
      pill(_grid.inflate(_cell * .25), _cell * .3),
      shade(look.well, -.04),
      lift: 6,
      light: true,
    );
    if (_at >= 0) {
      final first = _box(0, _at), last = _box(_sounds.length - 1, _at);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          first.expandToInclude(last).inflate(_cell * .06),
          Radius.circular(_cell * .2),
        ),
        Paint()..color = look.ink.withValues(alpha: .1),
      );
    }
    for (var row = 0; row < _sounds.length; row++) {
      for (var at = 0; at < _steps; at++) {
        final box = _box(row, at);
        final glow = _glow[row][at];
        // Every fourth step is set off, to show where the bar begins.
        final color = look.color(row);
        if (_on[row][at]) {
          look.solid(
            canvas,
            pill(box.inflate(glow * _cell * .05), _cell * .18),
            Color.lerp(color, Colors.white, glow * .45)!,
            lift: 4 - glow * 2,
          );
        } else {
          final empty = at % 4 == 0
              ? shade(look.well, -.12)
              : shade(look.well, -.06);
          look.recess(canvas, pill(box.deflate(_cell * .04), _cell * .16));
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              box.deflate(_cell * .04),
              Radius.circular(_cell * .16),
            ),
            Paint()
              ..color = Color.lerp(empty, color, .14)!.withValues(alpha: .6),
          );
        }
      }
    }
    look.button(canvas, _clear, 'Clear', look.color(1));
  }
}
