import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import 'toy_state.dart';

class Switchboard extends StatefulWidget {
  const Switchboard({super.key});

  @override
  State<Switchboard> createState() => _SwitchboardState();
}

class _SwitchboardState extends ToyState<Switchboard> {
  static const _switches = 4;
  static const _detents = 24;

  final _on = List.filled(_switches, false);
  final _thumb = List.filled(_switches, 0.0);
  final _held = <int, int>{};
  final _press = List.filled(_switches, 0.0);
  var _toggleRects = <Rect>[];
  var _buttons = <Offset>[];
  double _buttonRadius = 30;

  Offset _knob = Offset.zero;
  double _knobRadius = 80;
  int? _knobPointer;

  /// Where the finger has turned the knob to, in detents.
  double _turn = 4;

  /// The notch the knob has clicked into, and where it is drawn.
  int _notch = 4;
  double _shown = 4;

  @override
  String get semanticLabel =>
      'A switchboard with toggles, push buttons and a clicky dial.';

  @override
  void layout() {
    final wide = size.width > size.height;
    final area = (Offset.zero & size).deflate(20);
    final controls = wide
        ? Rect.fromLTWH(area.left, area.top, area.width * .52, area.height)
        : Rect.fromLTWH(area.left, area.top, area.width, area.height * .5);
    final dial = wide
        ? Rect.fromLTRB(controls.right, area.top, area.right, area.bottom)
        : Rect.fromLTRB(area.left, controls.bottom, area.right, area.bottom);

    final cell = min(controls.width / _switches, 130.0);
    final left = controls.center.dx - cell * _switches / 2;
    final width = min(cell * .62, 70.0);
    final height = min(width * 1.75, controls.height * .4);
    final toggleY = controls.top + controls.height * .3;
    final buttonY = controls.top + controls.height * .75;
    _buttonRadius = min(cell * .38, controls.height * .17);
    _toggleRects = [
      for (var i = 0; i < _switches; i++)
        Rect.fromCenter(
          center: Offset(left + cell * (i + .5), toggleY),
          width: min(width, height * .7),
          height: height,
        ),
    ];
    _buttons = [
      for (var i = 0; i < _switches; i++)
        Offset(left + cell * (i + .5), buttonY),
    ];
    _knob = dial.center;
    _knobRadius = min(dial.shortestSide * .34, 170);
  }

  @override
  void down(int pointer, Offset at) {
    for (var i = 0; i < _switches; i++) {
      if (_toggleRects[i].inflate(10).contains(at)) {
        _on[i] = !_on[i];
        feel.play(
          Sfx.clack,
          buzz: Buzz.heavy,
          pitch: (_on[i] ? 1.15 : .9) + i * .05,
        );
        return wake();
      }
      if ((_buttons[i] - at).distance < _buttonRadius * 1.2) {
        _held[pointer] = i;
        feel.play(Sfx.click, buzz: Buzz.medium, pitch: .85 + i * .12);
        return wake();
      }
    }
    if (_knobPointer == null && (_knob - at).distance < _knobRadius * 1.4) {
      _knobPointer = pointer;
    }
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    if (pointer != _knobPointer) return;
    final from = at - delta - _knob;
    final to = at - _knob;
    // Near the center a tiny movement would be a huge turn, so ignore it.
    if (min(from.distance, to.distance) < _knobRadius * .15) return;
    _turn += wrapAngle(to.direction - from.direction) / (2 * pi) * _detents;
    final notch = _turn.round();
    if (notch != _notch) {
      _notch = notch;
      final lit = notch % _detents;
      feel.play(
        lit == 0 ? Sfx.clack : Sfx.click,
        buzz: lit == 0 ? Buzz.heavy : Buzz.light,
        pitch: .9 + lit / _detents * .7,
        volume: .8,
      );
    }
    wake();
  }

  @override
  void up(int pointer) {
    if (pointer == _knobPointer) {
      _knobPointer = null;
      _turn = _notch.toDouble();
    }
    if (_held.remove(pointer) case final button?) {
      feel.play(
        Sfx.click,
        buzz: Buzz.light,
        pitch: 1.2 + button * .12,
        volume: .6,
      );
      wake();
    }
  }

  @override
  bool step(double dt) {
    var busy = false;
    double ease(double from, double to, double speed) {
      if ((from - to).abs() < .003) return to;
      busy = true;
      return from + (to - from) * (1 - exp(-speed * dt));
    }

    for (var i = 0; i < _switches; i++) {
      _thumb[i] = ease(_thumb[i], _on[i] ? 1 : 0, 26);
      _press[i] = ease(_press[i], _held.containsValue(i) ? 1 : 0, 38);
    }
    _shown = ease(_shown, _notch.toDouble(), 34);
    return busy;
  }

  @override
  void draw(Canvas canvas) {
    for (var i = 0; i < _switches; i++) {
      final rect = _toggleRects[i];
      final radius = rect.width / 2;
      look.recess(canvas, pill(rect));
      if (_thumb[i] > 0) {
        canvas.drawPath(
          pill(rect.deflate(2)),
          Paint()..color = look.color(i).withValues(alpha: .45 * _thumb[i]),
        );
      }
      look.circle(
        canvas,
        Offset(
          rect.center.dx,
          rect.bottom - radius - (rect.height - radius * 2) * _thumb[i],
        ),
        radius * .84,
        Color.lerp(
          Color.lerp(look.color(i), look.background.first, .6),
          look.color(i),
          _thumb[i],
        )!,
        lift: 4,
      );

      final sink = _press[i];
      look.recess(canvas, disc(_buttons[i], _buttonRadius * 1.14));
      look.circle(
        canvas,
        _buttons[i] + Offset(0, (sink - 1) * 5),
        _buttonRadius * (1 - sink * .05),
        look.color(i + 2),
        lift: 9 * (1 - sink),
      );
    }

    final lit = _notch % _detents;
    for (var i = 0; i < _detents; i++) {
      final direction = Offset.fromDirection(i / _detents * 2 * pi - pi / 2);
      final on = i <= lit;
      canvas.drawCircle(
        _knob + direction * _knobRadius * 1.25,
        _knobRadius * (i == lit ? .07 : .045),
        Paint()..color = on ? look.color(i * 6 ~/ _detents) : look.well,
      );
    }
    look.circle(canvas, _knob, _knobRadius, look.color(5), lift: 10);
    canvas.save();
    canvas.translate(_knob.dx, _knob.dy);
    canvas.rotate(_shown / _detents * 2 * pi);
    for (var i = 0; i < _detents; i++) {
      canvas.drawLine(
        Offset(0, -_knobRadius * .97),
        Offset(0, -_knobRadius * .88),
        Paint()
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round
          ..color = shade(look.color(5), -.3),
      );
      canvas.rotate(2 * pi / _detents);
    }
    look.solid(
      canvas,
      pill(
        Rect.fromCenter(
          center: Offset(0, -_knobRadius * .55),
          width: _knobRadius * .16,
          height: _knobRadius * .46,
        ),
      ),
      look.color(2),
      lift: 0,
    );
    canvas.restore();
  }
}
