import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import '../core/pile.dart';
import '../core/shapes.dart';
import 'toy_state.dart';

class ClawMachine extends StatefulWidget {
  const ClawMachine({super.key});

  @override
  State<ClawMachine> createState() => _ClawMachineState();
}

enum _Claw { idle, down, grab, up, over, drop, back }

/// Steer the claw, drop it on a prize and carry it to the chute.
class _ClawMachineState extends ToyState<ClawMachine> {
  static const _faces = [
    Emblem.star,
    Emblem.heart,
    Emblem.paw,
    Emblem.moon,
    Emblem.flower,
    Emblem.crown,
  ];

  final _pile = Pile()..drag = .6;
  final _faceOf = <Bit, int>{};
  final _won = <Bit>[];

  _Claw _state = _Claw.idle;
  double _x = 0;
  double _aim = 0;
  double _drop = 0;
  double _shut = 0;
  Bit? _held;
  double _wait = 0;
  double _sinceTick = 0;
  final _fingers = <int, double>{};

  Rect _glass = Rect.zero;
  Rect _chute = Rect.zero;
  Rect _tray = Rect.zero;
  double _prize = 20;

  @override
  String get semanticLabel => 'Drag to move the claw, then tap to drop it.';

  @override
  void layout() {
    final tall = size.height >= size.width;
    final wide = tall
        ? size.width - 28
        : min(size.width * .62, size.height * 1.1);
    _glass = Rect.fromLTWH(
      (size.width - wide) / 2,
      16,
      wide,
      size.height * (tall ? .62 : .68),
    );
    _prize = _glass.shortestSide * (tall ? .075 : .085);
    _chute = Rect.fromLTWH(
      _glass.left + 8,
      _glass.bottom - _prize * 4.2,
      _prize * 3.2,
      _prize * 4.2,
    );
    _tray = Rect.fromLTWH(
      _chute.left,
      _glass.bottom + 30,
      _chute.width + _prize * 2,
      size.height - _glass.bottom - 46,
    );
    _x = _aim = _glass.center.dx;
    _pile.bits.clear();
    _faceOf.clear();
    _won.clear();
    _state = _Claw.idle;
    _held = null;
    final count = tall ? 11 : 10;
    for (var i = 0; i < count; i++) {
      final bit = Bit(
        Offset(
          _chute.right +
              _prize * 2 +
              random.nextDouble() * (_glass.right - _chute.right - _prize * 5),
          _glass.top + _prize * (2 + i * .7),
        ),
        _prize * (.9 + random.nextDouble() * .2),
      );
      _pile.bits.add(bit);
      _faceOf[bit] = i;
    }
    for (var i = 0; i < 120; i++) {
      _pile.step(1 / 60, _contain);
    }
  }

  double get _top => _glass.top + _prize * 1.4;
  double get _clawY => _top + (_glass.bottom - _prize * 1.6 - _top) * _drop;

  void _contain(Bit bit) {
    var at = bit.at;
    final r = bit.radius;
    // Only a prize the claw lets go of can get into the chute.
    if (!_won.contains(bit) && at.dx - r < _chute.right) {
      at = Offset(_chute.right + r, at.dy);
    }
    final inTray = at.dy > _glass.bottom + 4;
    if (inTray) {
      at = Offset(
        at.dx.clamp(_tray.left + r, _tray.right - r),
        min(at.dy, _tray.bottom - r),
      );
    } else {
      at = Offset(
        at.dx.clamp(_glass.left + r, _glass.right - r),
        max(at.dy, _glass.top + r),
      );
      final overChute = at.dx < _chute.right;
      if (!overChute) {
        at = Offset(at.dx, min(at.dy, _glass.bottom - r));
        // The glass wall around the chute keeps the pile out of it.
        if (at.dx - r < _chute.right && at.dy > _chute.top) {
          at = Offset(_chute.right + r, at.dy);
        }
      } else if (at.dy > _chute.top - r && at.dx + r > _chute.right) {
        at = Offset(_chute.right - r, at.dy);
      }
      if (overChute && at.dy > _glass.bottom - r) {
        // Falls on through to the tray below.
        at = Offset(at.dx.clamp(_chute.left + r, _chute.right - r), at.dy);
      }
    }
    bit.at = at;
  }

