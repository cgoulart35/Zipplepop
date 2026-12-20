import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import 'toy_state.dart';

class LightBeams extends StatefulWidget {
  const LightBeams({super.key});

  @override
  State<LightBeams> createState() => _LightBeamsState();
}

class _Gem {
  _Gem(this.at, this.color);

  /// Where it is, as a share of the screen.
  final Offset at;
  final Color color;

  /// Lights up when the beam crosses it, and stays lit: 0 to 1.
  double lit = 0;
  bool hit = false;
}

/// Turn the mirrors to steer the beam, and light every gem.
class _LightBeamsState extends ToyState<LightBeams> {
  static const _steps = 32;

  final _mirrors = <(Offset, double)>[];
  List<_Gem> _gems = [];
  final _turning = <int, ({int mirror, double from})>{};
  final _notch = <int>[];
  List<Offset> _beam = [];
  double _cheer = 0;
  int _round = 0;

  double _long = 60;
  double _gem = 14;

  @override
  String get semanticLabel =>
      'Turn the mirrors to bounce the light onto every gem.';

  @override
  void layout() {
    final tall = size.height >= size.width;
    final spots = tall
        ? const [
            Offset(.78, .14),
            Offset(.25, .36),
            Offset(.75, .58),
            Offset(.3, .82),
          ]
        : const [
            Offset(.4, .25),
            Offset(.62, .75),
            Offset(.85, .3),
            Offset(.2, .78),
          ];
    _long = size.shortestSide * .22;
    _gem = size.shortestSide * .038;
    if (_mirrors.length != 4) {
      for (var i = 0; i < 4; i++) {
        _mirrors.add((Offset.zero, pi / 4 + i * .9));
        _notch.add(0);
      }
    }
    for (var i = 0; i < 4; i++) {
      _mirrors[i] = (
        Offset(spots[i].dx * size.width, spots[i].dy * size.height),
        _mirrors[i].$2,
      );
    }
    // Nothing lights up until the player turns something.
    _trace(light: false);
    if (_gems.isEmpty) _place();
  }

  /// New gems, kept clear of the mirrors, each other, and the beam as it is.
  void _place() {
    final gems = <_Gem>[];
    final count = 5 + _round % 2;
    for (var tries = 0; gems.length < count && tries < 400; tries++) {
      final at = Offset(
        .08 + random.nextDouble() * .84,
        .08 + random.nextDouble() * .84,
      );
      if (gems.any((gem) => (gem.at - at).distance < .17)) continue;
      final spot = Offset(at.dx * size.width, at.dy * size.height);
      if (_mirrors.any((m) => (m.$1 - spot).distance < _long * .7)) continue;
      if (_nearBeam(spot) < _gem * 3) continue;
      gems.add(_Gem(at, look.color(gems.length + _round)));
    }
    _gems = gems;
  }

  Offset get _source => Offset(0, size.height * .07);
  Offset _gemAt(_Gem gem) =>
      Offset(gem.at.dx * size.width, gem.at.dy * size.height);

  /// Follows the light from the lamp round the mirrors, lighting gems.
  /// How close the beam comes to [spot].
  double _nearBeam(Offset spot) {
    var near = double.infinity;
    for (var i = 0; i + 1 < _beam.length; i++) {
      near = min(near, _toSegment(spot, _beam[i], _beam[i + 1]));
    }
    return near;
  }

  double _toSegment(Offset p, Offset a, Offset b) {
    final line = b - a;
    final long = line.distanceSquared;
    if (long < 1) return (p - a).distance;
    final t = (((p - a).dx * line.dx + (p - a).dy * line.dy) / long).clamp(
      0.0,
      1.0,
    );
    return (a + line * t - p).distance;
  }

  void _trace({bool light = true}) {
    var at = _source + const Offset(12, 0);
    var way = (_mirrors.first.$1 - at).direction;
    // The lamp always aims at the first mirror.
    var dir = Offset.fromDirection(way);
    final points = [at];
    int? last;
    for (var bounce = 0; bounce < 14; bounce++) {
      var nearest = double.infinity;
      int? hit;
      for (var i = 0; i < _mirrors.length; i++) {
        if (i == last) continue;
        final (center, angle) = _mirrors[i];
        final along = Offset.fromDirection(angle, _long / 2);
        final t = _cross(at, dir, center - along, center + along);
        if (t != null && t < nearest) {
          nearest = t;
          hit = i;
        }
      }
      final wall = _toWall(at, dir);
      if (hit == null || wall < nearest) {
        if (light) _light(at, at + dir * wall);
        points.add(at + dir * wall);
        break;
      }
      final end = at + dir * nearest;
      if (light) _light(at, end);
      points.add(end);
      final normal = Offset.fromDirection(_mirrors[hit].$2 + pi / 2);
      final dot = dir.dx * normal.dx + dir.dy * normal.dy;
      dir = dir - normal * (2 * dot);
      at = end;
      last = hit;
    }
    _beam = points;
  }

  /// How far along a ray from [at] going [dir] it meets the segment [a] to [b].
  double? _cross(Offset at, Offset dir, Offset a, Offset b) {
    final edge = b - a;
    final under = dir.dx * edge.dy - dir.dy * edge.dx;
    if (under.abs() < 1e-9) return null;
    final gap = a - at;
    final t = (gap.dx * edge.dy - gap.dy * edge.dx) / under;
    final u = (gap.dx * dir.dy - gap.dy * dir.dx) / under;
    if (t < .5 || u < 0 || u > 1) return null;
    return t;
  }

