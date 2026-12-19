import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import 'toy_state.dart';

class Safe extends StatefulWidget {
  const Safe({super.key});

  @override
  State<Safe> createState() => _SafeState();
}

/// Three secret numbers can only be found by feel: they thunk instead of tick.
/// Resting on one for a moment unlocks it, in any order.
class _SafeState extends ToyState<Safe> {
  static const _numbers = 40;
  static const _dwell = .35;

  var _secrets = <int>{};
  final _found = <int>{};
  double _angle = 0;
  int _number = 0;
  double _rested = 0;
  double _open = 0;
  bool _opening = false;
  int? _pointer;
  Offset _center = Offset.zero;
  double _radius = 120;

  @override
  String get semanticLabel =>
      'A safe dial. Turn slowly and feel for the three heavy clicks.';

  @override
  void initState() {
    super.initState();
    _scramble();
  }

  void _scramble() {
    _found.clear();
    // One in each third of the dial, so none are bunched together.
    _secrets = {
      for (var i = 0; i < 3; i++)
        4 + i * (_numbers ~/ 3) + random.nextInt(_numbers ~/ 3 - 3),
    };
  }

  @override
  void layout() {
    _center = size.center(Offset(0, size.height * .03));
    _radius = min(size.width * .4, size.height * .34).clamp(50.0, 260.0);
  }

  @override
  void down(int pointer, Offset at) {
    if (_pointer != null) return;
    _pointer = pointer;
    if (_opening) {
      _opening = false;
      _scramble();
      feel.play(Sfx.thud, buzz: Buzz.heavy);
    } else {
      feel.play(Sfx.tick, buzz: Buzz.light);
    }
    wake();
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    if (pointer != _pointer || _opening) return;
    final from = at - delta - _center;
    final to = at - _center;
    if (min(from.distance, to.distance) < _radius * .12) return;
    _angle += wrapAngle(to.direction - from.direction);
    final number = (-_angle / (2 * pi) * _numbers).round() % _numbers;
    if (number != _number) {
      _number = number;
      _rested = 0;
      _secrets.contains(number) && !_found.contains(number)
          ? feel.play(Sfx.clack, buzz: Buzz.heavy, pitch: .7)
          : feel.play(Sfx.tick, buzz: Buzz.tick, volume: .6);
    }
    wake();
  }

  @override
  void up(int pointer) {
    if (pointer == _pointer) _pointer = null;
  }

  @override
  bool step(double dt) {
    final resting = _secrets.contains(_number) && !_found.contains(_number);
    if (resting && !_opening) {
      _rested += dt;
      if (_rested >= _dwell) {
        _found.add(_number);
        if (_found.length == _secrets.length) {
          _opening = true;
          feel.play(Sfx.chime, buzz: Buzz.heavy);
        } else {
          feel.play(
            Sfx.clink,
            buzz: Buzz.heavy,
            pitch: .8 + _found.length * .2,
          );
        }
      }
    }
    final target = _opening ? 1.0 : 0.0;
    if ((_open - target).abs() < .004) {
      _open = target;
    } else {
      _open += (target - _open) * (1 - exp(-5 * dt));
    }
    return resting && !_opening || _open != target;
  }

  @override
  void draw(Canvas canvas) {
    for (var i = 0; i < 3; i++) {
      final at = _center + Offset((i - 1) * _radius * .4, -_radius * 1.3);
      look.recess(canvas, disc(at, _radius * .11));
      if (i < _found.length) {
        look.circle(canvas, at, _radius * .1, look.color(3), lift: 2);
      }
    }
    look.recess(canvas, disc(_center, _radius * 1.08));
    if (_open > 0) {
      for (var i = 0; i < 12; i++) {
        canvas.drawArc(
          Rect.fromCircle(center: _center, radius: _radius),
          i * pi / 6 + _open,
          pi / 6 + .02,
          true,
          Paint()..color = look.color(i),
        );
      }
    }
    canvas.save();
    // The door swings open on its left edge.
    canvas.translate(_center.dx - _radius, _center.dy);
    canvas.scale(1 - _open * .82, 1);
    canvas.translate(_radius, 0);
    look.circle(canvas, Offset.zero, _radius, look.color(4), lift: 10);
    canvas.rotate(_angle);
    final line = Paint()
      ..strokeCap = StrokeCap.round
      ..color = Colors.white;
    for (var i = 0; i < _numbers; i++) {
      final major = i % 5 == 0;
      canvas.drawLine(
        Offset(0, -_radius * .95),
        Offset(0, -_radius * (major ? .83 : .88)),
        line..strokeWidth = major ? 4 : 2,
      );
      if (major) {
        look.label(
          canvas,
          '$i',
          Offset(0, -_radius * .7),
          _radius * .13,
          color: Colors.white,
        );
      }
      canvas.rotate(2 * pi / _numbers);
    }
    look.circle(canvas, Offset.zero, _radius * .5, look.color(5), lift: 5);
    for (var i = 0; i < 3; i++) {
      look.solid(
        canvas,
        pill(
          Rect.fromCenter(
            center: Offset(0, -_radius * .24),
            width: _radius * .13,
            height: _radius * .4,
          ),
        ),
        look.color(2),
        lift: 0,
      );
      canvas.rotate(2 * pi / 3);
    }
    canvas.restore();
    look.solid(
      canvas,
      Path()..addPolygon([
        _center + Offset(0, -_radius * .98),
        _center + Offset(-_radius * .07, -_radius * 1.13),
        _center + Offset(_radius * .07, -_radius * 1.13),
      ], true),
      look.color(0),
      lift: 2,
    );
  }
}
