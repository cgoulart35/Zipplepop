import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import 'toy_state.dart';

class Velcro extends StatefulWidget {
  const Velcro({super.key});

  @override
  State<Velcro> createState() => _VelcroState();
}

/// Strips that peel from the top. The loose end folds over, so the fold moves
/// half as far as the finger.
class _VelcroState extends ToyState<Velcro> {
  static const _tab = 46.0;

  var _strips = <Rect>[];
  final _fold = <double>[];
  final _held = <int, int>{};
  double _travel = 0;

  @override
  String get semanticLabel => 'Pull a strip down to rip it. Push up to stick.';

  @override
  void layout() {
    final count = size.width > size.height ? 5 : 3;
    final gap = size.width * .045;
    final width = min((size.width - gap * (count + 1)) / count, 170.0);
    final left = (size.width - width * count - gap * (count - 1)) / 2;
    _strips = [
      for (var i = 0; i < count; i++)
        Rect.fromLTWH(
          left + i * (width + gap),
          size.height * .05,
          width,
          size.height * .88,
        ),
    ];
    _held.clear();
    _fold
      ..clear()
      ..addAll(List.filled(count, 0));
  }

  @override
  void down(int pointer, Offset at) {
    var i = 0;
    for (var j = 1; j < _strips.length; j++) {
      if ((_strips[j].center.dx - at.dx).abs() <
          (_strips[i].center.dx - at.dx).abs()) {
        i = j;
      }
    }
    _held[pointer] = i;
    feel.play(Sfx.tick, buzz: Buzz.light);
    wake();
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    final i = _held[pointer];
    if (i == null) return;
    final limit = _strips[i].height - _tab;
    final before = _fold[i];
    final after = (before + delta.dy * .62).clamp(0.0, limit);
    _fold[i] = after;
    _travel += (after - before).abs();
    final ripping = after > before;
    if (_travel > (ripping ? 4 : 11)) {
      _travel = 0;
      feel.play(
        Sfx.rip,
        buzz: ripping ? Buzz.heavy : Buzz.tick,
        pitch: ripping ? .6 + random.nextDouble() * .4 : .4,
        volume: ripping ? 1 : .3,
      );
    }
    if (after != before && (after == limit || after == 0)) {
      feel.play(Sfx.clack, buzz: Buzz.heavy, pitch: after == 0 ? .7 : 1);
    }
    wake();
  }

  @override
  void up(int pointer) => _held.remove(pointer);

  @override
  void draw(Canvas canvas) {
    for (final (i, strip) in _strips.indexed) {
      final color = look.color(i * 2);
      final lining = look.color(i * 2 + 1);
      final fold = strip.top + _fold[i];
      look.recess(canvas, pill(strip, 14));
      // Little hooks left behind where the strip has been peeled.
      final hook = Paint()
        ..color = look.ink.withValues(alpha: .4)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2;
      for (var y = strip.top + 12; y < fold - 4; y += 15) {
        for (var x = strip.left + 12; x < strip.right - 6; x += 15) {
          canvas.drawArc(
            Rect.fromLTWH(x - 4, y - 4, 8, 8),
            pi,
            pi * 1.3,
            false,
            hook,
          );
        }
      }
      final stuck = Rect.fromLTRB(strip.left, fold, strip.right, strip.bottom);
      look.solid(canvas, pill(stuck, 14), color, lift: 4);
      final flap = Rect.fromLTRB(
        strip.left - 3,
        fold - 5,
        strip.right + 3,
        fold + max(_tab, _fold[i] * .62),
      );
      look.solid(canvas, pill(flap, 14), lining, lift: 7);
      final fuzz = Paint()
        ..color = Colors.white.withValues(alpha: .35)
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round;
      for (var y = flap.top + 14; y < flap.bottom - 8; y += 12) {
        for (var x = flap.left + 14; x < flap.right - 10; x += 14) {
          canvas.drawLine(Offset(x, y), Offset(x + 5, y + 3), fuzz);
        }
      }
    }
  }
}