  @override
  void down(int pointer, Offset at) {
    _fingers[pointer] = 0;
    if (_tray.inflate(10).contains(at) && _won.isNotEmpty) {
      // Put the prizes back in the machine.
      for (final bit in _won) {
        bit
          ..at = Offset(
            _glass.right - _prize * 2 - random.nextDouble() * _prize * 3,
            _glass.top + _prize,
          )
          ..velocity = Offset(-60 - random.nextDouble() * 80, 0);
      }
      _won.clear();
      feel.play(Sfx.rub, buzz: Buzz.medium, pitch: 1.2);
    } else {
      feel.play(Sfx.tick, buzz: Buzz.light, volume: .5);
    }
    wake();
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    final moved = _fingers[pointer];
    if (moved == null) return;
    _fingers[pointer] = moved + delta.distance;
    if (_state != _Claw.idle) return;
    _aim = (_aim + delta.dx).clamp(
      _glass.left + _prize * 1.5,
      _glass.right - _prize * 1.5,
    );
    wake();
  }

  @override
  void up(int pointer) {
    final moved = _fingers.remove(pointer);
    if (moved != null && moved < 12 && _state == _Claw.idle) {
      _state = _Claw.down;
      feel.play(Sfx.zip, buzz: Buzz.medium, pitch: .7, volume: .5);
    }
    wake();
  }

  @override
  bool step(double dt) {
    var moving = _state != _Claw.idle;
    final before = _x;
    final speed = _glass.width * .7;
    final aim = switch (_state) {
      _Claw.over || _Claw.drop => _chute.center.dx,
      _Claw.back => _glass.center.dx,
      _ => _aim,
    };
    if ((aim - _x).abs() > .5) {
      _x += (aim - _x).sign * min((aim - _x).abs(), speed * dt);
      moving = true;
      _sinceTick += (_x - before).abs();
      if (_sinceTick > 14) {
        _sinceTick = 0;
        feel.play(Sfx.tick, buzz: Buzz.tick, volume: .22, pitch: 1.3);
      }
    } else if (_state == _Claw.idle) {
      _x = aim;
    }
    switch (_state) {
      case _Claw.idle:
        break;
      case _Claw.down:
        _drop = min(1, _drop + dt * 1.1);
        final tip = Offset(_x, _clawY + _prize * 1.1);
        final touching = _pile.bits.any(
          (bit) =>
              !_won.contains(bit) && (bit.at - tip).distance < bit.radius * 1.1,
        );
        if (_drop >= 1 || touching) {
          _state = _Claw.grab;
          feel.play(Sfx.clack, buzz: Buzz.medium, pitch: .9);
        }
      case _Claw.grab:
        _shut = min(1, _shut + dt * 3);
        if (_shut >= 1) {
          final tip = Offset(_x, _clawY + _prize * 1.1);
          Bit? nearest;
          for (final bit in _pile.bits) {
            if (_won.contains(bit)) continue;
            if ((bit.at - tip).distance < bit.radius * 1.7 &&
                (nearest == null ||
                    (bit.at - tip).distance < (nearest.at - tip).distance)) {
              nearest = bit;
            }
          }
          _held = nearest;
          if (nearest != null) {
            _pile.bits.remove(nearest);
            feel.play(Sfx.pop, buzz: Buzz.light, pitch: 1.2);
          }
          _state = _Claw.up;
          feel.play(Sfx.zip, buzz: Buzz.light, pitch: 1.1, volume: .4);
        }
      case _Claw.up:
        _drop = max(0, _drop - dt * .9);
        if (_drop == 0) _state = _held == null ? _Claw.back : _Claw.over;
      case _Claw.over:
        if ((_x - _chute.center.dx).abs() < .5) {
          _state = _Claw.drop;
          _wait = .3;
        }
      case _Claw.drop:
        _shut = max(0, _shut - dt * 3);
        if (_held case final prize? when _shut < .5) {
          prize.velocity = Offset.zero;
          _pile.bits.add(prize);
          _won.add(prize);
          _held = null;
          feel.play(Sfx.click, buzz: Buzz.light);
        }
        _wait -= dt;
        if (_wait <= 0 && _shut == 0) _state = _Claw.back;
      case _Claw.back:
        _shut = max(0, _shut - dt * 3);
        if ((_x - _glass.center.dx).abs() < .5 && _shut == 0) {
          _state = _Claw.idle;
          _aim = _x;
        }
    }
    if (_held case final prize?) prize.at = Offset(_x, _clawY + _prize * 1.3);
    final landed = <Bit>{};
    final falling = _pile.step(
      dt,
      _contain,
      onHit: (bit, speed) {
        if (bit.at.dy > _glass.bottom && _won.contains(bit)) landed.add(bit);
      },
    );
    // Anything that spills down the chute is won too.
    for (final bit in _pile.bits) {
      if (bit.at.dy > _glass.bottom && !_won.contains(bit)) _won.add(bit);
    }
    if (landed.isNotEmpty) {
      feel.play(Sfx.thud, buzz: Buzz.medium, pitch: 1.2, volume: .6);
      feel.play(Sfx.fanfare, buzz: Buzz.none, volume: .5);
    }
    return moving || falling;
  }

