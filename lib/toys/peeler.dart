import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import 'toy_state.dart';

class Peeler extends StatefulWidget {
  const Peeler({super.key});

  @override
  State<Peeler> createState() => _PeelerState();
}

/// Turn the fruit against a blade, and the peel comes off in one long curl.
class _PeelerState extends ToyState<Peeler> {
  static const _bands = 5;
  static const _flesh = Color(0xFFFFF1CF);

  int _kind = 0;
  double _turn = 0;
  double _speed = 0;

  /// How many times round the blade has been, up to [_bands].
  double _peeled = 0;
  double _sinceSound = 0;

  /// Slides the old fruit out and a new one in: 1 down to 0.
  double _swap = 0;
  int? _finger;
  final _fling = Fling();

  /// The hanging peel, from the blade down, with where each bit was before.
  final _peel = <Offset>[];
  final _was = <Offset>[];
  double _loose = 0;
  bool _dropped = false;
  double _still = 0;

  /// Which bits of peel are lying on the table, and stay put.
  final _lying = <bool>[];
  final _specks = <(double, double)>[];

  Offset _center = Offset.zero;
  double _half = 100;

  @override
  String get semanticLabel =>
      'Swipe across the fruit to peel it. Tap it when it is bare for another.';

  @override
  void initState() {
    super.initState();
    for (var i = 0; i < 34; i++) {
      _specks.add((
        random.nextDouble() * 2 * pi,
        .08 + random.nextDouble() * .84,
      ));
    }
  }

  @override
  void layout() {
    _center = Offset(size.width / 2, size.height * .44);
    _half = min(size.width * .34, size.height * .33);
    _peel.clear();
    _was.clear();
    _lying.clear();
  }

  double get _top => _center.dy - _half;

  /// How wide the fruit is [t] of the way down, from 0 to 1.
  double _width(double t) {
    final y = (2 * t - 1).abs().clamp(0.0, 1.0);
    return switch (_kind % 4) {
      // An apple: broad shoulders, narrow foot.
      0 => pow(1 - pow(y, 2.7), .52) * (1.06 - .16 * t),
      // An orange.
      1 => sqrt(1 - y * y),
      // A pear.
      2 => sqrt(1 - y * y) * (.5 + .56 / (1 + exp(-(t - .46) * 13))),
      // A plum.
      _ => sqrt(1 - y * y) * .86,
    }.toDouble();
  }

  Color get _skin => look.color(const [0, 1, 3, 5][_kind % 4]);

  double get _band => 2 * _half / _bands;

  /// The blade, on the right edge of the fruit.
  Offset get _blade {
    final down = ((_peeled - .5) / _bands).clamp(.03, .97);
    return Offset(_center.dx + _half * _width(down), _top + 2 * _half * down);
  }

  bool get _bare => _peeled >= _bands;

  @override
  void down(int pointer, Offset at) {
    if (_swap > 0) return;
    if (_bare) {
      _swap = 1;
      feel.play(Sfx.pop, buzz: Buzz.heavy);
      return wake();
    }
    _finger ??= pointer;
    _speed = 0;
    _fling.reset();
    feel.play(Sfx.tick, buzz: Buzz.light);
    wake();
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    if (pointer != _finger) return;
    final by = delta.dx / _half * 1.7;
    _fling.add(by, time);
    _spin(by);
    wake();
  }

  @override
  void up(int pointer) {
    if (pointer != _finger) return;
    _finger = null;
    _speed = _fling.velocity.clamp(-16.0, 16.0);
    wake();
  }

  void _spin(double by) {
    _turn += by;
    if (_bare || _swap > 0) return;
    final cut = min(by.abs() / (2 * pi), _bands - _peeled);
    _peeled += cut;
    final long = cut * 2 * pi * _half * max(.35, _width(_peeled / _bands));
    _loose += long;
    _sinceSound += long;
    while (_loose > 11) {
      _loose -= 11;
      _peel.insert(0, _blade);
      _lying.insert(0, false);
      // Leaves the blade moving down, as fast as it is being cut.
      _was.insert(0, _blade - Offset(2, 5 + random.nextDouble() * 3));
      if (_peel.length > 72) {
        _peel.removeLast();
        _was.removeLast();
        _lying.removeLast();
      }
    }
    if (_sinceSound > 24) {
      _sinceSound = 0;
      feel.play(
        Sfx.peel,
        buzz: Buzz.tick,
        pitch: .85 + _peeled / _bands * .5 + random.nextDouble() * .08,
        volume: .8,
      );
    }
    if (_bare) {
      _dropped = true;
      _lying.fillRange(0, _lying.length, false);
      feel.play(Sfx.pluck, buzz: Buzz.heavy, pitch: 1.1);
    }
  }

