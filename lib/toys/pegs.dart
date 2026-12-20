import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import 'toy_state.dart';

class Pegs extends StatefulWidget {
  const Pegs({super.key});

  @override
  State<Pegs> createState() => _PegsState();
}

class _Peg {
  _Peg(this.at, this.row);

  final Offset at;
  final int row;
  double shine = 0;
}

class _Ball {
  _Ball(this.at, this.color);

  Offset at;
  Offset velocity = Offset.zero;
  final int color;
  double age = 0;
}

class _PegsState extends ToyState<Pegs> {
  static const _maxBalls = 16;

  var _pegs = <_Peg>[];
  final _balls = <_Ball>[];
  int _rows = 1;
  double _cell = 60;
  int _next = 0;
  double _travel = 0;

  double get _pegRadius => _cell * .13;
  double get _ballRadius => _cell * .23;

  @override
  String get semanticLabel => 'Tap anywhere to drop a ball. Drag for lots.';

  @override
  void layout() {
    _cell = (size.shortestSide / 6.5).clamp(48.0, 100.0);
    final columns = max(2, (size.width / _cell).floor());
    _rows = max(2, ((size.height * .8) / (_cell * .86)).floor());
    final left = (size.width - (columns - 1) * _cell) / 2;
    _balls.clear();
    _pegs = [
      for (var row = 0; row < _rows; row++)
        for (var i = 0; i < columns - (row.isOdd ? 1 : 0); i++)
          _Peg(
            Offset(
              left + (i + (row.isOdd ? .5 : 0)) * _cell,
              size.height * .14 + row * _cell * .86,
            ),
            row,
          ),
    ];
  }

  void _drop(double x) {
    if (_balls.length >= _maxBalls) _balls.removeAt(0);
    final r = _ballRadius;
    _balls.add(
      _Ball(
        Offset(
          (x + random.nextDouble() * 4 - 2).clamp(r, size.width - r),
          r + 2,
        ),
        _next++,
      ),
    );
    feel.play(Sfx.pop, buzz: Buzz.medium, pitch: 1.1, volume: .6);
    wake();
  }

  @override
  void down(int pointer, Offset at) {
    _travel = 0;
    _drop(at.dx);
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    _travel += delta.distance;
    if (_travel < 55) return;
    _travel = 0;
    _drop(at.dx);
  }

  @override
  bool step(double dt) {
    const passes = 3;
    final h = dt / passes;
    for (final ball in _balls) {
      ball.age += dt;
      for (var pass = 0; pass < passes; pass++) {
        ball.velocity += Offset(0, 1250 * h);
        ball.at += ball.velocity * h;
        for (final peg in _pegs) {
          _collide(ball, peg);
        }
        final x = ball.at.dx.clamp(_ballRadius, size.width - _ballRadius);
        if (x != ball.at.dx) {
          ball
            ..at = Offset(x, ball.at.dy)
            ..velocity = Offset(-ball.velocity.dx * .6, ball.velocity.dy);
        }
      }
    }
    _balls.removeWhere((ball) {
      final gone = ball.at.dy > size.height + _ballRadius || ball.age > 15;
      if (gone) {
        feel.play(Sfx.thud, buzz: Buzz.medium, pitch: 1.1, volume: .4);
      }
      return gone;
    });
    var shining = false;
    for (final peg in _pegs) {
      if (peg.shine == 0) continue;
      peg.shine = max(0, peg.shine - dt * 3);
      shining = true;
    }
    return _balls.isNotEmpty || shining;
  }

  void _collide(_Ball ball, _Peg peg) {
    final gap = ball.at - peg.at;
    final reach = _ballRadius + _pegRadius;
    if (gap.distance >= reach || gap.distance == 0) return;
    final way = gap / gap.distance;
    ball.at = peg.at + way * reach;
    final into = ball.velocity.dx * way.dx + ball.velocity.dy * way.dy;
    if (into >= 0) return;
    ball.velocity -= way * into * 1.5;
    // A little luck, so no two balls take the same path or balance on a peg.
    ball.velocity += Offset((random.nextDouble() - .5) * 90, 0);
    if (into > -60) return;
    peg.shine = 1;
    feel.play(
      Sfx.clink,
      buzz: into < -350 ? Buzz.medium : Buzz.light,
      pitch: 1.1 - peg.row / _rows * .65,
      volume: (-into / 700).clamp(.15, .7),
    );
  }

  @override
  void draw(Canvas canvas) {
    for (final peg in _pegs) {
      if (peg.shine > 0) {
        canvas.drawCircle(
          peg.at,
          _pegRadius * (1.4 + peg.shine * 1.6),
          Paint()
            ..color = look.color(peg.row).withValues(alpha: .4 * peg.shine),
        );
      }
      look.circle(
        canvas,
        peg.at,
        _pegRadius,
        look.color(peg.row),
        lift: 2,
        light: true,
      );
    }
    for (final ball in _balls) {
      look.circle(
        canvas,
        ball.at,
        _ballRadius,
        look.color(ball.color),
        lift: 4,
        light: true,
      );
    }
  }
}
