import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import '../core/shapes.dart';
import 'toy_state.dart';

class HolePunch extends StatefulWidget {
  const HolePunch({super.key});

  @override
  State<HolePunch> createState() => _HolePunchState();
}

class _Chad {
  _Chad(this.at, this.speed, this.kind, this.color, this.angle, this.spin);

  /// Where along the tray it is headed, from 0 to 1.
  double aim = 0;

  Offset at;
  Offset speed;
  final Emblem kind;
  final Color color;
  double angle;
  double spin;
  bool landed = false;
}

/// Crunch shapes out of a sheet, and they pile up in the tray.
class _HolePunchState extends ToyState<HolePunch> {
  static const _kinds = [
    Emblem.star,
    Emblem.heart,
    Emblem.flower,
    Emblem.moon,
    Emblem.drop,
  ];
  static const _most = 240;
  static const _column = 9.0;

  final _holes = <(Offset, Emblem, double)>[];
  final _chads = <_Chad>[];
  final _fingers = <int, Offset>{};
  final _squeeze = <int, double>{};

  /// How high the pile is in each column of the tray.
  List<double> _heap = [];
  int _kind = 0;
  int _sheet = 0;
  double _swap = 0;

  Rect _paper = Rect.zero;
  Rect _tray = Rect.zero;
  Rect _new = Rect.zero;
  final _picks = <Rect>[];
  double _radius = 20;

  @override
  String get semanticLabel =>
      'Punch shapes out of the paper. Tap the tray to toss the bits.';

  @override
  void layout() {
    final w = size.width, h = size.height;
    _picks.clear();
    if (h >= w) {
      final pick = min(52.0, (w - 40) / 7.6);
      final row = h - pick / 2 - 12;
      _tray = Rect.fromLTRB(16, h * .76, w - 16, row - pick / 2 - 14);
      _paper = Rect.fromLTRB(24, 16, w - 24, _tray.top - 22);
      final step = (w - 32 - pick * 1.9) / _kinds.length;
      for (var i = 0; i < _kinds.length; i++) {
        _picks.add(
          Rect.fromCenter(
            center: Offset(16 + step * (i + .5), row),
            width: pick,
            height: pick,
          ),
        );
      }
      _new = Rect.fromLTRB(
        w - 16 - pick * 1.75,
        row - pick * .44,
        w - 16,
        row + pick * .44,
      );
    } else {
      final left = w * .6;
      final wide = w - left - 20;
      final pick = min(50.0, wide / 5.8);
      _paper = Rect.fromLTRB(24, 14, left, h - 18);
      for (var i = 0; i < _kinds.length; i++) {
        _picks.add(
          Rect.fromCenter(
            center: Offset(left + 20 + wide * (i + .5) / 5, 18 + pick / 2),
            width: pick,
            height: pick,
          ),
        );
      }
      _new = Rect.fromCenter(
        center: Offset(left + 20 + wide / 2, 18 + pick * 1.75),
        width: 110,
        height: 44,
      );
      _tray = Rect.fromLTRB(left + 20, _new.bottom + 22, w - 16, h - 18);
    }
    _radius = (_paper.shortestSide * .062).clamp(15.0, 28.0);
    _holes.clear();
    _chads.clear();
    _heap = List.filled((_tray.width / _column).ceil() + 1, 0);
  }

  Color _color(int sheet) => look.color(const [4, 0, 2, 3, 5, 1][sheet % 6]);

  @override
  void down(int pointer, Offset at) {
    for (var i = 0; i < _picks.length; i++) {
      if (!_picks[i].inflate(5).contains(at)) continue;
      _kind = i;
      feel.play(Sfx.click, buzz: Buzz.medium, pitch: 1 + i * .06);
      return wake();
    }
    if (_new.inflate(6).contains(at) && _swap == 0) {
      if (_holes.isEmpty) {
        feel.play(Sfx.click, buzz: Buzz.light);
      } else {
        _swap = 1;
        _fingers.clear();
        feel.play(Sfx.zip, buzz: Buzz.heavy, pitch: .8);
      }
      return wake();
    }
    if (_tray.inflate(8).contains(at)) return _toss();
    if (_swap > 0) return;
    _fingers[pointer] = at;
    _punch(pointer, at);
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    final last = _fingers[pointer];
    if (last == null || (last - at).distance < _radius * 2.5) return;
    _fingers[pointer] = at;
    _punch(pointer, at);
  }

  @override
  void up(int pointer) {
    _fingers.remove(pointer);
    wake();
  }

  void _punch(int pointer, Offset at) {
    _squeeze[pointer] = 1;
    final kind = _kinds[_kind];
    if (!_paper.deflate(_radius * .6).contains(at)) {
      feel.play(Sfx.click, buzz: Buzz.light, pitch: .8);
      return wake();
    }
    final turn = (random.nextDouble() - .5) * .5;
    _holes.add((at, kind, turn));
    if (_holes.length > 260) _holes.removeAt(0);
    _chads.add(
      _Chad(
        at,
        Offset(random.nextDouble() * 80 - 40, 60),
        kind,
        shade(_color(_sheet), random.nextDouble() * .3),
        turn,
        random.nextDouble() * 12 - 6,
      ),
    );
    _aim(_chads.last);
    if (_chads.length > _most) _chads.removeAt(0);
    feel.play(
      Sfx.clack,
      buzz: Buzz.heavy,
      pitch: 1.1 + random.nextDouble() * .12,
    );
    feel.play(Sfx.rip, buzz: Buzz.none, volume: .35, pitch: 1.3);
    wake();
  }

