import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import 'toy_state.dart';

class Kinetic extends StatefulWidget {
  const Kinetic({super.key});

  @override
  State<Kinetic> createState() => _KineticState();
}

class _Lump {
  _Lump(this.corners, this.color);

  List<Offset> corners;
  final int color;
  Offset drift = Offset.zero;

  /// How far it has slid, so that its layers move with it.
  Offset moved = Offset.zero;

  /// How squashed it is, from 0 to 1.
  double flat = 0;

  /// The stroke that made it, so that one stroke can't shred it.
  Object? cutBy;

  Offset get middle =>
      corners.fold(Offset.zero, (sum, c) => sum + c) /
      corners.length.toDouble();

  double get area {
    var sum = 0.0;
    for (var i = 0; i < corners.length; i++) {
      final a = corners[i], b = corners[(i + 1) % corners.length];
      sum += a.dx * b.dy - b.dx * a.dy;
    }
    return sum.abs() / 2;
  }

  bool contains(Offset at) => (Path()..addPolygon(corners, true)).contains(at);
}

class _Crumb {
  _Crumb(this.at, this.speed, this.color);

  Offset at;
  Offset speed;
  final int color;
}

enum _Mold { block, round, heart, star }

/// Clingy sand in colored layers: swipe to slice it, hold a lump to squash it,
/// and press it into a new shape with a mold.
class _KineticState extends ToyState<Kinetic> {
  static const _most = 70;
  static const _layers = [1, 2, 0, 5, 4];

  var _lumps = <_Lump>[];
  final _knives = <int, ({Object stroke, Offset from, Offset at})>{};
  final _pressed = <int, _Lump>{};
  Rect _block = Rect.zero;
  final _crumbs = <_Crumb>[];
  var _molds = <Rect>[];
  var _mold = _Mold.block;

  /// Runs from 1 to 0 as a mold lifts off.
  double _press = 0;
  double _smallest = 200;
  double _travel = 0;
  double _crunch = 0;
  bool _touched = false;

  @override
  String get semanticLabel =>
      'Swipe to slice it. Hold a lump to squash it. Tap a shape to mold it.';

  @override
  void layout() {
    final side = min(size.width * .74, size.height * .6);
    _block = Rect.fromCenter(
      center: size.center(const Offset(0, -24)),
      width: min(size.width * .74, side * 1.5),
      height: side,
    );
    _smallest = _block.width * _block.height * .003;
    final wide = min(64.0, size.width / 5);
    _molds = [
      for (final mold in _Mold.values)
        Rect.fromCenter(
          center: Offset(
            size.width / 2 + (mold.index - 1.5) * (wide + 8),
            size.height - 40,
          ),
          width: wide,
          height: 54,
        ),
    ];
    _fill();
  }

  /// The outline of [mold], filling [r].
  static List<Offset> _outline(_Mold mold, Rect r) {
    final half = r.shortestSide / 2;
    Offset around(int i, int count, double reach) =>
        r.center +
        Offset.fromDirection(-pi / 2 + i * 2 * pi / count, half * reach);
    switch (mold) {
      case _Mold.block:
        break;
      case _Mold.round:
        return [for (var i = 0; i < 30; i++) around(i, 30, 1.05)];
      case _Mold.star:
        return [
          for (var i = 0; i < 10; i++) around(i, 10, i.isEven ? 1.2 : .62),
        ];
      case _Mold.heart:
        return [
          for (var i = 0; i < 34; i++)
            () {
              final t = i * 2 * pi / 34;
              return r.center +
                  Offset(
                        16 * pow(sin(t), 3).toDouble(),
                        -13 * cos(t) +
                            5 * cos(2 * t) +
                            2 * cos(3 * t) +
                            cos(4 * t) -
                            2,
                      ) *
                      (half / 14.5);
            }(),
        ];
    }
    final c = r.shortestSide * .06;
    return [
      r.topLeft.translate(c, 0),
      r.topRight.translate(-c, 0),
      r.topRight.translate(0, c),
      r.bottomRight.translate(0, -c),
      r.bottomRight.translate(-c, 0),
      r.bottomLeft.translate(c, 0),
      r.bottomLeft.translate(0, -c),
      r.topLeft.translate(0, c),
    ];
  }

  void _fill() {
    _lumps = [_Lump(_outline(_mold, _block), 1)];
    _pressed.clear();
    _knives.clear();
    _crumbs.clear();
  }

