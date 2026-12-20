import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import 'toy_state.dart';

class Chopper extends StatefulWidget {
  const Chopper({super.key});

  @override
  State<Chopper> createState() => _ChopperState();
}

class _Slice {
  _Slice(this.u, this.v, this.radius, this.veg, this.speed, this.turn);

  /// Along and across the board.
  double u, v;
  final double radius;
  final int veg;
  Offset speed;
  double turn;

  /// Falls over from its edge (0) onto its face (1).
  double flat = 0;
}

/// A vegetable feeds itself under the knife: the player keeps the rhythm.
class _ChopperState extends ToyState<Chopper> {
  static const _counts = [17, 20, 11, 18, 14];

  final _slices = <_Slice>[];
  int _veg = 0;
  int _cut = 0;
  final _pressing = <int>{};

  /// The knife: 0 on the board, 1 raised. [_feed] is how far the vegetable
  /// still has to move up.
  double _knife = 1;
  double _feed = 0;
  double _wait = 0;

  /// The knife sweeping the board clean, from 0 to 1.
  double? _sweep;
  double _enter = 0;

  bool _tall = true;
  double _long = 800, _short = 400, _thick = 14, _radius = 50;

  @override
  String get semanticLabel => 'Tap to chop, slow or fast.';

  @override
  void layout() {
    _tall = size.height >= size.width;
    _long = size.longestSide;
    _short = size.shortestSide;
    _radius = min(_short * .17, _long * .1);
    _thick = _long * .4 / 18;
    _slices.clear();
    _cut = 0;
    _sweep = null;
  }

  /// The board runs along the screen's long side.
  Offset _at(double u, double v) =>
      _tall ? Offset(size.width - v, u) : Offset(u, v);

  Rect _box(double u0, double v0, double u1, double v1) =>
      Rect.fromPoints(_at(u0, v0), _at(u1, v1));

  double get _blade => _long * .42;
  double get _middle => _tall ? _short * .54 : _short * .46;
  int get _count => _counts[_veg % _counts.length];

  /// How thick vegetable [veg] is, [t] of the way along, as a share of the most.
  double _size(int veg, double t) => switch (veg % _counts.length) {
    // A carrot, from the tip.
    0 => (.42 + .5 * pow(t, .7)) * pow(1 - pow(t, 16), .5),
    // A cucumber.
    1 => .72 * pow(1 - pow((2 * t - 1).abs(), 7), .5),
    // A beetroot.
    2 => 1.06 * pow(1 - pow((2 * t - 1).abs(), 2.2), .5),
    // A yellow squash, with a neck.
    3 => pow(1 - pow((2 * t - 1).abs(), 5), .5) * (.55 + .4 * t * t),
    // An aubergine.
    _ => pow(1 - pow((2 * t - 1).abs(), 3.4), .5) * (.98 - .34 * t),
  }.toDouble().clamp(.16, 1.1);

  Color _skin(int veg) => look.color(const [1, 3, 0, 2, 5][veg % 5]);

  Color _inside(int veg) => switch (veg % 5) {
    0 => shade(_skin(veg), .22),
    2 => shade(_skin(veg), .3),
    _ => Color.lerp(_skin(veg), const Color(0xFFFFFBE6), .78)!,
  };

  @override
  void down(int pointer, Offset at) {
    _pressing.add(pointer);
    _knife = 0;
    if (_sweep != null || _cut >= _count || _enter > .4) {
      feel.play(Sfx.click, buzz: Buzz.light, pitch: .8);
      return wake();
    }
    final t = (_cut + .5) / _count;
    final radius = _radius * _size(_veg, t);
    final aside = random.nextDouble() * 2 - 1;
    _slices.add(
      _Slice(
        _blade + _thick * .5,
        _middle,
        radius,
        _veg,
        Offset(
          _long * (.55 + random.nextDouble() * 1.35),
          aside * _short * .95,
        ),
        random.nextDouble() * pi,
      ),
    );
    _cut++;
    _feed = min(_feed + 1, 2);
    final last = _cut == _count;
    feel.play(
      Sfx.clack,
      buzz: last ? Buzz.heavy : Buzz.medium,
      pitch: 1.25 - radius / _radius * .4 + random.nextDouble() * .1,
    );
    if (last) {
      _wait = .55;
      feel.play(Sfx.thud, buzz: Buzz.none, volume: .6);
    }
    wake();
  }

