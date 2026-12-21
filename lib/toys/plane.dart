import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import 'toy_state.dart';

class PaperPlane extends StatefulWidget {
  const PaperPlane({super.key});

  @override
  State<PaperPlane> createState() => _PaperPlaneState();
}

/// Fold a sheet into a plane, then hold a finger out and it flies to it.
class _PaperPlaneState extends ToyState<PaperPlane> {
  static const _done = 3;

  int _folds = 0;
  int _sheet = 0;
  double _squash = 0;
  Offset? _foldFrom;

  Offset _at = Offset.zero;
  double _heading = -pi / 2;
  double _speed = 0;
  double _height = 0;
  double _bank = 0;
  int? _pilot;
  Offset _target = Offset.zero;
  double _sinceWhoosh = 0;
  bool _sliding = false;

  double _long = 100;
  Rect _new = Rect.zero;

  @override
  String get semanticLabel =>
      'Swipe down to fold the paper, then hold anywhere and it flies to your finger.';

  @override
  void layout() {
    _long = size.shortestSide * (_folds < _done ? .55 : .24);
    _new = Rect.fromCenter(
      center: Offset(size.width / 2, size.height - 38),
      width: 130,
      height: 46,
    );
    if (_folds < _done || _at == Offset.zero) {
      _at = Offset(size.width / 2, size.height * .52);
    }
    _at = Offset(_at.dx.clamp(0, size.width), _at.dy.clamp(0, size.height));
  }

  Color get _paper => Color.lerp(look.color(_sheet), Colors.white, .55)!;

  @override
  void down(int pointer, Offset at) {
    if (_folds < _done) {
      _foldFrom = at;
      feel.play(Sfx.rub, buzz: Buzz.light, pitch: 1.4, volume: .35);
      return;
    }
    if (_pilot == null &&
        _height == 0 &&
        _speed == 0 &&
        _new.inflate(6).contains(at)) {
      // A fresh sheet to fold.
      _folds = 0;
      _sheet++;
      _heading = -pi / 2;
      layout();
      feel.play(Sfx.peel, buzz: Buzz.medium, pitch: .8);
      return wake();
    }
    _pilot ??= pointer;
    _target = at;
    _sliding = false;
    if (_height < .2) {
      feel.play(Sfx.zip, buzz: Buzz.medium, pitch: .9, volume: .35);
    }
    wake();
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    if (_folds < _done) {
      final from = _foldFrom;
      if (from == null || at.dy - from.dy < 40) return;
      _foldFrom = null;
      _folds++;
      _squash = 1;
      if (_folds == _done) _long = size.shortestSide * .24;
      feel.play(Sfx.peel, buzz: Buzz.medium, pitch: 1.1 + _folds * .1);
      feel.play(Sfx.click, buzz: Buzz.none, volume: .4, pitch: 1.3);
      wake();
      return;
    }
    if (pointer == _pilot) _target = at;
  }

  @override
  void up(int pointer) {
    _foldFrom = null;
    if (pointer == _pilot) _pilot = null;
  }

  @override
  bool step(double dt) {
    var moving = false;
    if (_squash > 0) {
      _squash = max(0, _squash - dt * 4);
      moving = true;
    }
    if (_folds < _done) return moving;
    final fast = size.shortestSide * (calm ? .6 : .85);
    var turn = 0.0;
    if (_pilot != null) {
      _height = min(1, _height + dt * 2);
      _speed += (fast - _speed) * min(1, dt * 2.5);
      final want = (_target - _at).direction;
      final gap = wrapAngle(want - _heading);
      turn = gap.clamp(-3.2, 3.2);
    } else if (_height > 0) {
      // Gliding down, turning gently back toward the middle near the edges.
      _height = max(0, _height - dt * .38);
      _speed += (fast * .6 - _speed) * min(1, dt);
      final margin = size.shortestSide * .15;
      final edge =
          _at.dx < margin ||
          _at.dx > size.width - margin ||
          _at.dy < margin ||
          _at.dy > size.height - margin;
      turn = edge
          ? wrapAngle((size.center(Offset.zero) - _at).direction - _heading)
                .clamp(-2.0, 2.0)
          : _bank * 1.5;
      if (_height == 0) {
        _sliding = true;
        feel.play(Sfx.rub, buzz: Buzz.light, pitch: .9, volume: .4);
      }
    } else if (_sliding) {
      _speed *= exp(-5 * dt);
      if (_speed < 4) {
        _speed = 0;
        _sliding = false;
      }
    }
    _heading += turn * dt;
    _bank += (turn * .25 - _bank) * min(1, dt * 4);
    if (_speed > 0) {
      _at += Offset.fromDirection(_heading, _speed * dt);
      _at = Offset(
        _at.dx.clamp(_long * .4, size.width - _long * .4),
        _at.dy.clamp(_long * .5, size.height - _long * .5),
      );
      moving = true;
    }
    if (_pilot != null && turn.abs() > 2) {
      _sinceWhoosh += dt;
      if (_sinceWhoosh > .45) {
        _sinceWhoosh = 0;
        feel.play(Sfx.rub, buzz: Buzz.tick, pitch: 1.6, volume: .2);
      }
    }
    if (_bank.abs() > .002) moving = true;
    return moving || _pilot != null;
  }

