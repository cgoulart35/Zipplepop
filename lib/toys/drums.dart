import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import 'toy_state.dart';

class Drums extends StatefulWidget {
  const Drums({super.key});

  @override
  State<Drums> createState() => _DrumsState();
}

class _DrumsState extends ToyState<Drums> {
  static const _voices = [
    (Sfx.thud, .7, Buzz.heavy),
    (Sfx.thud, 1.15, Buzz.heavy),
    (Sfx.clack, .8, Buzz.heavy),
    (Sfx.click, 1.3, Buzz.medium),
    (Sfx.clink, .8, Buzz.medium),
    (Sfx.boing, 1.1, Buzz.heavy),
  ];

  var _pads = <Offset>[];
  double _radius = 70;
  final _hit = List.filled(6, 0.0);
  final _rings = <(int, double)>[];
  final _last = <int, int>{};

  @override
  String get semanticLabel => 'Drum with as many fingers as you like.';

  @override
  void layout() {
    final columns = size.width > size.height ? 3 : 2;
    final rows = 6 ~/ columns;
    final cell = Size(size.width / columns, size.height / rows);
    _radius = min(cell.shortestSide * .42, 150);
    _pads = [
      for (var i = 0; i < 6; i++)
        Offset(
          (i % columns + .5) * cell.width,
          (i ~/ columns + .5) * cell.height,
        ),
    ];
  }

  void _strike(int pointer, Offset at) {
    final pad = _pads.indexWhere((p) => (p - at).distance < _radius * 1.1);
    if (pad == (_last[pointer] ?? -1)) return;
    _last[pointer] = pad;
    if (pad < 0) return;
    final (sound, pitch, buzz) = _voices[pad];
    // Drums sound brighter towards the rim.
    final rim = ((_pads[pad] - at).distance / _radius).clamp(0.0, 1.0);
    feel.play(sound, buzz: buzz, pitch: pitch * (1 + rim * .18));
    _hit[pad] = 1;
    _rings.add((pad, 0));
    wake();
  }

  @override
  void down(int pointer, Offset at) => _strike(pointer, at);

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) =>
      _strike(pointer, at);

  @override
  void up(int pointer) => _last.remove(pointer);

  @override
  bool step(double dt) {
    for (var i = 0; i < _hit.length; i++) {
      _hit[i] = max(0, _hit[i] - dt * 6);
    }
    for (var i = _rings.length - 1; i >= 0; i--) {
      final (pad, age) = _rings[i];
      age > 1 ? _rings.removeAt(i) : _rings[i] = (pad, age + dt * 2);
    }
    return _rings.isNotEmpty || _hit.any((hit) => hit > 0);
  }

  @override
  void draw(Canvas canvas) {
    for (final (pad, age) in _rings) {
      canvas.drawCircle(
        _pads[pad],
        _radius * (1 + age * .7),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 12 * max(0, 1 - age)
          ..color = look
              .color(pad)
              .withValues(alpha: (.7 * (1 - age)).clamp(0, 1)),
      );
    }
    for (var i = 0; i < 6; i++) {
      final sink = _hit[i];
      look.circle(
        canvas,
        _pads[i] + Offset(0, sink * 7),
        _radius,
        look.color(i),
        lift: 12 * (1 - sink) + 1,
      );
      look.circle(
        canvas,
        _pads[i] + Offset(0, sink * 7),
        _radius * (.74 - sink * .05),
        Color.lerp(look.color(i), Colors.white, .35 + sink * .4)!,
        lift: 0,
      );
    }
  }
}