  @override
  bool step(double dt) {
    var moving = false;
    if (_finger == null && _speed.abs() > .05) {
      _speed *= exp(-settle(1.5) * dt);
      _spin(_speed * dt);
      moving = true;
    }
    if (_swap > 0) {
      final before = _swap;
      _swap = max(0, _swap - dt * 2.2);
      if (before > .5 && _swap <= .5) {
        _kind++;
        _peeled = 0;
        _turn = random.nextDouble() * 6;
        _peel.clear();
        _was.clear();
        _lying.clear();
        _dropped = false;
      }
      if (_swap == 0) feel.play(Sfx.thud, buzz: Buzz.medium, pitch: 1.2);
      moving = true;
    }
    return _hang(dt) || moving;
  }

  /// Lets the peel swing from the blade. Returns whether it still moves.
  bool _hang(double dt) {
    if (_peel.isEmpty || dt <= 0) return false;
    final floor = size.height - 14;
    final keep = exp(-settle(1.6) * dt);
    final start = [..._peel];
    for (var i = 0; i < _peel.length; i++) {
      final at = _peel[i];
      final step = (at - _was[i]) * keep;
      _was[i] = at;
      if (!_lying[i]) _peel[i] = at + step + Offset(0, 2200 * dt * dt);
    }
    for (var again = 0; again < 26; again++) {
      if (!_dropped) _peel[0] = _blade;
      for (var i = 1; i < _peel.length; i++) {
        final gap = _peel[i] - _peel[i - 1];
        final long = gap.distance;
        if (long < .01) continue;
        final fix = gap * ((long - 11) / long);
        final pinned = i == 1 && !_dropped || _lying[i - 1];
        if (pinned && _lying[i]) continue;
        if (pinned) {
          _peel[i] -= fix;
        } else if (_lying[i]) {
          _peel[i - 1] += fix;
        } else {
          _peel[i] -= fix * .5;
          _peel[i - 1] += fix * .5;
        }
      }
    }
    // It drapes down the side of the fruit instead of across its face.
    for (var i = 1; i < _peel.length; i++) {
      final t = (_peel[i].dy - _top) / (2 * _half);
      if (_dropped || _swap > 0 || t <= 0 || t >= 1) continue;
      final side = _center.dx + _half * _width(t) + _band * .25;
      if (_peel[i].dx < side) _peel[i] = Offset(side, _peel[i].dy);
    }
    for (var i = 0; i < _peel.length; i++) {
      // It piles up on the table in loops, then falls away when it is cut off.
      if (!_dropped && !_lying[i] && _peel[i].dy > floor) {
        _lying[i] = true;
        _peel[i] = Offset(_peel[i].dx, floor - (i % 5) * 1.5);
        _was[i] = _peel[i];
      }
    }
    if (_dropped && _peel.every((p) => p.dy > size.height + 60)) {
      _peel.clear();
      _was.clear();
      _lying.clear();
    }
    var moved = 0.0;
    for (var i = 0; i < min(start.length, _peel.length); i++) {
      moved += (_peel[i] - start[i]).distance;
    }
    // Once it barely stirs for half a second, it has come to rest.
    _still = moved > _peel.length * .12 ? 0 : _still + dt;
    if (_still < .5) return true;
    _was.setAll(0, _peel);
    return false;
  }

  Path _outline() {
    final right = <Offset>[], left = <Offset>[];
    for (var i = 0; i <= 44; i++) {
      final t = .5 - .5 * cos(i / 44 * pi);
      final y = _top + 2 * _half * t;
      right.add(Offset(_center.dx + _half * _width(t), y));
      left.add(Offset(_center.dx - _half * _width(t), y));
    }
    return Path()..addPolygon([...right, ...left.reversed], true);
  }

  @override
  void draw(Canvas canvas) {
    canvas.save();
    if (_swap > 0) {
      final out = _swap > .5 ? (1 - _swap) * 2 : -_swap * 2;
      canvas.translate(out * (size.width / 2 + _half * 1.6), 0);
    }
    final body = _outline();
    look.solid(canvas, body, _flesh, lift: 10);
    canvas.save();
    canvas.clipPath(body);
    // Faint lines in the flesh show it turning.
    for (var i = 0; i < 12; i++) {
      final angle = wrapAngle(_turn + i * pi / 6);
      if (angle.abs() > pi / 2) continue;
      final path = Path();
      for (var t = .04; t <= .97; t += .06) {
        final p = Offset(
          _center.dx + _half * _width(t) * sin(angle),
          _top + 2 * _half * t,
        );
        t < .05 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
      }
      canvas.drawPath(path, stroke(2, const Color(0x2E9A6A1E)));
    }
    if (!_bare) _drawSkin(canvas, body);
    canvas.restore();
    _drawStem(canvas);
    canvas.restore();
    _drawPeel(canvas);
    if (_swap == 0 && !_bare) _drawTool(canvas);
  }

