import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import 'toy_state.dart';

class Keys extends StatefulWidget {
  const Keys({super.key});

  @override
  State<Keys> createState() => _KeysState();
}

class _KeysState extends ToyState<Keys> {
  static const _letters = 'ZIPPLEPOP';

  var _keys = <Rect>[];
  var _press = <double>[];
  int _columns = 4;
  final _held = <int, int>{};

  @override
  String get semanticLabel =>
      'A chunky keyboard. Each row has a different kind of switch.';

  @override
  void layout() {
    final cell = (size.shortestSide / 4.3).clamp(64.0, 130.0);
    _columns = max(3, (size.width - 16) ~/ cell);
    final rows = max(2, (size.height - 16) ~/ cell);
    final left = (size.width - _columns * cell) / 2;
    final top = (size.height - rows * cell) / 2;
    _keys = [
      for (var i = 0; i < _columns * rows; i++)
        Rect.fromLTWH(
          left + (i % _columns) * cell,
          top + (i ~/ _columns) * cell,
          cell,
          cell,
        ).deflate(cell * .06),
    ];
    _press = List.filled(_keys.length, 0);
    _held.clear();
  }

  /// Rows alternate between clicky, tactile and deep "thocky" switches.
  void _sound(int key, {required bool pressed}) {
    final wobble = (key * 7 % 5) * .03;
    final (sound, pitch, buzz) = switch (key ~/ _columns % 3) {
      0 => (Sfx.click, 1.15, Buzz.medium),
      1 => (Sfx.clack, 1.0, Buzz.heavy),
      _ => (Sfx.thud, 1.5, Buzz.heavy),
    };
    feel.play(
      sound,
      buzz: pressed ? buzz : Buzz.light,
      pitch: (pitch + wobble) * (pressed ? 1 : 1.3),
      volume: pressed ? .9 : .4,
    );
  }

  void _touch(int pointer, Offset at) {
    final key = _keys.indexWhere((rect) => rect.contains(at));
    if (key < 0 || _held[pointer] == key) return;
    _release(pointer);
    _held[pointer] = key;
    _sound(key, pressed: true);
    wake();
  }

  void _release(int pointer) {
    final key = _held.remove(pointer);
    if (key == null) return;
    _sound(key, pressed: false);
    wake();
  }

  @override
  void down(int pointer, Offset at) => _touch(pointer, at);

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) =>
      _touch(pointer, at);

  @override
  void up(int pointer) => _release(pointer);

  @override
  bool step(double dt) {
    var busy = false;
    for (var i = 0; i < _press.length; i++) {
      final target = _held.containsValue(i) ? 1.0 : 0.0;
      if ((_press[i] - target).abs() < .01) {
        _press[i] = target;
      } else {
        busy = true;
        _press[i] += (target - _press[i]) * (1 - exp(-40 * dt));
      }
    }
    return busy;
  }

  @override
  void draw(Canvas canvas) {
    for (final (i, key) in _keys.indexed) {
      final depth = key.height * .1;
      look.recess(canvas, pill(key, key.width * .2));
      final cap = key
          .deflate(key.width * .05)
          .translate(0, depth * (_press[i] - .8));
      look.solid(
        canvas,
        pill(cap, key.width * .18),
        look.color(i ~/ _columns),
        lift: depth * (1.1 - _press[i]),
        light: true,
      );
      final dish = pill(cap.deflate(key.width * .13), key.width * .12);
      canvas.drawPath(
        dish,
        Paint()..color = Colors.white.withValues(alpha: .18),
      );
      look.label(
        canvas,
        _letters[i % _letters.length],
        cap.center,
        key.width * .34,
        color: look.finish == Finish.glow ? look.ink : const Color(0xFF2A2440),
      );
    }
  }
}