  /// Bits fall into the tray below the paper, or beside it.
  void _aim(_Chad chad) {
    final under = (chad.at.dx - _tray.left) / _tray.width;
    chad.aim = under > 0 && under < 1
        ? (under + (random.nextDouble() - .5) * .3).clamp(0, 1)
        : random.nextDouble();
  }

  void _toss() {
    final any = _chads.any((chad) => chad.landed);
    for (final chad in _chads) {
      chad
        ..landed = false
        ..speed = Offset(
          (random.nextDouble() - .5) * size.width * .7,
          -size.height * (calm ? .5 : .8 + random.nextDouble() * .9),
        )
        ..spin = random.nextDouble() * 20 - 10
        ..aim = random.nextDouble();
    }
    _heap = List.filled(_heap.length, 0);
    feel.play(Sfx.shake, buzz: any ? Buzz.heavy : Buzz.light);
    wake();
  }

  @override
  bool step(double dt) {
    var moving = false;
    for (final pointer in _squeeze.keys.toList()) {
      final left = _squeeze[pointer]! - dt * 7;
      left <= 0 && !_fingers.containsKey(pointer)
          ? _squeeze.remove(pointer)
          : _squeeze[pointer] = max(0, left);
      if (left > 0) moving = true;
    }
    for (final chad in _chads) {
      if (chad.landed) continue;
      moving = true;
      chad.speed += Offset(0, size.height * 2 * dt);
      // Paper floats down.
      chad.speed *= exp(-1.6 * dt);
      chad.at += chad.speed * dt;
      chad.angle += chad.spin * dt;
      final wall = _radius * .95;
      if (chad.speed.dy > 0) {
        final x = _tray.left + wall + chad.aim * (_tray.width - wall * 2);
        chad.at += Offset((x - chad.at.dx) * min(1, dt * 7), 0);
      }
      final i = ((chad.at.dx - _tray.left) / _column).floor().clamp(
        0,
        _heap.length - 1,
      );
      final rest = _tray.bottom - _radius * .85 - _heap[i];
      if (chad.at.dy < rest || chad.speed.dy < 0) continue;
      chad
        ..landed = true
        ..at = Offset(
          chad.at.dx.clamp(_tray.left + wall, _tray.right - wall),
          rest,
        );
      // Spreads sideways, so the pile never becomes a tower.
      for (var n = -3; n <= 3; n++) {
        final c = i + n;
        if (c < 0 || c >= _heap.length) continue;
        _heap[c] = min(
          _tray.height - _radius * 1.8,
          _heap[c] + _radius * .09 * (4 - n.abs()) / 4,
        );
      }
      feel.play(Sfx.bead, buzz: Buzz.tick, volume: .25, pitch: 1.2);
    }
    if (_swap > 0) {
      final before = _swap;
      _swap = max(0, _swap - dt * 2.2);
      if (before > .5 && _swap <= .5) {
        _holes.clear();
        _sheet++;
      }
      if (_swap == 0) feel.play(Sfx.tick, buzz: Buzz.light);
      moving = true;
    }
    return moving;
  }

  @override
  void draw(Canvas canvas) {
    look.recess(canvas, pill(_tray, 16));
    _drawPaper(canvas);
    for (final chad in _chads) {
      canvas.drawPath(
        chad.kind.at(chad.at.translate(0, 2), _radius * .92, chad.angle),
        Paint()..color = Colors.black.withValues(alpha: .2),
      );
      canvas.drawPath(
        chad.kind.at(chad.at, _radius * .92, chad.angle),
        Paint()..color = chad.color,
      );
    }
    for (var i = 0; i < _picks.length; i++) {
      final box = _picks[i];
      final chosen = i == _kind;
      final color = look.color(chosen ? 3 : 4);
      look.circle(
        canvas,
        box.center,
        box.width * (chosen ? .52 : .45),
        color,
        lift: chosen ? 2 : 5,
      );
      canvas.drawPath(
        _kinds[i].at(box.center, box.width * .25),
        Paint()..color = look.on(color),
      );
    }
    look.button(canvas, _new, 'New', look.color(1));
    for (final MapEntry(key: pointer, value: at) in _fingers.entries) {
      _drawTool(canvas, at, _squeeze[pointer] ?? 0);
    }
  }

  void _drawPaper(Canvas canvas) {
    final away = _swap > .5
        ? Offset(0, -(1 - _swap) * 2 * (_paper.bottom + 40))
        : Offset(_swap * 2 * (size.width + 40), 0);
    final sheet = _paper.shift(away);
    final color = _color(_sheet);
    canvas.saveLayer(sheet.inflate(24), Paint());
    look.solid(canvas, pill(sheet, 10), color, lift: 5);
    final line = stroke(1.5, look.on(color).withValues(alpha: .16));
    for (var y = sheet.top + 42; y < sheet.bottom - 14; y += 30) {
      canvas.drawLine(
        Offset(sheet.left + 18, y),
        Offset(sheet.right - 18, y),
        line,
      );
    }
    final gone = Paint()..blendMode = BlendMode.clear;
    for (final (at, kind, turn) in _holes) {
      canvas.drawPath(kind.at(at + away, _radius, turn), gone);
    }
    canvas.restore();
  }

  /// Two jaws close around the paper.
  void _drawTool(Canvas canvas, Offset at, double squeeze) {
    final gap = _radius * (1.9 - .35 * squeeze);
    canvas.drawCircle(
      at,
      gap,
      stroke(_radius * .34, Colors.black.withValues(alpha: .2)),
    );
    canvas.drawCircle(
      at.translate(0, -2),
      gap,
      stroke(_radius * .34, look.color(5)),
    );
    canvas.drawCircle(
      at.translate(0, -2),
      gap,
      stroke(_radius * .09, Colors.white.withValues(alpha: .6)),
    );
  }
}