  @override
  void up(int pointer) {
    _pressing.remove(pointer);
    wake();
  }

  @override
  bool step(double dt) {
    var moving = false;
    if (_pressing.isEmpty && _knife < 1) {
      _knife = min(1, _knife + dt * 8);
      moving = true;
    }
    if (_feed > 0) {
      _feed = max(0, _feed - dt * 9);
      moving = true;
    }
    if (_enter > 0) {
      _enter = max(0, _enter - dt * 2.6);
      if (_enter == 0) feel.play(Sfx.thud, buzz: Buzz.light, volume: .5);
      moving = true;
    }
    for (final slice in _slices) {
      if (slice.flat == 1 && slice.speed == Offset.zero) continue;
      moving = true;
      slice.flat = min(1, slice.flat + dt * 5);
      slice
        ..u += slice.speed.dx * dt
        ..v += slice.speed.dy * dt
        ..turn += slice.speed.dy * dt * .01
        ..speed *= exp(-6 * dt);
      final edge = slice.radius + _short * .07;
      slice.v = slice.v.clamp(edge, _short - edge);
      slice.u = min(slice.u, _long - edge);
      if (slice.speed.distance < 6) slice.speed = Offset.zero;
    }
    if (_wait > 0) {
      _wait -= dt;
      if (_wait <= 0) _sweep = 0;
      moving = true;
    }
    if (_sweep case final sweep?) {
      final next = sweep + dt * 1.7;
      if ((next * 12).floor() != (sweep * 12).floor()) {
        feel.play(Sfx.scrape, buzz: Buzz.tick, pitch: .8 + next * .4);
      }
      _sweep = next;
      final blade = _blade + (_long * 1.2 - _blade) * next * next;
      for (final slice in _slices) {
        slice.u = max(slice.u, blade + slice.radius * .7);
      }
      if (next >= 1) {
        _sweep = null;
        _slices.clear();
        _cut = 0;
        _veg++;
        _enter = 1;
      }
      moving = true;
    }
    return moving;
  }

  @override
  void draw(Canvas canvas) {
    final wood = look.dark ? const Color(0xFF8A6242) : const Color(0xFFE8BF86);
    final gap = _short * .035;
    look.solid(
      canvas,
      pill(_box(gap, gap, _long - gap, _short - gap), _short * .08),
      wood,
      lift: 5,
      light: true,
    );
    // A juice groove around the edge.
    final rim = _short * .075;
    canvas.drawPath(
      pill(_box(rim, rim, _long - rim, _short - rim), _short * .055),
      stroke(4, shade(wood, -.13)),
    );
    for (final slice in _slices) {
      _drawSlice(canvas, slice);
    }
    _drawVegetable(canvas);
    _drawKnife(canvas);
  }

  void _drawVegetable(Canvas canvas) {
    final left = _count - _cut;
    if (left <= 0) return;
    final from = _blade + (_feed > 0 ? -_feed * _thick : 0);
    final away = _enter * _enter * _long * .6;
    final near = <Offset>[], far = <Offset>[];
    for (var i = 0; i <= 40; i++) {
      final along = i / 40 * left;
      final wide = _radius * _size(_veg, (_cut + along) / _count);
      final u = from - along * _thick - away;
      near.add(_at(u, _middle + wide));
      far.add(_at(u, _middle - wide));
    }
    final skin = _skin(_veg);
    final tail = from - left * _thick - away;
    // Leaves or a stalk at the far end.
    for (var i = -1; i <= 1; i++) {
      canvas.drawLine(
        _at(tail + 4, _middle + i * _radius * .16),
        _at(tail - _radius * .7, _middle + i * _radius * .42),
        stroke(_radius * .15, look.color(3)),
      );
    }
    final body = Path()..addPolygon([...near, ...far.reversed], true);
    look.solid(canvas, body, skin, lift: 7);
    canvas.save();
    canvas.clipPath(body);
    final mark = stroke(2.5, shade(skin, -.16));
    for (var i = 0; i < _count; i++) {
      if (i < _cut || (i * 7) % 3 == 1) continue;
      final u = from - (i - _cut + .5) * _thick - away;
      final wide = _radius * _size(_veg, i / _count);
      final v = _middle + wide * (((i * 37) % 17) / 17 * 1.5 - .75);
      // Cucumbers and squash have stripes along them, the rest little rings.
      _veg % 5 == 1 || _veg % 5 == 3
          ? canvas.drawLine(_at(u, v), _at(u - _thick * 2, v), mark)
          : canvas.drawLine(_at(u, v), _at(u, v + wide * .34), mark);
    }
    canvas.restore();
    // The freshly cut face, seen at a slant.
    final wide = _radius * _size(_veg, _cut / _count);
    look.solid(
      canvas,
      Path()..addOval(
        _box(from - away - 5, _middle - wide, from - away + 5, _middle + wide),
      ),
      _inside(_veg),
      lift: 0,
      light: true,
    );
  }

