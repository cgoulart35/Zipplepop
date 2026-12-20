import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import 'toy_state.dart';

class PlugBoard extends StatefulWidget {
  const PlugBoard({super.key});

  @override
  State<PlugBoard> createState() => _PlugBoardState();
}

class _Cable {
  _Cable(this.home, this.color);

  /// Where it hangs from, and where the plug is now.
  final int home;
  final Color color;
  Offset plug = Offset.zero;
  int? socket;
  int? finger;

  /// The sag in the middle swings a little after a move.
  double sway = 0;
  double swaySpeed = 0;
}

/// Plug the cables into the sockets, and each one lights up its lamp.
class _PlugBoardState extends ToyState<PlugBoard> {
  int _columns = 4, _rows = 3;
  final _cables = <_Cable>[];
  final _glow = <double>[];
  Rect _panel = Rect.zero;
  double _hole = 18;

  @override
  String get semanticLabel => 'Drag a plug into a socket. Pull it out again.';

  @override
  void layout() {
    final tall = size.height >= size.width;
    _columns = tall ? 4 : 6;
    _rows = tall ? 4 : 3;
    _panel = Rect.fromLTRB(
      18,
      14,
      size.width - 18,
      size.height * (tall ? .64 : .66),
    );
    _hole = min(_panel.width / _columns, _panel.height / _rows) * .17;
    final count = _columns * _rows;
    _glow
      ..clear()
      ..addAll(List.filled(count, 0));
    if (_cables.isEmpty) {
      for (var i = 0; i < 6; i++) {
        _cables.add(_Cable(i, look.color(i)));
      }
    }
    for (final cable in _cables) {
      cable
        ..socket = null
        ..finger = null
        ..plug = _rest(cable.home);
    }
  }

  Offset _anchor(int home) =>
      Offset(size.width * (home + .5) / 6, size.height - 6);

  Offset _rest(int home) => Offset(
    size.width * (home + .5) / 6,
    size.height - (size.height - _panel.bottom) * .55,
  );

  Offset _socket(int i) => Offset(
    _panel.left + _panel.width * (i % _columns + .5) / _columns,
    _panel.top + _panel.height * (i ~/ _columns + .62) / _rows,
  );

  Offset _lamp(int i) => _socket(i).translate(0, -_panel.height / _rows * .3);

  @override
  void down(int pointer, Offset at) {
    _Cable? near;
    for (final cable in _cables) {
      if (cable.finger != null) continue;
      if ((cable.plug - at).distance > _hole * 3.2) continue;
      if (near == null ||
          (cable.plug - at).distance < (near.plug - at).distance) {
        near = cable;
      }
    }
    if (near == null) {
      feel.play(Sfx.tick, buzz: Buzz.light, pitch: .8);
      return wake();
    }
    near.finger = pointer;
    if (near.socket != null) {
      near.socket = null;
      feel.play(Sfx.pop, buzz: Buzz.medium, pitch: .8);
    } else {
      feel.play(Sfx.tick, buzz: Buzz.light);
    }
    wake();
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    for (final cable in _cables) {
      if (cable.finger != pointer) continue;
      cable.plug = at.translate(0, -_hole * 1.6);
      cable.swaySpeed += delta.dx * .02;
    }
    wake();
  }

  @override
  void up(int pointer) {
    for (final cable in _cables) {
      if (cable.finger != pointer) continue;
      cable.finger = null;
      int? best;
      for (var i = 0; i < _columns * _rows; i++) {
        final taken = _cables.any((other) => other.socket == i);
        if (taken || (_socket(i) - cable.plug).distance > _hole * 3) continue;
        if (best == null ||
            (_socket(i) - cable.plug).distance <
                (_socket(best) - cable.plug).distance) {
          best = i;
        }
      }
      if (best != null) {
        cable
          ..socket = best
          ..plug = _socket(best);
        feel.play(Sfx.clack, buzz: Buzz.heavy, pitch: .9 + (best % 5) * .05);
        feel.play(
          Sfx.note,
          buzz: Buzz.none,
          volume: .35,
          pitch: const [1, 1.12, 1.26, 1.5, 1.68, 2][best % 6].toDouble(),
        );
      } else {
        // Dropped, it swings back down to hang.
        cable.plug = _rest(cable.home);
        cable.swaySpeed += 3;
        feel.play(Sfx.thud, buzz: Buzz.light, volume: .4, pitch: 1.4);
      }
    }
    wake();
  }

