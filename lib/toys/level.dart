import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import '../core/motion.dart';
import 'toy_state.dart';

class Level extends StatefulWidget {
  const Level({super.key});

  @override
  State<Level> createState() => _LevelState();
}

/// A round spirit level and a straight one. Both click when perfectly flat.
class _LevelState extends ToyState<Level> {
  static const _flat = .035;

  /// Where each bubble is and wants to be, from -1 to 1.
  Offset _bubble = const Offset(.5, -.4);
  Offset _speed = Offset.zero;
  Offset _sensed = const Offset(.5, -.4);
  Offset _wokenAt = Offset.zero;
  Offset? _held;
  bool _centered = false;
  int _ring = 0;
  Offset _dial = Offset.zero;
  double _radius = 130;
  Rect _tube = Rect.zero;

  @override
  String get semanticLabel =>
      'Lay your phone flat and find the click, or push the bubble.';

  @override
  Motion createMotion() => Motion(
    onGravity: (g) {
      final pull = sqrt(g.x * g.x + g.y * g.y + g.z * g.z);
      if (pull < 1) return;
      // Bubbles float uphill. A quarter of the way to upright is the edge.
      final lean = Offset(g.x, -g.y) / pull * 2.6;
      _sensed = _limit(Offset.lerp(_sensed, lean, .2)!);
      if ((_sensed - _wokenAt).distance > .012) {
        _wokenAt = _sensed;
        wake();
      }
    },
  );

  Offset _limit(Offset at) => at.distance > 1 ? at / at.distance : at;

  @override
  void layout() {
    final wide = size.width > size.height;
    final unit = min(size.shortestSide, 620.0);
    _radius = unit * (wide ? .36 : .34);
    final middle = size.center(Offset.zero);
    _dial = middle.translate(
      wide ? -size.width * .2 : 0,
      wide ? 0 : -unit * .16,
    );
    _tube = Rect.fromCenter(
      center: wide
          ? Offset(middle.dx + size.width * .23, middle.dy)
          : Offset(middle.dx, _dial.dy + _radius + unit * .26),
      width: min(unit * .8, size.width * (wide ? .4 : .86)),
      height: unit * .2,
    );
  }

  void _push(Offset at) {
    _held = _tube.inflate(20).contains(at)
        ? _limit(
            Offset((at.dx - _tube.center.dx) / (_tube.width * .4), _bubble.dy),
          )
        : _limit((at - _dial) / (_radius * .78));
    wake();
  }

  @override
  void down(int pointer, Offset at) {
    feel.play(Sfx.tick, buzz: Buzz.light);
    _push(at);
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) => _push(at);

  @override
  void up(int pointer) {
    _held = null;
    wake();
  }

  @override
  bool step(double dt) {
    final target = _held ?? _sensed;
    _speed += ((target - _bubble) * 60 - _speed * settle(7)) * dt;
    _bubble = _limit(_bubble + _speed * dt);
    final off = _bubble.distance;
    final ring = (off * 6).floor();
    if (ring != _ring) {
      _ring = ring;
      feel.play(Sfx.tick, buzz: Buzz.tick, pitch: 1.5 - off * .7, volume: .5);
    }
    if (!_centered && off < _flat) {
      _centered = true;
      feel.play(Sfx.clack, buzz: Buzz.heavy, pitch: 1.1);
      feel.play(Sfx.clink, buzz: Buzz.none, volume: .6);
    } else if (_centered && off > _flat * 2.4) {
      _centered = false;
    }
    if ((target - _bubble).distance < .003 && _speed.distance < .01) {
      _bubble = target;
      _speed = Offset.zero;
      return false;
    }
    return true;
  }

  @override
  void draw(Canvas canvas) {
    final fluid = _centered ? look.color(3) : look.color(2);
    Paint line(double width) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..color = look.ink.withValues(alpha: .55);
    look.circle(canvas, _dial, _radius * 1.16, look.color(4), lift: 8);
    look.circle(canvas, _dial, _radius, fluid, lift: 0);
    for (final ring in const [.26, .55, .85]) {
      canvas.drawCircle(_dial, _radius * ring, line(ring < .3 ? 3 : 1.5));
    }
    _drawBubble(canvas, _dial + _bubble * _radius * .78, _radius * .21);

    look.solid(
      canvas,
      pill(_tube.inflate(_tube.height * .2), _tube.height * .35),
      look.color(4),
      lift: 8,
    );
    look.solid(canvas, pill(_tube), fluid, lift: 0);
    for (final side in const [-1, 1]) {
      final x = _tube.center.dx + side * _tube.height * .62;
      canvas.drawLine(Offset(x, _tube.top), Offset(x, _tube.bottom), line(3));
    }
    _drawBubble(
      canvas,
      _tube.center.translate(_bubble.dx * _tube.width * .4, 0),
      _tube.height * .36,
      stretch: 1.45,
    );
  }

  void _drawBubble(Canvas canvas, Offset at, double r, {double stretch = 1}) {
    final shape = Rect.fromCenter(
      center: at,
      width: r * 2 * stretch,
      height: r * 2,
    );
    canvas.drawOval(shape, Paint()..color = const Color(0x99FFFFFF));
    canvas.drawOval(
      shape,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = shade(look.ink, look.dark ? -.4 : 0).withValues(alpha: .6),
    );
    canvas.drawCircle(
      at.translate(-r * .4 * stretch, -r * .4),
      r * .17,
      Paint()..color = Colors.white,
    );
  }
}