  void _drawSkin(Canvas canvas, Path body) {
    // The last turn's cut slopes across the front, half a band in all.
    final edge = <Offset>[];
    for (var i = 0; i <= 16; i++) {
      final across = i / 8 - 1;
      final turns = (asin(across) + 1.5 * pi) / (2 * pi);
      final y = _peeled <= 0
          ? _top - 4
          : _top + (_peeled - turns).clamp(-1.0, 1.0 * _bands) * _band;
      edge.add(Offset(_center.dx + across * _half * 1.1, y));
    }
    final bottom = _center.dy + _half + 12;
    final covered = Path()
      ..addPolygon([
        ...edge,
        Offset(_center.dx + _half * 1.2, bottom),
        Offset(_center.dx - _half * 1.2, bottom),
      ], true);
    canvas.save();
    canvas.clipPath(covered);
    look.solid(canvas, body, _skin, lift: 0);
    final speck = Paint()..color = shade(_skin, .45).withValues(alpha: .75);
    for (final (around, t) in _specks) {
      final angle = wrapAngle(_turn + around);
      if (angle.abs() > pi / 2) continue;
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(
            _center.dx + _half * _width(t) * sin(angle),
            _top + 2 * _half * t,
          ),
          width: _half * .05 * cos(angle) + 1,
          height: _half * .05,
        ),
        speck,
      );
    }
    canvas.restore();
    if (_peeled > 0) {
      canvas.drawPath(
        Path()..addPolygon(edge, false),
        stroke(3, shade(_skin, -.3)),
      );
    }
  }

  void _drawStem(Canvas canvas) {
    final foot = Offset(
      _center.dx,
      _top + _half * (_kind % 4 == 0 ? .06 : .02),
    );
    final stem = Path()
      ..moveTo(foot.dx, foot.dy)
      ..quadraticBezierTo(
        foot.dx,
        foot.dy - _half * .18,
        foot.dx + _half * .1,
        foot.dy - _half * .28,
      );
    canvas.drawPath(stem, stroke(_half * .09, const Color(0xFF6B4A2B)));
    final from = foot.translate(_half * .04, -_half * .14);
    look.solid(
      canvas,
      Path()
        ..moveTo(from.dx, from.dy)
        ..quadraticBezierTo(
          from.dx + _half * .16,
          from.dy - _half * .3,
          from.dx + _half * .46,
          from.dy - _half * .16,
        )
        ..quadraticBezierTo(
          from.dx + _half * .26,
          from.dy + _half * .08,
          from.dx,
          from.dy,
        ),
      look.color(3),
      lift: 2,
    );
  }

  void _drawPeel(Canvas canvas) {
    final count = _peel.length;
    if (count < 3) return;
    // Counted from the far end, so the curl moves down as the peel grows.
    double twist(int i) => cos((count - i) * .3);
    final left = <Offset>[], right = <Offset>[];
    for (var i = 0; i < count; i++) {
      final way = _peel[min(i + 1, count - 1)] - _peel[max(i - 1, 0)];
      final long = max(.1, way.distance);
      final end = min(1.0, (count - i) / 5);
      final wide = _band * .42 * max(.1, twist(i).abs()) * end;
      final side = Offset(-way.dy, way.dx) / long * wide;
      left.add(_peel[i] + side);
      right.add(_peel[i] - side);
    }
    // Each half turn shows the skin or the inside, as one smooth piece.
    var from = 0;
    for (var i = 1; i < count; i++) {
      final turned = twist(i).sign != twist(i - 1).sign;
      if (!turned && i < count - 1) continue;
      final skin = twist(from + (i > from + 1 ? 1 : 0)) > 0;
      final color = skin ? _skin : shade(_flesh, -.05);
      final piece = Path()
        ..addPolygon([
          ...left.sublist(from, i + 1),
          ...right.sublist(from, i + 1).reversed,
        ], true);
      canvas.drawPath(piece, stroke(3, shade(_skin, -.3)));
      canvas.drawPath(piece, Paint()..color = color);
      final shine = (from + i) ~/ 2;
      canvas.drawLine(
        Offset.lerp(left[shine - (i - from) ~/ 5], _peel[shine], .5)!,
        Offset.lerp(left[shine + (i - from) ~/ 5], _peel[shine], .5)!,
        stroke(3, Colors.white.withValues(alpha: skin ? .35 : .6)),
      );
      from = i;
    }
  }

  void _drawTool(Canvas canvas) {
    final at = _blade;
    final reach = _half * .16;
    look.solid(
      canvas,
      pill(
        Rect.fromLTRB(
          at.dx + reach,
          at.dy - _half * .085,
          min(at.dx + reach + _half * 1.5, size.width * .97),
          at.dy + _half * .085,
        ),
      ),
      look.color(4),
      lift: 5,
    );
    canvas.drawPath(
      Path()
        ..moveTo(at.dx + reach * 1.2, at.dy)
        ..quadraticBezierTo(
          at.dx + reach,
          at.dy - _band * .5,
          at.dx - 1,
          at.dy - _band * .42,
        )
        ..moveTo(at.dx + reach * 1.2, at.dy)
        ..quadraticBezierTo(
          at.dx + reach,
          at.dy + _band * .5,
          at.dx - 1,
          at.dy + _band * .42,
        ),
      stroke(6, const Color(0xFF8D97A8)),
    );
    canvas.drawLine(
      at.translate(-1, -_band * .45),
      at.translate(-1, _band * .45),
      stroke(4.5, const Color(0xFFDDE3EC)),
    );
  }
}