  @override
  bool step(double dt) {
    var moving = false;
    for (var i = 0; i < _glow.length; i++) {
      final on = _cables.any((cable) => cable.socket == i) ? 1.0 : 0.0;
      if ((_glow[i] - on).abs() < .01) {
        _glow[i] = on;
        continue;
      }
      _glow[i] += (on - _glow[i]) * (1 - exp(-(on > 0 ? 9 : 4) * dt));
      moving = true;
    }
    for (final cable in _cables) {
      cable.swaySpeed += (-cable.sway * 60 - cable.swaySpeed * settle(3)) * dt;
      cable.sway += cable.swaySpeed * dt;
      if (cable.sway.abs() < .003 && cable.swaySpeed.abs() < .01) {
        cable
          ..sway = 0
          ..swaySpeed = 0;
      } else {
        moving = true;
      }
    }
    return moving;
  }

  @override
  void draw(Canvas canvas) {
    look.solid(canvas, pill(_panel, 22), look.color(4), lift: 8);
    for (var i = 0; i < _columns * _rows; i++) {
      final lamp = _lamp(i);
      final color = look.color(i);
      final glow = _glow[i];
      if (glow > 0) {
        canvas.drawCircle(
          lamp,
          _hole * 3.2,
          Paint()
            ..shader = RadialGradient(
              colors: [
                color.withValues(alpha: .85 * glow),
                color.withValues(alpha: 0),
              ],
            ).createShader(Rect.fromCircle(center: lamp, radius: _hole * 3.2)),
        );
      }
      look.circle(
        canvas,
        lamp,
        _hole * 1.05,
        Color.lerp(shade(color, -.5), shade(color, .45), glow)!,
        lift: 2,
      );
      look.circle(
        canvas,
        _socket(i),
        _hole * 1.2,
        const Color(0xFFB9C2CF),
        lift: 2,
      );
      canvas.drawCircle(
        _socket(i),
        _hole * .62,
        Paint()..color = const Color(0xFF22262F),
      );
    }
    for (final cable in _cables) {
      _drawCable(canvas, cable);
    }
  }

  void _drawCable(Canvas canvas, _Cable cable) {
    final from = _anchor(cable.home);
    final to = cable.plug;
    final gap = (to - from).distance;
    // Slack cable hangs down between its ends.
    final sag = max(0.0, size.height * .5 - gap * .3);
    final middle =
        Offset.lerp(from, to, .5)! + Offset(cable.sway * 60, sag * .5);
    final path = Path()
      ..moveTo(from.dx, from.dy)
      ..quadraticBezierTo(middle.dx, middle.dy, to.dx, to.dy + _hole * 1.5);
    canvas.drawPath(path, stroke(_hole * .62, shade(cable.color, -.35)));
    canvas.drawPath(path, stroke(_hole * .42, cable.color));
    final body = Rect.fromCenter(
      center: to.translate(0, _hole * 1.05),
      width: _hole * 1.25,
      height: _hole * 1.9,
    );
    look.solid(
      canvas,
      pill(body, _hole * .35),
      cable.color,
      lift: cable.finger != null ? 9 : 3,
    );
    if (cable.socket == null) {
      canvas.drawLine(
        to.translate(0, _hole * .1),
        to.translate(0, -_hole * .55),
        stroke(_hole * .42, const Color(0xFFD9DEE6)),
      );
    }
  }
}
