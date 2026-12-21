import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import 'toy_state.dart';

class WindUpRobot extends StatefulWidget {
  const WindUpRobot({super.key});

  @override
  State<WindUpRobot> createState() => _WindUpRobotState();
}

/// Turn the key round and round, let go, and off it marches.
class _WindUpRobotState extends ToyState<WindUpRobot> {
  static const _most = 8.0;

  double _x = 0;
  int _facing = 1;
  double _wound = 0;
  double _key = 0;
  double _stride = 0;
  int _steps = 0;
  double _hop = 0;
  double _hopSpeed = 0;
  double _blink = 0;
  int? _winder;
  double? _angle;
  double _moved = 0;
  int _clicks = 0;

  double _floor = 0;
  double _tall = 100;

  @override
  String get semanticLabel => 'Turn the key round and round, then let go.';

  @override
  void layout() {
    _floor = size.height * .78;
    _tall = min(size.height * .34, size.width * .42);
    _x = _x == 0
        ? size.width / 2
        : _x.clamp(_tall * .4, size.width - _tall * .4);
  }

  double get _width => _tall * .55;
  Offset get _body => Offset(_x, _floor - _tall * .42 - _hop);
  Offset get _keyAt => _body + Offset(-_facing * _width * .62, 0);

  @override
  void down(int pointer, Offset at) {
    if (_winder != null) return;
    _winder = pointer;
    _angle = (at - _keyAt).direction;
    _moved = 0;
    feel.play(Sfx.click, buzz: Buzz.light, pitch: .9, volume: .5);
    wake();
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    if (pointer != _winder) return;
    _moved += delta.distance;
    if ((at - _keyAt).distance < 10) return;
    final angle = (at - _keyAt).direction;
    final turned = wrapAngle(angle - (_angle ?? angle));
    _angle = angle;
    if (_wound >= _most) return;
    // Either way round winds it, like a real key that only turns one way.
    _wound = min(_most, _wound + turned.abs() / (2 * pi));
    _key += turned.abs();
    final clicks = (_wound * 4).floor();
    if (clicks != _clicks) {
      _clicks = clicks;
      feel.play(
        Sfx.click,
        buzz: Buzz.tick,
        volume: .45,
        pitch: 1.1 + _wound / _most * .4,
      );
      if (_wound >= _most) feel.play(Sfx.clack, buzz: Buzz.medium, pitch: 1.2);
    }
    wake();
  }

  @override
  void up(int pointer) {
    if (pointer != _winder) return;
    _winder = null;
    _angle = null;
    if (_moved < 10 && _wound < .05) {
      // A tap just makes it hop and blink.
      _hopSpeed = _tall * 1.6;
      _blink = 1;
      feel.play(Sfx.note, buzz: Buzz.light, pitch: 1.9, volume: .3);
    } else if (_wound > 0) {
      feel.play(Sfx.boing, buzz: Buzz.light, pitch: 1.6, volume: .3);
    }
    wake();
  }

  @override
  bool step(double dt) {
    var moving = false;
    if (_winder == null && _wound > 0) {
      // The spring lets go a little at a time, fast at first.
      final pace = min(1.0, _wound / 2) * _tall * (calm ? .45 : .7);
      _wound = max(0, _wound - dt * .55);
      _key -= dt * 5 * min(1, _wound + .2);
      _x += _facing * pace * dt;
      final before = _stride;
      _stride += pace * dt / (_tall * .12);
      if ((_stride / pi).floor() != (before / pi).floor()) {
        _steps++;
        feel.play(
          Sfx.tick,
          buzz: Buzz.tick,
          volume: .4,
          pitch: _steps.isEven ? 1.25 : 1.05,
        );
      }
      final edge = _width * .8;
      if (_x < edge || _x > size.width - edge) {
        _x = _x.clamp(edge, size.width - edge);
        _facing = -_facing;
        feel.play(Sfx.clack, buzz: Buzz.light, pitch: 1.1, volume: .5);
      }
      if (_wound == 0) {
        feel.play(Sfx.rub, buzz: Buzz.light, pitch: .6, volume: .35);
        _blink = 1;
      }
      moving = true;
    } else if (_stride % pi != 0 && _winder == null) {
      // Feet come together when it stops.
      _stride = (_stride / pi).round() * pi;
    }
    if (_hopSpeed != 0 || _hop > 0) {
      _hop += _hopSpeed * dt;
      _hopSpeed -= _tall * 8 * dt;
      if (_hop <= 0) {
        _hop = 0;
        _hopSpeed = 0;
        feel.play(Sfx.clack, buzz: Buzz.light, pitch: .8, volume: .4);
      }
      moving = true;
    }
    if (_blink > 0) {
      _blink = max(0, _blink - dt * 4);
      moving = true;
    }
    return moving;
  }

