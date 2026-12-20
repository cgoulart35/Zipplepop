import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import 'toy_state.dart';

class Dominoes extends StatefulWidget {
  const Dominoes({super.key});

  @override
  State<Dominoes> createState() => _DominoesState();
}

class _Domino {
  _Domino(this.at, this.angle);

  final Offset at;

  /// The direction it falls in.
  final double angle;

  /// 0 standing, 1 flat.
  double fall = 0;
  double speed = 0;
}

/// A winding line of dominoes seen from above.
class _DominoesState extends ToyState<Dominoes> {
  var _dominoes = <_Domino>[];
  double _unit = 26;

  /// While standing back up, how far along the line that has got.
  double? _rising;

  @override
  String get semanticLabel => 'Knock one over. Tap again to stand them up.';

  @override
  void layout() {
    _rising = null;
    _unit = (size.shortestSide / 15).clamp(22.0, 40.0);
    final gap = _unit * 3.6;
    final margin = gap * .72;
    final rows = max(2, ((size.height - margin * 2) / gap).floor() + 1);
    final top = (size.height - (rows - 1) * gap) / 2;
    final left = margin + gap / 2;
    final right = size.width - left;
    final path = Path()..moveTo(left, top);
    for (var row = 0; row < rows; row++) {
      final rightward = row.isEven;
      final y = top + row * gap;
      path.lineTo(rightward ? right : left, y);
      if (row == rows - 1) break;
      path.arcToPoint(
        Offset(rightward ? right : left, y + gap),
        radius: Radius.circular(gap / 2),
        clockwise: rightward,
      );
    }
    final line = path.computeMetrics().first;
    _dominoes = [
      for (var along = 0.0; along < line.length; along += _unit)
        if (line.getTangentForOffset(along) case final tangent?)
          _Domino(tangent.position, tangent.vector.direction),
    ];
  }

  bool get _moving => _dominoes.any((d) => d.speed > 0);

  void _knock(int i) {
    final domino = _dominoes[i];
    if (domino.fall > 0 || domino.speed > 0) return;
    domino.speed = 1.5;
    wake();
  }

  int _nearest(Offset at) {
    var best = 0;
    for (var i = 1; i < _dominoes.length; i++) {
      if ((_dominoes[i].at - at).distance <
          (_dominoes[best].at - at).distance) {
        best = i;
      }
    }
    return best;
  }

  @override
  void down(int pointer, Offset at) {
    if (_rising != null) return;
    final nearest = _nearest(at);
    if (_dominoes[nearest].fall > 0 && !_moving) {
      _rising = _dominoes.length.toDouble();
      feel.play(Sfx.thud, buzz: Buzz.medium, volume: .5);
      return wake();
    }
    feel.play(Sfx.tick, buzz: Buzz.medium);
    _knock(nearest);
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    if (_rising != null) return;
    final nearest = _nearest(at);
    if ((_dominoes[nearest].at - at).distance < _unit) _knock(nearest);
  }

  @override
  bool step(double dt) {
    if (_rising case final rising?) {
      final next = rising - max(60, _dominoes.length * .9) * dt;
      for (var i = max(0, next.ceil()); i < _dominoes.length; i++) {
        if (i < rising && _dominoes[i].fall > 0) {
          feel.play(
            Sfx.tick,
            buzz: Buzz.tick,
            pitch: .7 + i / _dominoes.length,
            volume: .5,
          );
        }
        _dominoes[i].fall = max(0, _dominoes[i].fall - dt * 7);
      }
      _rising = next;
      if (next > 0 || _dominoes.any((d) => d.fall > 0)) return true;
      _rising = null;
      feel.play(Sfx.clack, buzz: Buzz.heavy);
      return false;
    }
    for (final (i, domino) in _dominoes.indexed) {
      if (domino.speed == 0) continue;
      final before = domino.fall;
      domino.speed += 55 * dt;
      domino.fall += domino.speed * dt;
      if (before < .3 && domino.fall >= .3) {
        feel.play(
          i == _dominoes.length - 1 ? Sfx.clack : Sfx.click,
          buzz: i == _dominoes.length - 1 ? Buzz.heavy : Buzz.light,
          pitch: .8 + i / _dominoes.length * .9,
          volume: .7,
        );
        if (i + 1 < _dominoes.length) _knock(i + 1);
      }
      // Each one comes to rest leaning on the next.
      if (domino.fall >= 1) {
        domino
          ..fall = 1
          ..speed = 0;
      }
    }
    return _moving;
  }

  @override
  void draw(Canvas canvas) {
    for (var i = _dominoes.length - 1; i >= 0; i--) {
      final domino = _dominoes[i];
      final thick = _unit * .38;
      final height = _unit * 1.7;
      // Seen from above, a falling domino stretches out ahead of itself.
      final reach = thick + (height - thick) * sin(domino.fall * pi / 2);
      final turn = Matrix4.translationValues(domino.at.dx, domino.at.dy, 0)
        ..rotateZ(domino.angle);
      look.solid(
        canvas,
        pill(
          Rect.fromLTRB(-thick / 2, -_unit * .85, reach, _unit * .85),
          4,
        ).transform(turn.storage),
        look.color(i ~/ 5),
        lift: 5 * (1 - domino.fall) + 1,
        light: true,
      );
    }
  }
}
