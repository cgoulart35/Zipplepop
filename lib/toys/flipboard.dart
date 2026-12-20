import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import 'toy_state.dart';

class FlipBoard extends StatefulWidget {
  const FlipBoard({super.key});

  @override
  State<FlipBoard> createState() => _FlipBoardState();
}

/// A station board: tap, and every letter clatters round to the next words.
class _FlipBoardState extends ToyState<FlipBoard> {
  static const _letters = " ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789!?.'";
  static const _messages = [
    'HELLO THERE',
    'TEA TIME',
    'NICE AND SLOW',
    'SUNNY LATER',
    'SNACK BREAK',
    'BIG STRETCH',
    'ALL ABOARD',
    'CALM SEAS AHEAD',
    'YOU ARE DOING FINE',
    'GOOD NIGHT MOON',
    'TRAIN 7 ON TIME',
    'WAVE HELLO',
  ];

  int _columns = 6, _rows = 4;
  List<int> _now = [], _goal = [];

  /// Each tile's flip, from 0 to 1, and how long until it may start.
  List<double> _turn = [], _wait = [];
  int _message = -1;
  final _drags = <int, ({int tile, double pulled, bool moved})>{};
  double _due = 0;
  Rect _board = Rect.zero;
  Size _tile = Size.zero;

  @override
  String get semanticLabel => 'Tap for new words, or drag a letter to flip it.';

  @override
  void layout() {
    final tall = size.height >= size.width;
    _columns = tall ? 6 : 11;
    _rows = tall ? 5 : 3;
    final most = Size((size.width - 32) / _columns, (size.height - 40) / _rows);
    final w = min(most.width, most.height / 1.42);
    _tile = Size(w, w * 1.42);
    _board = Rect.fromCenter(
      center: size.center(Offset.zero),
      width: w * _columns,
      height: _tile.height * _rows,
    );
    final count = _columns * _rows;
    _now = List.filled(count, 0);
    _goal = List.filled(count, 0);
    _turn = List.filled(count, 0);
    _wait = List.filled(count, 0);
    _show(max(0, _message), now: true);
  }

  /// Fits [text]'s words into lines, in the middle of the board.
  List<int> _arrange(String text) {
    final lines = <String>[];
    for (final word in text.split(' ')) {
      if (lines.isNotEmpty && lines.last.length + 1 + word.length <= _columns) {
        lines.last = '${lines.last} $word';
      } else {
        lines.add(word);
      }
    }
    final cells = List.filled(_columns * _rows, 0);
    final top = max(0, (_rows - lines.length) ~/ 2);
    for (var l = 0; l < min(lines.length, _rows); l++) {
      final line = lines[l];
      final left = max(0, (_columns - line.length) ~/ 2);
      for (var c = 0; c < min(line.length, _columns); c++) {
        cells[(top + l) * _columns + left + c] = _letters.indexOf(line[c]);
      }
    }
    return cells;
  }

  void _show(int message, {bool now = false}) {
    _message = message;
    final cells = _arrange(_messages[message % _messages.length]);
    for (var i = 0; i < cells.length; i++) {
      _goal[i] = cells[i];
      if (now) _now[i] = cells[i];
      // A wave runs across the board.
      _wait[i] = (i % _columns) * .035 + (i ~/ _columns) * .05;
    }
  }

  int? _tileAt(Offset at) {
    if (!_board.contains(at)) return null;
    final column = ((at.dx - _board.left) / _tile.width).floor();
    final row = ((at.dy - _board.top) / _tile.height).floor();
    return row.clamp(0, _rows - 1) * _columns + column.clamp(0, _columns - 1);
  }

  @override
  void down(int pointer, Offset at) {
    final tile = _tileAt(at);
    if (tile != null) _drags[pointer] = (tile: tile, pulled: 0, moved: false);
    feel.play(Sfx.tick, buzz: Buzz.light);
    wake();
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    final drag = _drags[pointer];
    if (drag == null) return;
    var pulled = drag.pulled + delta.dy.abs();
    final tile = drag.tile;
    while (pulled > _tile.height * .3) {
      pulled -= _tile.height * .3;
      _now[tile] = (_now[tile] + 1) % _letters.length;
      _goal[tile] = _now[tile];
      _turn[tile] = 1;
      feel.play(Sfx.tick, buzz: Buzz.tick, volume: .6, pitch: 1.3);
    }
    _drags[pointer] = (
      tile: tile,
      pulled: pulled,
      moved: drag.moved || delta.distance > 2,
    );
    wake();
  }

