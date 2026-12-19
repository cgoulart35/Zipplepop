import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import 'toy_state.dart';

class Gears extends StatefulWidget {
  const Gears({super.key});

  @override
  State<Gears> createState() => _GearsState();
}

/// Angle of a gear that meshes with a neighbor, so that a tooth of one always
/// meets a gap of the other. [toward] is the direction from neighbor to gear.
@visibleForTesting
double meshedAngle(
  double neighbor,
  int neighborTeeth,
  int teeth,
  double toward,
) => toward + pi - pi / teeth + (toward - neighbor) * neighborTeeth / teeth;

class _GearsState extends ToyState<Gears> {
  static const _teeth = [16, 10, 22, 12, 18];

  /// Direction from each gear to the next, for a tall screen.
  static const _turns = [60.0, 110.0, 55.0, 125.0];

  var _centers = <Offset>[];
  var _towards = <double>[];

  /// Size of one tooth. A gear's radius is this times half its tooth count.
  double _module = 10;
  double _angle = 0;
  double _speed = 0;
  int _tooth = 0;
  int? _pointer;
  int _held = 0;
  final _fling = Fling();

  @override
  String get semanticLabel =>
      'Five gears that turn together. Spin any one of them.';

  double _radius(int i) => _teeth[i] / 2 * _module;

  @override
  void layout() {
    final wide = size.width > size.height;
    _towards = [
      for (final turn in _turns) (wide ? 90 - turn : turn) * pi / 180,
    ];
    final raw = [Offset.zero];
    for (var i = 0; i < _towards.length; i++) {
      raw.add(
        raw.last +
            Offset.fromDirection(_towards[i], (_teeth[i] + _teeth[i + 1]) / 2),
      );
    }
    var bounds = Rect.fromCircle(center: raw.first, radius: _teeth.first / 2);
    for (var i = 1; i < raw.length; i++) {
      bounds = bounds.expandToInclude(
        Rect.fromCircle(center: raw[i], radius: _teeth[i] / 2),
      );
    }
    bounds = bounds.inflate(2);
    _module = min(size.width / bounds.width, size.height / bounds.height);
    _centers = [
      for (final center in raw)
        size.center(Offset.zero) + (center - bounds.center) * _module,
    ];
  }

  @override
  void down(int pointer, Offset at) {
    if (_pointer != null) return;
    _pointer = pointer;
    _fling.reset();
    var nearest = double.infinity;
    for (var i = 0; i < _centers.length; i++) {
      final distance = (_centers[i] - at).distance - _radius(i);
      if (distance < nearest) {
        nearest = distance;
        _held = i;
      }
    }
    feel.play(Sfx.tick, buzz: _speed.abs() > 1 ? Buzz.heavy : Buzz.light);
    _speed = 0;
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    if (pointer != _pointer) return;
    final center = _centers[_held];
    final from = at - delta - center;
    final to = at - center;
    if (min(from.distance, to.distance) < _radius(_held) * .15) return;
    // Work out how far that turns the first gear, which drives the rest.
    final turn =
        wrapAngle(to.direction - from.direction) *
        _teeth[_held] /
        _teeth.first *
        (_held.isOdd ? -1 : 1);
    _angle += turn;
    _fling.add(turn, time);
    _click();
    wake();
  }

  @override
  void up(int pointer) {
    if (pointer != _pointer) return;
    _pointer = null;
    _speed = _fling.velocity.clamp(-16, 16);
    wake();
  }

  void _click() {
    final tooth = (_angle / (2 * pi) * _teeth.first).floor();
    if (tooth == _tooth) return;
    _tooth = tooth;
    feel.play(
      tooth % 4 == 0 ? Sfx.clack : Sfx.click,
      buzz: tooth % 4 == 0 ? Buzz.medium : Buzz.light,
      pitch: .8 + _speed.abs() / 40,
      volume: .6,
    );
  }

  @override
  bool step(double dt) {
    if (_pointer != null) return false;
    _angle += _speed * dt;
    _speed *= exp(-.7 * dt);
    _speed -= _speed.sign * min(_speed.abs(), .25 * dt);
    _click();
    return _speed != 0;
  }

  Path _gear(int i, double angle) {
    final radius = _radius(i);
    final root = radius - _module * .95;
    final tip = radius + _module * .75;
    final pitch = 2 * pi / _teeth[i];
    return Path()..addPolygon([
      for (var tooth = 0; tooth < _teeth[i]; tooth++)
        for (final (offset, reach) in [
          (-.3, root),
          (-.14, tip),
          (.14, tip),
          (.3, root),
        ])
          _centers[i] +
              Offset.fromDirection(angle + (tooth + offset) * pitch, reach),
    ], true);
  }

  @override
  void draw(Canvas canvas) {
    var angle = _angle;
    for (var i = 0; i < _teeth.length; i++) {
      if (i > 0) {
        angle = meshedAngle(angle, _teeth[i - 1], _teeth[i], _towards[i - 1]);
      }
      final radius = _radius(i);
      look.solid(canvas, _gear(i, angle), look.color(i), lift: 5);
      for (var hole = 0; hole < 5; hole++) {
        canvas.drawCircle(
          _centers[i] +
              Offset.fromDirection(angle + hole * 2 * pi / 5, radius * .52),
          radius * .15,
          Paint()
            ..color = hole == 0
                ? Colors.white.withValues(alpha: .85)
                : look.ink.withValues(alpha: .28),
        );
      }
      look.circle(canvas, _centers[i], radius * .2, look.color(i + 3), lift: 2);
    }
  }
}