  void _drawSlice(Canvas canvas, _Slice slice) {
    final at = _at(slice.u, slice.v);
    final skin = _skin(slice.veg);
    final r = slice.radius;
    canvas.save();
    canvas.translate(at.dx, at.dy);
    final thin = .25 + .75 * slice.flat;
    _tall ? canvas.scale(1, thin) : canvas.scale(thin, 1);
    look.solid(canvas, disc(Offset.zero, r), skin, lift: 3, light: true);
    final inside = _inside(slice.veg);
    canvas.drawCircle(Offset.zero, r * .86, Paint()..color = inside);
    canvas.rotate(slice.turn);
    final darker = shade(Color.lerp(inside, skin, .45)!, -.06);
    switch (slice.veg % 5) {
      case 0: // A pale heart with rays.
        for (var i = 0; i < 9; i++) {
          final way = Offset.fromDirection(i * 2 * pi / 9);
          canvas.drawLine(way * r * .45, way * r * .74, stroke(1.6, darker));
        }
        canvas.drawCircle(
          Offset.zero,
          r * .36,
          Paint()..color = shade(inside, .35),
        );
      case 2: // Rings.
        for (final ring in const [.66, .44, .2]) {
          canvas.drawCircle(Offset.zero, r * ring, stroke(r * .07, darker));
        }
      case 4: // Scattered seeds.
        for (var i = 0; i < 14; i++) {
          canvas.drawCircle(
            Offset.fromDirection(i * 2.4, r * .16 * sqrt(i + .5)),
            max(1, r * .045),
            Paint()..color = const Color(0xFF9A7446),
          );
        }
      case _: // Three rows of seeds around the middle.
        for (var i = 0; i < 9; i++) {
          final way = i * 2 * pi / 9 + (i % 3) * .12;
          canvas.save();
          canvas.rotate(way);
          canvas.drawOval(
            Rect.fromCenter(
              center: Offset(r * .44, 0),
              width: r * .26,
              height: r * .1,
            ),
            Paint()..color = darker,
          );
          canvas.restore();
        }
    }
    canvas.restore();
  }

  void _drawKnife(Canvas canvas) {
    final sweep = _sweep;
    var u = _blade + 3;
    if (sweep != null) u += (_long * 1.2 - _blade) * sweep * sweep;
    final up = sweep == null ? _knife : .25;
    final raise = up * _short * .035;
    // The blade leans, so its face shows when it is up.
    final face = _radius * (.1 + .42 * up);
    final reach = _radius * 1.5;
    // The handle is nearest the player's right hand.
    final side = _tall ? -1.0 : 1.0;
    final steel = Path()
      ..addPolygon([
        _at(u - face, _middle - side * reach * .86),
        _at(u - face * .6, _middle - side * reach),
        _at(u + 3, _middle - side * reach),
        _at(u + 3, _middle + side * reach),
        _at(u - face, _middle + side * reach),
      ], true);
    final hand = pill(
      _box(
        u - face * .5 - _radius * .17,
        _middle + side * reach * .96,
        u - face * .5 + _radius * .17,
        _middle + side * (reach + _radius * 1.35),
      ),
    );
    canvas.drawPath(
      (Path.from(
        steel,
      )..addPath(hand, Offset.zero)).shift(Offset(raise * .8 + 2, raise + 3)),
      Paint()..color = Colors.black.withValues(alpha: .16),
    );
    canvas.save();
    canvas.translate(0, -raise * .5);
    look.solid(canvas, steel, const Color(0xFFC6CEDA), lift: 0);
    canvas.drawLine(
      _at(u + 1, _middle - side * reach * .97),
      _at(u + 1, _middle + side * reach * .97),
      stroke(3, Colors.white.withValues(alpha: .85)),
    );
    look.solid(canvas, hand, look.color(4), lift: 0);
    canvas.restore();
  }
}
