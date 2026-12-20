import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import '../core/shapes.dart';
import 'toy_state.dart';

class RecordPlayer extends StatefulWidget {
  const RecordPlayer({super.key});

  @override
  State<RecordPlayer> createState() => _RecordPlayerState();
}

/// Drop the needle, then hold or scratch the record and hear it bend.
class _RecordPlayerState extends ToyState<RecordPlayer> {
  /// Turns a second when it plays properly.
  static const _play = .55;
  static const _side = 16.0;

  /// A tune, as steps on a scale: one note every quarter turn.
  static const _tune = [
    0, 2, 4, 7, 4, 2, 4, -1, 2, 4, 7, 9, 7, 4, 2, -1, //
    4, 7, 9, 11, 9, 7, 4, -1, 2, 4, 2, 0, -3, 0, 0, -1,
  ];
  static const _scale = [0, 2, 4, 5, 7, 9, 11, 12, 14, 16, 17, 19];

  double _spin = 0;
  double _speed = 0;
  double _played = 0;
  bool _on = false;

  /// The arm: 0 resting, 1 on the record.
  double _arm = 0;
  int? _finger;
  double _grabbed = 0;
  double _held = 0;
  int _record = 0;

  Offset _center = Offset.zero;
  double _radius = 140;

  @override
  String get semanticLabel =>
      'Tap the arm to play. Hold or scratch the record.';

  @override
  void layout() {
    final tall = size.height >= size.width;
    _radius = min(
      size.width * (tall ? .32 : .3),
      size.height * (tall ? .3 : .38),
    );
    _center = Offset(size.width * (tall ? .46 : .42), size.height * .5);
  }

  Offset get _pivot => _center + Offset(_radius * 1.12, -_radius * .92);

  @override
  void down(int pointer, Offset at) {
    if ((at - _center).distance < _radius) {
      _finger = pointer;
      _grabbed = (at - _center).direction;
      _held = 0;
      feel.play(Sfx.rub, buzz: Buzz.medium, volume: .5, pitch: .8);
      return wake();
    }
    // Anywhere else moves the arm.
    _on = !_on;
    if (_on) {
      _played = 0;
      feel.play(Sfx.click, buzz: Buzz.medium);
    } else {
      feel.play(Sfx.click, buzz: Buzz.light, pitch: .8);
    }
    wake();
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    if (pointer != _finger) return;
    final now = (at - _center).direction;
    final turn = wrapAngle(now - _grabbed) / (2 * pi);
    _grabbed = now;
    _spin += turn;
    _held = turn;
    if (turn.abs() > .002 && _arm > .9) {
      feel.play(
        Sfx.scrape,
        buzz: Buzz.tick,
        pitch: (.6 + turn.abs() * 30).clamp(.5, 2.2),
        volume: min(1, turn.abs() * 40),
      );
    }
    _sing();
    wake();
  }

  @override
  void up(int pointer) {
    if (pointer != _finger) return;
    _finger = null;
    wake();
  }

  int _last = 0;

  /// Plays the note under the needle each quarter turn.
  void _sing() {
    final step = (_spin * 4).floor();
    if (step == _last) return;
    _last = step;
    if (_arm < .9) return;
    final note = _tune[step % _tune.length];
    if (note < 0) return;
    final bend = (_speed.abs() / _play).clamp(.5, 1.3);
    feel.play(
      Sfx.note,
      buzz: Buzz.tick,
      pitch: pow(2, (_scale[note.clamp(0, _scale.length - 1)] - 5) / 12) * bend,
      volume: (.35 + .65 * bend).clamp(0, 1).toDouble(),
    );
  }

