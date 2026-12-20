import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import 'toy_state.dart';

class SnapBand extends StatefulWidget {
  const SnapBand({super.key});

  @override
  State<SnapBand> createState() => _SnapBandState();
}

/// A snap bracelet: pull it straight, then slap it and it curls up.
class _SnapBandState extends ToyState<SnapBand> {
  static const _pieces = 60;

  /// 0 is straight and 1 is fully curled.
  double _curl = 1;
  bool _straight = false;
  bool _snapping = false;

  /// Where along the band the slap landed, from 0 to 1.
  double _slap = .5;
  int? _pointer;
  double _pulled = 0;
  int _notch = 0;
  double _shiver = 0;
  double _time = 0;
  double _length = 500;
  double _wide = 44;

  @override
  String get semanticLabel => 'Pull it until it is straight, then slap it.';

  @override
  void layout() {
    _length = min(size.longestSide * .8, size.shortestSide * 1.7);
    _wide = (_length * .085).clamp(22.0, 58.0);
  }

  @override
  void down(int pointer, Offset at) {
    if (_snapping || _pointer != null) return;
    if (_straight) {
      final along = size.height >= size.width
          ? (at.dy - size.height / 2) / _length
          : (at.dx - size.width / 2) / _length;
      _slap = (along + .5).clamp(0.0, 1.0);
      _snapping = true;
      _straight = false;
      feel.play(Sfx.clack, buzz: Buzz.heavy, pitch: 1.2);
      feel.play(Sfx.click, buzz: Buzz.none, pitch: .7);
    } else {
      _pointer = pointer;
      _pulled = 0;
      feel.play(Sfx.tick, buzz: Buzz.light);
    }
    wake();
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    if (pointer != _pointer) return;
    _pulled += delta.distance;
    _curl = (1 - _pulled / (_length * .42)).clamp(0.0, 1.0);
    final notch = (_curl * 14).floor();
    if (notch != _notch) {
      _notch = notch;
      feel.play(
        Sfx.tick,
        buzz: Buzz.light,
        pitch: 1.5 - _curl * .7,
        volume: .7,
      );
    }
    if (_curl == 0) {
      _pointer = null;
      _straight = true;
      _shiver = 1;
      feel.play(Sfx.click, buzz: Buzz.heavy, pitch: 1.2);
    }
    wake();
  }

  @override
  void up(int pointer) {
    if (pointer != _pointer) return;
    _pointer = null;
    // Let go too early and it springs shut.
    if (_curl < 1) {
      _snapping = true;
      _slap = .5;
    }
    wake();
  }

  @override
  bool step(double dt) {
    _time += dt;
    if (_snapping) {
      final before = _curl;
      _curl = min(1, _curl + dt * (calm ? 3 : 6.5));
      if ((before * 5).floor() != (_curl * 5).floor()) {
        feel.play(Sfx.zip, buzz: Buzz.medium, pitch: .8 + _curl * .7);
      }
      if (_curl == 1) {
        _snapping = false;
        _shiver = 1;
        _notch = 14;
        feel.play(Sfx.clack, buzz: Buzz.heavy, pitch: .85);
        feel.play(Sfx.boing, buzz: Buzz.none, pitch: 1.7, volume: .35);
      }
    }
    _shiver *= exp(-settle(7) * dt);
    if (_shiver < .02) _shiver = 0;
    return _snapping || _shiver > 0;
  }

  /// The band's middle line. Pulling opens it evenly, while a slap spreads out
  /// from where it landed.
  List<Offset> _line() {
    const most = 2 * pi * 1.12;
    const gap = 1 / _pieces;
    var heading = 0.0;
    final headings = <double>[];
    for (var i = 0; i <= _pieces; i++) {
      final along = i * gap;
      var bend = _curl;
      if (_snapping) {
        final reach = _curl * 1.9 - (along - _slap).abs() * 1.2;
        bend = reach.clamp(0.0, 1.0);
      }
      headings.add(heading);
      // Tightening toward one end keeps the overlap visible.
      heading += most * gap * bend * (.86 + .28 * along);
    }
    final wobble = sin(_time * 55) * _shiver * .05;
    final first = size.height >= size.width ? pi / 2 : 0.0;
    final turn = first - heading / 2 + wobble;
    var at = Offset.zero;
    final points = [at];
    for (final way in headings.skip(1)) {
      at += Offset.fromDirection(way + turn, _length * gap);
      points.add(at);
    }
    final middle = Path()..addPolygon(points, false);
    final shift = size.center(Offset.zero) - middle.getBounds().center;
    return [for (final point in points) point + shift];
  }

  @override
  void draw(Canvas canvas) {
    final line = _line();
    // Curled up it is seen edge on, so it looks thinner.
    final half = _wide * (.5 - .2 * _curl);
    Offset across(int i) {
      final way = line[min(i + 1, _pieces)] - line[max(i - 1, 0)];
      return Offset(-way.dy, way.dx) / max(way.distance, .001) * half;
    }

    final shadow = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = half * 2
      ..strokeCap = StrokeCap.round
      ..color = look.well;
    canvas.drawPath(
      (Path()..addPolygon(line, false)).shift(const Offset(0, 9)),
      shadow,
    );
    // Drawn in blocks of color from the inside out.
    const block = 10;
    for (var start = 0; start < _pieces; start += block) {
      final end = min(start + block, _pieces);
      look.solid(
        canvas,
        Path()..addPolygon([
          for (var i = start; i <= end; i++) line[i] + across(i),
          for (var i = end; i >= start; i--) line[i] - across(i),
        ], true),
        look.color(start ~/ block),
        lift: 0,
      );
    }
    for (final end in [0, _pieces]) {
      look.circle(
        canvas,
        line[end],
        half * 1.05,
        look.color(end == 0 ? 0 : 5),
        lift: 0,
      );
    }
  }
}
