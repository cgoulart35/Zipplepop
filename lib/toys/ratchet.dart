import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import 'toy_state.dart';

class Ratchet extends StatefulWidget {
  const Ratchet({super.key});

  @override
  State<Ratchet> createState() => _RatchetState();
}

/// Turning clockwise grips the bolt. Turning back only clicks.
class _RatchetState extends ToyState<Ratchet> {
  static const _teeth = 30;

  double _handle = pi / 2;
  double _bolt = 0;
  double _spin = 0;
  int _tooth = 0;
  int? _pointer;
  double _grab = 0;
  double _radius = 80;
  double _arm = 260;

  Offset get _center => size.center(Offset.zero);

  @override
  String get semanticLabel =>
      'Turn the handle around. It grips one way and clicks the other.';

  @override
  void layout() {
    _radius = size.shortestSide * .23;
    _arm = size.shortestSide * .48;
  }

  @override
  void down(int pointer, Offset at) {
    if (_pointer != null) return;
    _pointer = pointer;
    _grab = wrapAngle((at - _center).direction - _handle);
    _spin = 0;
    feel.play(Sfx.clack, buzz: Buzz.medium, pitch: .9);
    wake();
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    final from = at - _center;
    if (pointer != _pointer || from.distance < _radius * .35) return;
    final turn = wrapAngle(from.direction - _grab - _handle);
    _handle += turn;
    if (turn > 0) _bolt += turn;
    final tooth = (_handle / (2 * pi) * _teeth).floor();
    if (tooth != _tooth) {
      _tooth = tooth;
      turn > 0
          ? feel.play(Sfx.thud, buzz: Buzz.heavy, pitch: 1.5, volume: .45)
          : feel.play(
              Sfx.click,
              buzz: Buzz.light,
              pitch: 1.15 + random.nextDouble() * .1,
            );
    }
    _spin = turn > 0 ? 0 : turn;
    wake();
  }

  @override
  void up(int pointer) {
    if (pointer != _pointer) return;
    _pointer = null;
    feel.play(Sfx.tick, buzz: Buzz.light);
  }

  @override
  void draw(Canvas canvas) {
    final c = _center;
    // The bolt, with a mark so its turning is easy to see.
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(_handle);
    look.solid(
      canvas,
      pill(
        Rect.fromLTRB(_radius * .5, -_radius * .3, _arm, _radius * .3),
        _radius * .22,
      ),
      look.color(4),
      lift: 0,
    );
    look.solid(
      canvas,
      pill(
        Rect.fromLTRB(_arm * .58, -_radius * .4, _arm * 1.02, _radius * .4),
        _radius * .3,
      ),
      look.color(0),
      lift: 0,
    );
    canvas.restore();
    look.circle(canvas, c, _radius, look.color(4), lift: 8);
    look.recess(canvas, disc(c, _radius * .8));
    final tooth = Paint()
      ..strokeWidth = _radius * .05
      ..strokeCap = StrokeCap.round
      ..color = look.ink.withValues(alpha: .55);
    for (var i = 0; i < _teeth; i++) {
      final angle = _bolt + i * 2 * pi / _teeth;
      canvas.drawLine(
        c + Offset.fromDirection(angle, _radius * .64),
        c + Offset.fromDirection(angle + .1, _radius * .76),
        tooth,
      );
    }
    // The little catch that skips over the teeth, lifting as it goes back.
    final lift = _spin < 0 ? (_handle / (2 * pi) * _teeth) % 1 : 0.0;
    look.circle(
      canvas,
      c + Offset.fromDirection(_handle, _radius * (.74 + lift * .06)),
      _radius * .11,
      look.color(2),
      lift: 1,
    );
    look.solid(
      canvas,
      Path()..addPolygon([
        for (var i = 0; i < 6; i++)
          c + Offset.fromDirection(_bolt + i * pi / 3, _radius * .52),
      ], true),
      look.color(1),
      lift: 5,
    );
    canvas.drawCircle(
      c + Offset.fromDirection(_bolt, _radius * .32),
      _radius * .07,
      Paint()..color = look.on(look.color(1)),
    );
  }
}