  @override
  void down(int pointer, Offset at) {
    // The hint covers the molds until the first touch.
    if (_touched) {
      final mold = _molds.indexWhere((box) => box.inflate(4).contains(at));
      if (mold >= 0) {
        _mold = _Mold.values[mold];
        _fill();
        _press = 1;
        feel.play(Sfx.thud, buzz: Buzz.heavy);
        return wake();
      }
    }
    _touched = true;
    _knives[pointer] = (stroke: Object(), from: at, at: at);
    for (final lump in _lumps.reversed) {
      if (!lump.contains(at)) continue;
      _pressed[pointer] = lump;
      break;
    }
    feel.play(Sfx.grain, buzz: Buzz.light, pitch: .8);
    wake();
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    final knife = _knives[pointer];
    if (knife == null) return;
    _knives[pointer] = (stroke: knife.stroke, from: knife.from, at: at);
    if ((at - knife.from).distance < 14) return;
    _pressed.remove(pointer);
    _travel += delta.distance;
    if (_travel > 12 && _lumps.any((lump) => lump.contains(at))) {
      _travel = 0;
      feel.play(
        Sfx.grain,
        buzz: Buzz.light,
        pitch: .6 + random.nextDouble() * .25,
      );
    }
    var cut = false;
    for (final lump in [..._lumps]) {
      if (_lumps.length >= _most || lump.cutBy == knife.stroke) continue;
      if (_slice(lump, knife.from, at, knife.stroke)) cut = true;
    }
    if (cut) {
      feel.play(
        Sfx.thud,
        buzz: Buzz.medium,
        pitch: 1.3 + random.nextDouble() * .3,
        volume: .5,
      );
    }
    wake();
  }

  /// Cuts [lump] in two where the line [a]-[b] passes right through it.
  bool _slice(_Lump lump, Offset a, Offset b, Object stroke) {
    final corners = lump.corners;
    final line = b - a;
    double cross(Offset p, Offset q) => p.dx * q.dy - p.dy * q.dx;
    final crossings = <({double along, int edge, Offset at})>[];
    for (var i = 0; i < corners.length; i++) {
      final p = corners[i], q = corners[(i + 1) % corners.length];
      final from = cross(line, p - a), to = cross(line, q - a);
      if ((from >= 0) == (to >= 0)) continue;
      final at = p + (q - p) * (from / (from - to));
      final along =
          ((at - a).dx * line.dx + (at - a).dy * line.dy) /
          line.distanceSquared;
      crossings.add((along: along, edge: i, at: at));
    }
    // The line goes in, out, in, out. A star can be crossed more than once, so
    // cut the first part that the finger has gone all the way through.
    crossings.sort((x, y) => x.along.compareTo(y.along));
    for (var i = 0; i + 1 < crossings.length; i += 2) {
      var (enter, leave) = (crossings[i], crossings[i + 1]);
      if (enter.along < 0 || leave.along > 1) continue;
      if (enter.edge > leave.edge) (enter, leave) = (leave, enter);
      final pieces = [
        _Lump([
          enter.at,
          ...corners.sublist(enter.edge + 1, leave.edge + 1),
          leave.at,
        ], lump.color),
        _Lump([
          leave.at,
          ...corners.sublist(leave.edge + 1),
          ...corners.sublist(0, enter.edge + 1),
          enter.at,
        ], lump.color),
      ];
      if (pieces.any((piece) => piece.area < _smallest)) continue;
      _part(lump, pieces, line, a, stroke);
      _spill(enter.at, leave.at);
      return true;
    }
    return false;
  }

  /// Replaces [lump] with its [pieces], easing apart.
  void _part(
    _Lump lump,
    List<_Lump> pieces,
    Offset line,
    Offset a,
    Object stroke,
  ) {
    final apart =
        Offset(-line.dy, line.dx) / line.distance * _block.shortestSide * .32;
    for (final piece in pieces) {
      final middle = piece.middle - a;
      final side = (line.dx * middle.dy - line.dy * middle.dx).sign;
      piece
        ..drift = lump.drift + apart * side
        ..moved = lump.moved
        ..cutBy = stroke
        ..flat = lump.flat;
    }
    _lumps
      ..remove(lump)
      ..addAll(pieces);
  }

  /// Loose grains tumble out along a cut.
  void _spill(Offset from, Offset to) {
    final count = min(calm ? 5 : 14, 90 - _crumbs.length);
    for (var i = 0; i < count; i++) {
      _crumbs.add(
        _Crumb(
          Offset.lerp(from, to, random.nextDouble())!,
          Offset((random.nextDouble() - .5) * 170, -random.nextDouble() * 160),
          random.nextInt(_layers.length),
        ),
      );
    }
  }

