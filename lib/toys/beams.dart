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

  /// Glows while the beam crosses it: 0 to 1.
  double lit = 0;
  bool hit = false;
}

/// Turn the mirrors so one beam bounces off them all and lights every gem.
/// Each round is made from a real answer, so it can always be solved.
class _LightBeamsState extends ToyState<LightBeams> {
  /// Mirrors turn in clicks, and a mirror looks the same half a turn round,
  /// so each has sixteen ways to face.
  static const _steps = 32;
  static const _step = 2 * pi / _steps;

  final _mirrors = <(Offset, double)>[];
  List<_Gem> _gems = [];
  final _turning = <int, ({int mirror, double from})>{};
  final _notch = <int>[];
  List<Offset> _beam = [];
  Set<int> _visited = {};

  /// How many mirrors this round's answer uses: all four, unless no such
  /// answer turned up.
  int _needs = 0;
  double _cheer = 0;
  int _round = 0;
  Size _placedFor = Size.zero;

  double _long = 60;
  double _gem = 14;

  @override
  String get semanticLabel =>
      'Turn the mirrors so the beam bounces off every one and lights every gem.';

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
        _mirrors.add((Offset.zero, 0));
        _notch.add(0);
      }
    }
    for (var i = 0; i < 4; i++) {
      _mirrors[i] = (
        Offset(spots[i].dx * size.width, spots[i].dy * size.height),
        _mirrors[i].$2,
      );
    }
    // A new shape of screen moves the mirrors, so it needs a new round.
    if (_placedFor != size) _place();
  }

  void _turn(int i, int notch) {
    _notch[i] = notch % _steps;
    _mirrors[i] = (_mirrors[i].$1, _notch[i] * _step);
  }

  /// A new round: find a way for the mirrors to face that sends the beam off
  /// all four, put the gems along that beam, then turn the mirrors away.
  void _place() {
    _placedFor = size;
    final count = 5 + _round % 2;
    var answer = [0, 0, 0, 0];
    var gems = <_Gem>[];
    var needs = 0;
    for (var attempt = 0; attempt < 30; attempt++) {
      if (needs == 4 && gems.length == count) break;
      final (tried, path, used) = _search();
      // The lamp always aims at the first mirror, so gems go after it.
      final found = _gemsAlong(path.skip(1).toList(), count);
      if (used > needs || used == needs && found.length > gems.length) {
        answer = tried;
        gems = found;
        needs = used;
      }
    }
    _gems = gems;
    _needs = max(1, needs);
    for (var i = 0; i < 4; i++) {
      _turn(i, answer[i]);
    }
    _update(quiet: true);
    assert(_solved, 'Every round must have an answer.');
    // Turn each mirror a few clicks away from its answer, so the round
    // doesn't start solved.
    for (var tries = 0; tries < 50; tries++) {
      for (var i = 0; i < 4; i++) {
        final away = 2 + random.nextInt(5);
        _turn(i, answer[i] + (random.nextBool() ? away : -away));
      }
      _update(quiet: true);
      if (!_solved) break;
    }
  }

  /// Tries ways for the mirrors to face until the beam bounces off all four.
  /// Returns the best found, its beam, and how many mirrors it reached.
  (List<int>, List<Offset>, int) _search() {
    var best = [0, 0, 0, 0];
    var path = <Offset>[];
    var used = 0;
    for (var tries = 0; tries < 4000 && used < 4; tries++) {
      final answer = [for (var i = 0; i < 4; i++) random.nextInt(_steps)];
      for (var i = 0; i < 4; i++) {
        _turn(i, answer[i]);
      }
      final reached = _follow().toSet().length;
      if (reached > used) {
        best = answer;
        used = reached;
        path = _beam;
      }
    }
    return (best, path, used);
  }

  /// Up to [count] gems along [path], clear of the lamp, the mirrors, the
  /// edges and each other.
  List<_Gem> _gemsAlong(List<Offset> path, int count) {
    if (path.length < 2) return [];
    var length = 0.0;
    for (var i = 0; i + 1 < path.length; i++) {
      length += (path[i + 1] - path[i]).distance;
    }
    final gems = <_Gem>[];
    for (var tries = 0; gems.length < count && tries < 600; tries++) {
      var along = random.nextDouble() * length;
      var spot = path.first;
      for (var i = 0; i + 1 < path.length; i++) {
        final piece = path[i + 1] - path[i];
        if (along <= piece.distance) {
          spot = path[i] + piece / max(1, piece.distance) * along;
          break;
        }
        along -= piece.distance;
      }
      final share = Offset(spot.dx / size.width, spot.dy / size.height);
      if (share.dx < .06 || share.dx > .94) continue;
      if (share.dy < .06 || share.dy > .94) continue;
      if ((spot - _source).distance < _long) continue;
      if (_mirrors.any((m) => (m.$1 - spot).distance < _long * .75)) continue;
      if (gems.any((gem) => (_gemAt(gem) - spot).distance < _gem * 5)) {
        continue;
      }
      gems.add(_Gem(share, look.color(gems.length + _round)));
    }
    return gems;
  }

  bool get _solved =>
      _gems.isNotEmpty &&
      _gems.every((gem) => gem.hit) &&
      _visited.length >= _needs;

  Offset get _source => Offset(0, size.height * .07);
  Offset _gemAt(_Gem gem) =>
      Offset(gem.at.dx * size.width, gem.at.dy * size.height);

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

  /// Follows the light from the lamp round the mirrors. Returns the mirrors
  /// it bounced off, in order.
  List<int> _follow() {
    var at = _source + const Offset(12, 0);
    // The lamp always aims at the first mirror.
    var dir = Offset.fromDirection((_mirrors.first.$1 - at).direction);
    final points = [at];
    final bounced = <int>[];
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
        points.add(at + dir * wall);
        break;
      }
      final end = at + dir * nearest;
      points.add(end);
      bounced.add(hit);
      final normal = Offset.fromDirection(_mirrors[hit].$2 + pi / 2);
      final dot = dir.dx * normal.dx + dir.dy * normal.dy;
      dir = dir - normal * (2 * dot);
      at = end;
      last = hit;
    }
    _beam = points;
    return bounced;
  }

  /// Traces the beam again, and lights the gems it crosses.
  void _update({bool quiet = false}) {
    _visited = _follow().toSet();
    for (var i = 0; i < _gems.length; i++) {
      final gem = _gems[i];
      // A gem already lit holds on a little longer, so it doesn't flicker.
      final near = _nearBeam(_gemAt(gem)) <= _gem * (gem.hit ? 1.5 : 1.2);
      if (near && !gem.hit && !quiet) {
        feel.play(Sfx.chime, buzz: Buzz.medium, pitch: 1 + i * .12, volume: .7);
      }
      gem.hit = near;
    }
    if (!quiet && _cheer == 0 && _solved) {
      _cheer = 1.6;
      feel.play(Sfx.fanfare, buzz: Buzz.heavy, volume: .8);
    }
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
    if (turning == null || _cheer > 0) return;
    final i = turning.mirror;
    final (center, _) = _mirrors[i];
    if ((at - center).distance < 8) return;
    final notch = (((at - center).direction - turning.from) / _step).round();
    if (notch % _steps == _notch[i]) return;
    _turn(i, notch);
    feel.play(Sfx.tick, buzz: Buzz.tick, volume: .45, pitch: 1.4);
    _update();
    wake();
  }

  @override
  void up(int pointer) => _turning.remove(pointer);

  @override
  bool step(double dt) {
    var moving = false;
    for (final gem in _gems) {
      final target = gem.hit ? 1.0 : 0.0;
      if (gem.lit != target) {
        gem.lit = gem.hit ? min(1, gem.lit + dt * 4) : max(0, gem.lit - dt * 3);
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
      // A turntable under each mirror shows it can be turned, and it glows
      // once the beam reaches it.
      if (_visited.contains(i)) {
        canvas.drawCircle(
          center,
          _long * .58,
          Paint()..color = glow.withValues(alpha: .16),
        );
      }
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