  double _toWall(Offset at, Offset dir) {
    var t = 1e6;
    if (dir.dx > 0) t = min(t, (size.width - at.dx) / dir.dx);
    if (dir.dx < 0) t = min(t, -at.dx / dir.dx);
    if (dir.dy > 0) t = min(t, (size.height - at.dy) / dir.dy);
    if (dir.dy < 0) t = min(t, -at.dy / dir.dy);
    return max(0, t);
  }

  void _light(Offset a, Offset b) {
    for (var i = 0; i < _gems.length; i++) {
      final gem = _gems[i];
      if (gem.hit) continue;
      final p = _gemAt(gem);
      final line = b - a;
      final long = line.distance;
      if (long < 1) continue;
      final t = (((p - a).dx * line.dx + (p - a).dy * line.dy) / (long * long))
          .clamp(0.0, 1.0);
      if ((a + line * t - p).distance > _gem * 1.2) continue;
      gem.hit = true;
      feel.play(Sfx.chime, buzz: Buzz.medium, pitch: 1 + i * .12, volume: .7);
      if (_gems.every((gem) => gem.hit)) {
        _cheer = 1.6;
        feel.play(Sfx.bowl, buzz: Buzz.heavy, volume: .6);
      }
    }
  }

  @override
  void down(int pointer, Offset at) {
    var best = 0;
    for (var i = 1; i < _mirrors.length; i++) {
      if ((_mirrors[i].$1 - at).distance < (_mirrors[best].$1 - at).distance) {
        best = i;
      }
    }
    final (center, angle) = _mirrors[best];
    _turning[pointer] = (mirror: best, from: (at - center).direction - angle);
    feel.play(Sfx.tick, buzz: Buzz.light);
    wake();
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    final turning = _turning[pointer];
    if (turning == null) return;
    final i = turning.mirror;
    final (center, _) = _mirrors[i];
    if ((at - center).distance < 8) return;
    final angle = (at - center).direction - turning.from;
    _mirrors[i] = (center, angle);
    final notch = (angle / (2 * pi) * _steps).round();
    if (notch != _notch[i]) {
      _notch[i] = notch;
      feel.play(Sfx.tick, buzz: Buzz.tick, volume: .45, pitch: 1.4);
    }
    _trace();
    wake();
  }

  @override
  void up(int pointer) => _turning.remove(pointer);

  @override
  bool step(double dt) {
    var moving = false;
    for (final gem in _gems) {
      if (gem.hit && gem.lit < 1) {
        gem.lit = min(1, gem.lit + dt * 4);
        moving = true;
      }
    }
    if (_cheer > 0) {
      _cheer -= dt;
      if (_cheer <= 0) {
        _cheer = 0;
        _round++;
        _place();
        feel.play(Sfx.pop, buzz: Buzz.light);
      }
      moving = true;
    }
    return moving;
  }

  @override
  void draw(Canvas canvas) {
    final beam = Path()..addPolygon(_beam, false);
    final glow = look.dark ? const Color(0xFFFFF0A8) : const Color(0xFFFFB13D);
    canvas.drawPath(beam, stroke(16, glow.withValues(alpha: .22)));
    canvas.drawPath(beam, stroke(7, glow.withValues(alpha: .5)));
    canvas.drawPath(beam, stroke(2.5, Colors.white));
    for (final gem in _gems) {
      final at = _gemAt(gem);
      final pop = _cheer > 0 ? 1 + .25 * sin(_cheer * 12).abs() : 1.0;
      if (gem.lit > 0) {
        canvas.drawCircle(
          at,
          _gem * 3 * pop,
          Paint()
            ..shader = RadialGradient(
              colors: [
                gem.color.withValues(alpha: .6 * gem.lit),
                gem.color.withValues(alpha: 0),
              ],
            ).createShader(Rect.fromCircle(center: at, radius: _gem * 3 * pop)),
        );
      }
      final r = _gem * pop;
      final shape = Path()
        ..addPolygon([
          at + Offset(0, -r * 1.2),
          at + Offset(r, -r * .2),
          at + Offset(0, r * 1.2),
          at + Offset(-r, -r * .2),
        ], true);
      look.solid(
        canvas,
        shape,
        Color.lerp(shade(gem.color, -.45), shade(gem.color, .2), gem.lit)!,
        lift: 3,
      );
    }
    // The lamp, shining in from the edge.
    look.solid(
      canvas,
      pill(Rect.fromLTWH(-20, _source.dy - 20, 44, 40), 12),
      look.color(1),
      lift: 4,
    );
    look.circle(
      canvas,
      _source.translate(18, 0),
      9,
      const Color(0xFFFFF6C8),
      lift: 0,
    );
    for (var i = 0; i < _mirrors.length; i++) {
      final (center, angle) = _mirrors[i];
      // A turntable under each mirror shows it can be turned.
      canvas.drawCircle(
        center,
        _long * .58,
        stroke(3, look.ink.withValues(alpha: .12)),
      );
      look.circle(canvas, center, _long * .16, look.color(4), lift: 2);
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(angle);
      final frame = Rect.fromCenter(
        center: Offset.zero,
        width: _long * 1.06,
        height: _long * .2,
      );
      look.solid(canvas, pill(frame, _long * .05), look.color(5), lift: 6);
      final glass = Rect.fromCenter(
        center: Offset.zero,
        width: _long * .94,
        height: _long * .09,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(glass, Radius.circular(_long * .03)),
        Paint()
          ..shader = const LinearGradient(
            colors: [Color(0xFFEFF4FA), Color(0xFFA9B6C8), Color(0xFFF7FAFF)],
          ).createShader(glass),
      );
      canvas.restore();
    }
  }
}