  @override
  void up(int pointer) {
    final drag = _drags.remove(pointer);
    // A tap, not a drag, changes the words.
    if (drag != null && !drag.moved) {
      _show(_message + 1);
      feel.play(Sfx.click, buzz: Buzz.medium, pitch: .8);
    }
    wake();
  }

  @override
  bool step(double dt) {
    var moving = false;
    var flipped = 0;
    _due += dt;
    // Flaps fall one after another, about 22 a second for each tile.
    final ticks = (_due / .045).floor();
    _due -= ticks * .045;
    for (var i = 0; i < _now.length; i++) {
      if (_turn[i] > 0) {
        _turn[i] = max(0, _turn[i] - dt * 22);
        moving = true;
      }
      if (_now[i] == _goal[i]) continue;
      moving = true;
      if (_wait[i] > 0) {
        _wait[i] -= dt;
        continue;
      }
      for (var t = 0; t < ticks && _now[i] != _goal[i]; t++) {
        _now[i] = (_now[i] + 1) % _letters.length;
        _turn[i] = 1;
        flipped++;
      }
      if (_now[i] == _goal[i] && _goal[i] != 0) {
        feel.play(Sfx.click, buzz: Buzz.none, volume: .3, pitch: 1.1);
      }
    }
    if (flipped > 0) {
      feel.play(
        Sfx.tick,
        buzz: Buzz.tick,
        volume: min(.55, .2 + flipped * .02),
        pitch: .9 + random.nextDouble() * .3,
      );
    }
    return moving;
  }

  @override
  void draw(Canvas canvas) {
    look.solid(
      canvas,
      pill(_board.inflate(12), 16),
      const Color(0xFF262A35),
      lift: 8,
    );
    for (var i = 0; i < _now.length; i++) {
      _drawTile(canvas, i);
    }
  }

  void _drawTile(Canvas canvas, int i) {
    final box = Rect.fromLTWH(
      _board.left + (i % _columns) * _tile.width,
      _board.top + (i ~/ _columns) * _tile.height,
      _tile.width,
      _tile.height,
    ).deflate(_tile.width * .05);
    final face = look.dark ? const Color(0xFF3A3F4E) : const Color(0xFF353A47);
    final ink = shade(look.color(2), .55);
    final top = Rect.fromLTRB(box.left, box.top, box.right, box.center.dy - 1);
    final bottom = Rect.fromLTRB(
      box.left,
      box.center.dy + 1,
      box.right,
      box.bottom,
    );
    final letter = _letters[_now[i]];
    final before = _letters[(_now[i] - 1 + _letters.length) % _letters.length];
    void half(Rect clip, String text, Color color) {
      canvas.save();
      canvas.clipRect(clip);
      canvas.drawRRect(
        RRect.fromRectAndRadius(box, Radius.circular(_tile.width * .1)),
        Paint()..color = color,
      );
      look.label(canvas, text, box.center, _tile.height * .62, color: ink);
      canvas.restore();
    }

    final turn = _turn[i];
    // The new letter shows on top at once, and on the bottom once the flap
    // has fallen.
    half(top, letter, face);
    half(bottom, turn > .5 ? before : letter, shade(face, -.06));
    if (turn > 0) {
      final fold = (turn > .5 ? turn - .5 : .5 - turn) * 2;
      final flap = turn > .5
          ? Rect.fromLTRB(
              box.left,
              box.center.dy - (box.height / 2) * fold,
              box.right,
              box.center.dy,
            )
          : Rect.fromLTRB(
              box.left,
              box.center.dy,
              box.right,
              box.center.dy + (box.height / 2) * (1 - fold),
            );
      canvas.drawRect(
        flap,
        Paint()..color = shade(face, turn > .5 ? .06 : -.12),
      );
    }
    canvas.drawLine(
      Offset(box.left, box.center.dy),
      Offset(box.right, box.center.dy),
      stroke(2, const Color(0xFF181B22)),
    );
  }
}