  @override
  void up(int pointer) {
    _knives.remove(pointer);
    _pressed.remove(pointer);
    wake();
  }

  @override
  bool step(double dt) {
    var busy = false;
    for (final lump in _pressed.values.toSet()) {
      if (lump.flat >= 1) continue;
      busy = true;
      final more = min(1 - lump.flat, dt * 1.5);
      final middle = lump.middle;
      // Squashing makes it wider and shorter, so it keeps its bulk.
      final wide = 1 + more * .42;
      lump
        ..flat += more
        ..corners = [
          for (final corner in lump.corners)
            middle +
                Offset(
                  (corner - middle).dx * wide,
                  (corner - middle).dy / wide,
                ),
        ];
      _crunch += more;
      if (_crunch > .09) {
        _crunch = 0;
        feel.play(Sfx.grain, buzz: Buzz.medium, pitch: .9 - lump.flat * .4);
      }
      if (lump.flat >= 1) {
        feel.play(Sfx.thud, buzz: Buzz.heavy, pitch: .9, volume: .6);
      }
    }
    final room = Offset.zero & size;
    for (final lump in _lumps) {
      if (lump.drift == Offset.zero) continue;
      lump.drift *= exp(-6 * dt);
      if (lump.drift.distance < 3) {
        lump.drift = Offset.zero;
        continue;
      }
      busy = true;
      final next = lump.middle + lump.drift * dt;
      if (!room.deflate(20).contains(next)) {
        lump.drift = Offset.zero;
        continue;
      }
      lump
        ..corners = [for (final c in lump.corners) c + lump.drift * dt]
        ..moved += lump.drift * dt;
    }
    for (final crumb in _crumbs) {
      crumb
        ..speed += Offset(0, 1500 * dt)
        ..at += crumb.speed * dt;
    }
    _crumbs.removeWhere((crumb) => crumb.at.dy > size.height);
    _press = max(0, _press - dt * 5);
    return busy || _crumbs.isNotEmpty || _press > 0;
  }

  @override
  void draw(Canvas canvas) {
    final speck = Paint()..color = shade(look.color(1), -.3);
    final band = _block.height * 1.2 / _layers.length;
    canvas.save();
    if (_press > 0 && !calm) {
      final c = _block.center;
      canvas.translate(c.dx, c.dy);
      canvas.scale(1 + _press * .07);
      canvas.translate(-c.dx, -c.dy);
    }
    for (final lump in _lumps) {
      final path = Path()..addPolygon(lump.corners, true);
      look.solid(canvas, path, look.color(lump.color), lift: 5);
      final box = path.getBounds();
      canvas.save();
      canvas.clipPath(path);
      // Layers of colored sand, which slicing shows off.
      final top = _block.center.dy - band * _layers.length / 2 + lump.moved.dy;
      for (var i = 0; i < _layers.length; i++) {
        canvas.drawRect(
          Rect.fromLTRB(
            box.left,
            i == 0 ? box.top : top + band * i,
            box.right,
            i == _layers.length - 1 ? box.bottom : top + band * (i + 1),
          ),
          Paint()..color = look.color(_layers[i]).withValues(alpha: .62),
        );
      }
      // Grains, fixed to the screen so that slicing doesn't shuffle them.
      for (var y = (box.top ~/ 13) * 13.0; y < box.bottom; y += 13) {
        for (var x = (box.left ~/ 13) * 13.0; x < box.right; x += 13) {
          final jitter = sin(x * 12.9 + y * 78.2) * 5;
          canvas.drawRect(
            Rect.fromLTWH(x + jitter, y - jitter * .8, 2.2, 2.2),
            speck,
          );
        }
      }
      canvas.restore();
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeJoin = StrokeJoin.round
          ..color = shade(look.color(1), -.35).withValues(alpha: .55),
      );
    }
    canvas.restore();
    for (final crumb in _crumbs) {
      canvas.drawCircle(
        crumb.at,
        3,
        Paint()..color = look.color(_layers[crumb.color]),
      );
    }
    for (final knife in _knives.values) {
      if ((knife.at - knife.from).distance < 14) continue;
      canvas.drawLine(
        knife.from,
        knife.at,
        Paint()
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round
          ..color = look.ink.withValues(alpha: .3),
      );
    }
    if (!_touched) return;
    for (final mold in _Mold.values) {
      final box = _molds[mold.index];
      look.recess(canvas, pill(box, 16));
      look.solid(
        canvas,
        Path()..addPolygon(_outline(mold, box.deflate(13)), true),
        look.color(mold == _mold ? 2 : 4),
        lift: 2,
        light: true,
      );
    }
  }
}