  @override
  void draw(Canvas canvas) {
    if (_folds < _done) {
      _drawSheet(canvas);
      return;
    }
    // Its shadow on the ground drifts away as it climbs.
    final lift = _height * _long * .5;
    canvas.save();
    canvas.translate(_at.dx + lift * .6, _at.dy + lift);
    canvas.rotate(_heading + pi / 2);
    canvas.scale(1 - _height * .15);
    canvas.drawPath(
      _plane(),
      Paint()..color = Colors.black.withValues(alpha: .14 - _height * .05),
    );
    canvas.restore();
    canvas.save();
    canvas.translate(_at.dx, _at.dy);
    canvas.rotate(_heading + pi / 2);
    canvas.scale(
      max(.35, cos(_bank * 2)) * (1 + _height * .08),
      1 + _height * .08,
    );
    look.solid(canvas, _plane(), _paper, lift: 2 + _height * 4, light: true);
    final crease = stroke(1.4, shade(_paper, -.25));
    canvas.drawLine(Offset(0, -_long / 2), Offset(0, _long / 2), crease);
    canvas.drawLine(
      Offset(0, -_long / 2),
      Offset(-_long * .12, _long / 2),
      crease,
    );
    canvas.drawLine(
      Offset(0, -_long / 2),
      Offset(_long * .12, _long / 2),
      crease,
    );
    canvas.restore();
    if (_pilot == null && _height == 0 && _speed == 0) {
      look.button(canvas, _new, 'New', look.color(3));
    }
  }

  Path _plane() {
    final l = _long;
    return Path()..addPolygon([
      Offset(0, -l / 2),
      Offset(l * .36, l / 2),
      Offset(0, l * .38),
      Offset(-l * .36, l / 2),
    ], true);
  }

  void _drawSheet(Canvas canvas) {
    final a = _long * .36, h = _long * .5;
    final points = switch (_folds) {
      0 => [Offset(-a, -h), Offset(a, -h), Offset(a, h), Offset(-a, h)],
      1 => [
        Offset(-a, h),
        Offset(-a, -h + a),
        Offset(0, -h),
        Offset(a, -h + a),
        Offset(a, h),
      ],
      _ => [
        Offset(-a * .75, h),
        Offset(-a * .75, -h + a * 1.5),
        Offset(0, -h),
        Offset(a * .75, -h + a * 1.5),
        Offset(a * .75, h),
      ],
    };
    canvas.save();
    canvas.translate(_at.dx, _at.dy);
    canvas.scale(1 - _squash * .12, 1 + _squash * .04);
    look.solid(
      canvas,
      Path()..addPolygon(points, true),
      _paper,
      lift: 4,
      light: true,
    );
    final crease = stroke(1.4, shade(_paper, -.22));
    canvas.drawLine(Offset(0, -h), Offset(0, h), crease);
    if (_folds >= 1) {
      // The edges of the folded-down flaps.
      final corner = _folds == 1
          ? Offset(a, -h + a)
          : Offset(a * .75, -h + a * 1.5);
      final meet = Offset(0, _folds == 1 ? -h + a : -h + a * 2.1);
      canvas.drawLine(Offset(-corner.dx, corner.dy), meet, crease);
      canvas.drawLine(corner, meet, crease);
    }
    canvas.restore();
    // A gentle arrow shows which way to swipe.
    final tip = _at + Offset(0, h + 46);
    final arrow = stroke(4, look.ink.withValues(alpha: .25));
    canvas.drawLine(tip - const Offset(0, 26), tip, arrow);
    canvas.drawLine(tip, tip + const Offset(-9, -9), arrow);
    canvas.drawLine(tip, tip + const Offset(9, -9), arrow);
  }
}
