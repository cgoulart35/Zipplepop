import 'dart:math';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import 'toy_state.dart';

class Zipper extends StatefulWidget {
  const Zipper({super.key});

  @override
  State<Zipper> createState() => _ZipperState();
}

/// The zipper always runs along the longer side of the screen. Everything here
/// is worked out as if that were vertical, then flipped for landscape.
class _ZipperState extends ToyState<Zipper> {
  static final _swapAxes = Float64List.fromList([
    0, 1, 0, 0, //
    1, 0, 0, 0,
    0, 0, 1, 0,
    0, 0, 0, 1,
  ]);

  bool _wide = false;
  double _width = 0;
  double _length = 0;
  double _pitch = 18;

  /// How far open the zipper is, 0 to 1, so it survives a screen rotation.
  double _open = .3;
  double _speed = 0;
  double _swing = 0;
  double _swingSpeed = 0;
  int _tooth = 0;
  int? _pointer;
  final _fling = Fling();

  double get _top => 46;
  double get _travel => max(1, _length - 46 - 120);
  double get _slider => _top + _open * _travel;

  @override
  String get semanticLabel => 'A big zipper. Drag or flick it open and shut.';

  @override
  void layout() {
    _wide = size.width > size.height;
    _width = size.shortestSide;
    _length = size.longestSide;
    _pitch = (_length / 42).clamp(14.0, 24.0);
    _tooth = (_slider / _pitch).floor();
  }

  double _along(Offset p) => _wide ? p.dx : p.dy;

  @override
  void down(int pointer, Offset at) {
    if (_pointer != null) return;
    _pointer = pointer;
    _speed = 0;
    _fling.reset();
    feel.play(Sfx.tick, buzz: Buzz.light);
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    if (pointer != _pointer) return;
    final amount = _along(delta);
    _fling.add(amount, time);
    _slide(amount);
    _swingSpeed -= amount * .12;
    wake();
  }

  @override
  void up(int pointer) {
    if (pointer != _pointer) return;
    _pointer = null;
    _speed = _fling.velocity.clamp(-5000, 5000);
    wake();
  }

  /// Moves the slider, clicking once for each tooth passed.
  bool _slide(double amount) {
    final before = _open;
    final target = _open + amount / _travel;
    _open = target.clamp(0, 1);
    final tooth = (_slider / _pitch).floor();
    if (tooth != _tooth) {
      _tooth = tooth;
      feel.play(Sfx.zip, buzz: Buzz.tick, pitch: .75 + _open * .8, volume: .85);
    }
    final hitEnd = target != _open;
    if (hitEnd && before != _open) {
      feel.play(Sfx.clack, buzz: Buzz.heavy, pitch: _open == 0 ? 1.2 : .85);
    }
    return hitEnd;
  }

  @override
  bool step(double dt) {
    if (_pointer == null && _speed != 0) {
      if (_slide(_speed * dt)) _speed *= -.25;
      _speed *= exp(-2.6 * dt);
      if (_speed.abs() < 12) _speed = 0;
    }
    _swingSpeed += (-_swing * 90 - _swingSpeed * 5) * dt;
    _swing = (_swing + _swingSpeed * dt).clamp(-.9, .9);
    final swinging = _swing.abs() + _swingSpeed.abs() > .01;
    if (!swinging) _swing = _swingSpeed = 0;
    return _speed != 0 || swinging;
  }

  double _gap(double y) {
    if (y >= _slider) return 0;
    final spread = _width * .3 * (.35 + .65 * _open);
    return spread * (1 - exp(-(_slider - y) / (_length * .22)));
  }

  @override
  void draw(Canvas canvas) {
    if (_wide) canvas.transform(_swapAxes);
    final middle = _width / 2;

    // What's hiding behind the fabric.
    canvas.save();
    final opening = Path()..moveTo(middle, _slider);
    for (var y = _slider; y > -20; y -= 8) {
      opening.lineTo(middle - _gap(y), y);
    }
    for (var y = -20.0; y < _slider; y += 8) {
      opening.lineTo(middle + _gap(y), y);
    }
    canvas.clipPath(opening..close());
    const stripe = 46.0;
    for (var i = 0; i * stripe < _length; i++) {
      canvas.drawRect(
        Rect.fromLTWH(0, i * stripe, _width, stripe + 1),
        Paint()..color = look.color(i),
      );
    }
    canvas.restore();

    for (final side in const [-1.0, 1.0]) {
      final edge = middle + side * _width * .42;
      final fabric = Path()..moveTo(edge, -20);
      for (var y = -20.0; y < _slider; y += 8) {
        fabric.lineTo(middle + side * _gap(y), y);
      }
      fabric
        ..lineTo(middle, _slider)
        ..lineTo(middle, _length + 20)
        ..lineTo(edge, _length + 20)
        ..close();
      canvas.drawPath(
        fabric,
        Paint()
          ..color = look.finish == Finish.glow
              ? Color.lerp(look.background[1], look.color(5), .28)!
              : look.color(5),
      );
      // Stitching.
      final thread = Paint()
        ..color = look.ink.withValues(alpha: .35)
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round;
      for (var y = 6.0; y < _length; y += 18) {
        final x = edge - side * 12;
        canvas.drawLine(Offset(x, y), Offset(x, y + 9), thread);
      }
    }

    for (var i = 0; i * _pitch < _length; i++) {
      final y = i * _pitch;
      for (final side in const [-1.0, 1.0]) {
        final at = y + (side > 0 ? _pitch / 2 : 0);
        final inner = middle + side * (_gap(at) - 5);
        final outer = inner + side * _pitch * 1.15;
        look.solid(
          canvas,
          pill(
            Rect.fromLTRB(
              min(inner, outer),
              at - _pitch * .22,
              max(inner, outer),
              at + _pitch * .22,
            ),
            3,
          ),
          look.color(2),
          lift: 1.5,
          light: true,
        );
      }
    }

    canvas.save();
    canvas.translate(middle, _slider);
    final width = (_width * .085).clamp(30.0, 52.0);
    look.solid(
      canvas,
      Path()..addRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTRB(-width, -width * .9, width, width * .8),
          topLeft: Radius.circular(width * .7),
          topRight: Radius.circular(width * .7),
          bottomLeft: Radius.circular(width * .35),
          bottomRight: Radius.circular(width * .35),
        ),
      ),
      look.color(0),
    );
    canvas.rotate(_swing);
    look.solid(
      canvas,
      Path()
        ..fillType = PathFillType.evenOdd
        ..addPath(
          pill(
            Rect.fromLTRB(-width * .42, -width * .2, width * .42, width * 2.5),
          ),
          Offset.zero,
        )
        ..addPath(disc(Offset(0, width * 2.05), width * .2), Offset.zero),
      look.color(1),
    );
    canvas.restore();
  }
}
