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

/// A block of clingy sand: swipe to slice it, hold a lump to squash it.
class _KineticState extends ToyState<Kinetic> {
  static const _most = 70;

  var _lumps = <_Lump>[];
  final _knives = <int, ({Object stroke, Offset from, Offset at})>{};
  final _pressed = <int, _Lump>{};
  Rect _block = Rect.zero;
  Rect _button = Rect.zero;
  double _smallest = 200;
  double _travel = 0;
  double _crunch = 0;
  bool _touched = false;

  @override
  String get semanticLabel =>
      'Swipe across to slice it. Hold a lump to squash it.';

  @override
  void layout() {
    final side = min(size.width * .74, size.height * .6);
    _block = Rect.fromCenter(
      center: size.center(const Offset(0, -24)),
      width: min(size.width * .74, side * 1.5),
      height: side,
    );
    _smallest = _block.width * _block.height * .003;
    _button = Rect.fromCenter(
      center: Offset(size.width / 2, size.height - 38),
      width: 130,
      height: 46,
    );
    _mold();
  }

  void _mold() {
    final r = _block;
    final c = r.shortestSide * .06;
    _lumps = [
      _Lump([
        r.topLeft.translate(c, 0),
        r.topRight.translate(-c, 0),
        r.topRight.translate(0, c),
        r.bottomRight.translate(0, -c),
        r.bottomRight.translate(-c, 0),
        r.bottomLeft.translate(c, 0),
        r.bottomLeft.translate(0, -c),
        r.topLeft.translate(0, c),
      ], 1),
    ];
    _pressed.clear();
    _knives.clear();
    _touched = false;
  }

  @override
  void down(int pointer, Offset at) {
    if (_touched && _button.inflate(6).contains(at)) {
      _mold();
      feel.play(Sfx.thud, buzz: Buzz.heavy);
      return wake();
    }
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
      _touched = true;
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
    final one = <Offset>[], two = <Offset>[];
    var crossings = 0;
    for (var i = 0; i < corners.length; i++) {
      final p = corners[i], q = corners[(i + 1) % corners.length];
      final from = cross(line, p - a), to = cross(line, q - a);
      (from >= 0 ? one : two).add(p);
      if ((from >= 0) == (to >= 0)) continue;
      final at = p + (q - p) * (from / (from - to));
      final along =
          ((at - a).dx * line.dx + (at - a).dy * line.dy) /
          line.distanceSquared;
      if (along < 0 || along > 1) return false;
      crossings++;
      one.add(at);
      two.add(at);
    }
    if (crossings != 2 || one.length < 3 || two.length < 3) return false;
    final pieces = [_Lump(one, lump.color), _Lump(two, lump.color)];
    if (pieces.any((piece) => piece.area < _smallest)) return false;
    final apart =
        Offset(-line.dy, line.dx) / line.distance * _block.shortestSide * .32;
    pieces[0].drift = lump.drift + apart;
    pieces[1].drift = lump.drift - apart;
    for (final piece in pieces) {
      piece
        ..cutBy = stroke
        ..flat = lump.flat;
    }
    _lumps
      ..remove(lump)
      ..addAll(pieces);
    return true;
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
      busy = _touched = true;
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
      lump.corners = [for (final c in lump.corners) c + lump.drift * dt];
    }
    return busy;
  }

  @override
  void draw(Canvas canvas) {
    final speck = Paint()..color = shade(look.color(1), -.3);
    for (final lump in _lumps) {
      final path = Path()..addPolygon(lump.corners, true);
      look.solid(canvas, path, look.color(lump.color), lift: 5);
      // Grains, fixed to the screen so that slicing doesn't shuffle them.
      final box = path.getBounds();
      canvas.save();
      canvas.clipPath(path);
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
    if (_touched) {
      look.solid(canvas, pill(_button), look.color(4), lift: 4);
      look.label(
        canvas,
        'Again',
        _button.center,
        19,
        color: look.on(look.color(4)),
      );
    }
  }
}