  @override
  void draw(Canvas canvas) {
    canvas.drawRect(
      Rect.fromLTRB(0, _floor, size.width, size.height),
      Paint()..color = look.ink.withValues(alpha: .06),
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(_x, _floor + 4),
        width: _width * 1.4,
        height: 12,
      ),
      Paint()..color = Colors.black.withValues(alpha: .12),
    );
    final metal = look.color(4);
    final body = _body;
    final w = _width, t = _tall;
    final swing = sin(_stride) * .5;
    // Legs and arms swing opposite ways.
    for (final side in [-1, 1]) {
      final lift = max(0.0, sin(_stride + (side == 1 ? 0 : pi))) * t * .05;
      final leg = Rect.fromCenter(
        center: Offset(body.dx + side * w * .2, _floor - t * .1 - lift - _hop),
        width: w * .22,
        height: t * .2,
      );
      look.solid(canvas, pill(leg, w * .06), shade(metal, -.2), lift: 3);
      look.solid(
        canvas,
        pill(
          Rect.fromCenter(
            center: Offset(leg.center.dx + _facing * w * .05, leg.bottom),
            width: w * .34,
            height: t * .05,
          ),
          t * .02,
        ),
        shade(metal, -.35),
        lift: 2,
      );
    }
    final key = _keyAt;
    canvas.drawLine(
      key,
      key + Offset(_facing * w * .2, 0),
      stroke(t * .03, const Color(0xFFC9A24A)),
    );
    canvas.save();
    canvas.translate(key.dx, key.dy);
    canvas.scale(max(.15, cos(_key).abs()), 1);
    for (final side in [-1, 1]) {
      look.circle(
        canvas,
        Offset(0, side * t * .07),
        t * .07,
        const Color(0xFFE2B85A),
        lift: 2,
      );
    }
    canvas.restore();
    final chest = Rect.fromCenter(center: body, width: w, height: t * .42);
    look.solid(canvas, pill(chest, w * .14), metal, lift: 6);
    for (var i = 0; i < 3; i++) {
      final lit = _wound > i * 2.5 + .01;
      canvas.drawCircle(
        body + Offset((i - 1) * w * .22, t * .07),
        t * .03,
        Paint()..color = lit ? look.color(i) : shade(metal, -.3),
      );
    }
    for (final side in [-1, 1]) {
      final shoulder = body + Offset(side * w * .52, -t * .12);
      final hand =
          shoulder +
          Offset.fromDirection(
            pi / 2 + side * .25 + swing * side * _facing,
            t * .22,
          );
      canvas.drawLine(shoulder, hand, stroke(t * .055, shade(metal, -.1)));
      look.circle(canvas, hand, t * .04, shade(metal, -.25), lift: 2);
    }
    final head = Rect.fromCenter(
      center: body - Offset(0, t * .36),
      width: w * .85,
      height: t * .3,
    );
    canvas.drawLine(
      head.topCenter,
      head.topCenter - Offset(_facing * t * .04, t * .12),
      stroke(2.5, look.ink.withValues(alpha: .6)),
    );
    look.circle(
      canvas,
      head.topCenter - Offset(_facing * t * .04, t * .13),
      t * .035,
      look.color(0),
      lift: 2,
    );
    look.solid(canvas, pill(head, w * .16), shade(metal, .1), lift: 6);
    final open = 1 - sin(_blink * pi);
    for (final side in [-1, 1]) {
      final eye =
          head.center + Offset(side * w * .18 + _facing * w * .05, -t * .01);
      canvas.drawOval(
        Rect.fromCenter(
          center: eye,
          width: t * .08,
          height: t * .08 * max(.1, open),
        ),
        Paint()..color = Colors.white,
      );
      if (open > .4) {
        canvas.drawCircle(
          eye + Offset(_facing * t * .012, 0),
          t * .02,
          Paint()..color = const Color(0xFF2A2440),
        );
      }
    }
    canvas.drawLine(
      head.center + Offset(-w * .12 + _facing * w * .05, t * .07),
      head.center + Offset(w * .12 + _facing * w * .05, t * .07),
      stroke(2.5, const Color(0xFF2A2440).withValues(alpha: .7)),
    );
  }
}