  @override
  bool step(double dt) {
    var moving = false;
    final arm = _on ? 1.0 : 0.0;
    if ((_arm - arm).abs() > .002) {
      final before = _arm;
      _arm += (arm - _arm) * (1 - exp(-6 * dt));
      if (before < .97 && _arm >= .97) {
        feel.play(Sfx.thud, buzz: Buzz.light, volume: .4, pitch: 1.6);
      }
      moving = true;
    } else {
      _arm = arm;
    }
    if (_finger != null) {
      _speed = _held / max(dt, 1e-3);
      _held = 0;
      return true;
    }
    // The motor brings it up to speed, or it coasts to a stop.
    final target = _on && _arm > .9 ? _play : 0.0;
    _speed += (target - _speed) * (1 - exp(-(target > 0 ? 2.2 : 1.1) * dt));
    if (target == 0 && _speed.abs() < .004) {
      _speed = 0;
    } else {
      _spin += _speed * dt;
      if (_arm > .9) _played += _speed * dt;
      _sing();
      moving = true;
    }
    if (_on && _played >= _side) {
      // The end of the side: the arm lifts and goes home.
      _on = false;
      _record++;
      feel.play(Sfx.click, buzz: Buzz.light);
    }
    return moving;
  }

  @override
  void draw(Canvas canvas) {
    final r = _radius;
    final plinth = Rect.fromCenter(
      center: _center.translate(r * .2, 0),
      width: r * 2.9,
      height: r * 2.45,
    );
    look.solid(canvas, pill(plinth, r * .16), look.color(1), lift: 10);
    look.circle(canvas, _center, r * 1.04, const Color(0xFF9AA5B5), lift: 3);
    canvas.save();
    canvas.translate(_center.dx, _center.dy);
    canvas.rotate(_spin * 2 * pi);
    canvas.drawCircle(Offset.zero, r, Paint()..color = const Color(0xFF1E2028));
    final groove = stroke(1.2, Colors.white.withValues(alpha: .07));
    for (var ring = .4; ring < .97; ring += .035) {
      canvas.drawCircle(Offset.zero, r * ring, groove);
    }
    // Light catches the grooves in two wedges, so the turning shows.
    for (final side in const [0.0, pi]) {
      canvas.drawArc(
        Rect.fromCircle(center: Offset.zero, radius: r * .7),
        side - .25,
        .5,
        false,
        stroke(r * .5, Colors.white.withValues(alpha: .05)),
      );
    }
    final label = look.color(const [0, 4, 3, 5][_record % 4]);
    canvas.drawCircle(Offset.zero, r * .34, Paint()..color = label);
    canvas.drawPath(
      Emblem.star.at(Offset(0, -r * .17), r * .1),
      Paint()..color = look.on(label),
    );
    canvas.drawCircle(
      Offset.zero,
      r * .035,
      Paint()..color = const Color(0xFFD9DEE6),
    );
    canvas.restore();
    _drawArm(canvas);
  }

  void _drawArm(Canvas canvas) {
    final r = _radius;
    final pivot = _pivot;
    look.circle(canvas, pivot, r * .17, const Color(0xFFB9C2CF), lift: 4);
    // From resting beside the record, round to the outer grooves and slowly in.
    final rest = pi * .5;
    final reach = pi * .5 + .5 + .32 * (_played / _side).clamp(0, 1);
    final angle = rest + (reach - rest) * _arm;
    final tip = pivot + Offset.fromDirection(angle, r * 1.55);
    final lift = (1 - _arm) * 4;
    canvas.drawLine(
      pivot.translate(lift, lift + 3),
      tip.translate(lift, lift + 3),
      stroke(r * .05, Colors.black.withValues(alpha: .2)),
    );
    canvas.drawLine(pivot, tip, stroke(r * .05, const Color(0xFFD9DEE6)));
    canvas.save();
    canvas.translate(tip.dx, tip.dy);
    canvas.rotate(angle + .4);
    look.solid(
      canvas,
      pill(
        Rect.fromCenter(center: Offset.zero, width: r * .26, height: r * .14),
        r * .03,
      ),
      look.color(4),
      lift: 2 + lift,
    );
    canvas.restore();
  }
}