  @override
  void draw(Canvas canvas) {
    final cabinet = look.color(0);
    look.solid(canvas, pill(_glass.inflate(12), 20), cabinet, lift: 8);
    final bottom = Rect.fromLTRB(
      _glass.left - 12,
      _glass.bottom + 12,
      _glass.right + 12,
      size.height - 6,
    );
    look.solid(canvas, pill(bottom, 16), shade(cabinet, -.12), lift: 6);
    look.recess(canvas, pill(_tray, 12));
    canvas.drawRRect(
      RRect.fromRectAndRadius(_glass, const Radius.circular(10)),
      Paint()
        ..color = (look.dark
            ? const Color(0xFF1C2433)
            : const Color(0xFFEAF4FB)),
    );
    // The chute's glass wall, and the hole under it.
    canvas.drawRect(
      Rect.fromLTRB(_chute.left, _chute.top, _chute.right, _glass.bottom),
      Paint()..color = Colors.black.withValues(alpha: .08),
    );
    // A glass pane keeps the chute apart from the prizes.
    canvas.drawLine(
      Offset(_chute.right, _glass.top + _prize * 2.2),
      Offset(_chute.right, _glass.bottom),
      stroke(3, Colors.white.withValues(alpha: .7)),
    );
    for (final bit in _pile.bits) {
      _drawPrize(canvas, bit);
    }
    if (_held case final prize?) _drawPrize(canvas, prize);
    // The rail, the cable and the claw.
    canvas.drawLine(
      Offset(_glass.left, _top - _prize * .9),
      Offset(_glass.right, _top - _prize * .9),
      stroke(5, const Color(0xFF9AA3AF)),
    );
    final hook = Offset(_x, _clawY);
    canvas.drawLine(
      Offset(_x, _top - _prize * .9),
      hook,
      stroke(2, const Color(0xFF6B7280)),
    );
    look.solid(
      canvas,
      pill(
        Rect.fromCenter(center: hook, width: _prize * 1.2, height: _prize * .6),
        _prize * .2,
      ),
      const Color(0xFFB8C0CC),
      lift: 3,
    );
    final open = 1 - _shut;
    for (final side in [-1, 1]) {
      final hip = hook + Offset(side * _prize * .45, _prize * .2);
      final knee =
          hip +
          Offset.fromDirection(pi / 2 - side * (.35 + .5 * open), _prize * 1.1);
      final toe =
          knee +
          Offset.fromDirection(pi / 2 + side * (.9 - .3 * open), _prize * .7);
      canvas.drawPath(
        Path()
          ..moveTo(hip.dx, hip.dy)
          ..lineTo(knee.dx, knee.dy)
          ..lineTo(toe.dx, toe.dy),
        stroke(_prize * .22, const Color(0xFF8C96A3)),
      );
    }
    // Glass shine.
    canvas.drawLine(
      _glass.topLeft + Offset(_glass.width * .7, 10),
      _glass.topLeft + Offset(_glass.width * .55, _glass.height * .4),
      stroke(8, Colors.white.withValues(alpha: .18)),
    );
  }

  void _drawPrize(Canvas canvas, Bit bit) {
    final i = _faceOf[bit] ?? 0;
    final color = look.color(i);
    look.circle(canvas, bit.at, bit.radius, color, lift: 3);
    canvas.drawPath(
      _faces[i % _faces.length].at(bit.at, bit.radius * .55, bit.angle * .3),
      Paint()..color = Colors.white.withValues(alpha: .85),
    );
  }
}
