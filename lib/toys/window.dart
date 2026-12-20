import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import 'toy_state.dart';

class RainyWindow extends StatefulWidget {
  const RainyWindow({super.key});

  @override
  State<RainyWindow> createState() => _RainyWindowState();
}

class _Drop {
  _Drop(this.at, this.size);

  Offset at;
  double size;
  double speed = 0;
  double phase = 0;

  /// The clear streak it leaves while running down.
  _Wipe? streak;
}

/// A line wiped through the fog. It mists over again as it ages.
class _Wipe {
  _Wipe(Offset at, this.width) : points = [at];

  final List<Offset> points;
  final double width;
  double age = 0;
}

/// Wipe the fog off a window, and nudge raindrops until they run.
class _RainyWindowState extends ToyState<RainyWindow> {
  static const _mistAfter = 9.0;
  static const _mistFor = 5.0;
  static const _mostDrops = 75;

  final _drops = <_Drop>[];
  final _wipes = <_Wipe>[];
  final _fingers = <int, _Wipe>{};
  var _lights = <(Offset, double, int)>[];
  double _unit = 8;
  double _brush = 24;
  double _travel = 0;
  double _raining = 0;
  double _next = 0;

  @override
  String get semanticLabel =>
      'Wipe the fog away. Touch the drops to make them run.';

  @override
  void layout() {
    _unit = (size.shortestSide * .017).clamp(5.5, 11.0);
    _brush = (size.shortestSide * .065).clamp(20.0, 40.0);
    final seeded = Random(5);
    Offset anywhere([double from = 0]) => Offset(
      seeded.nextDouble() * size.width,
      size.height * (from + seeded.nextDouble() * (1 - from)),
    );
    _lights = [
      for (var i = 0; i < 26; i++)
        (
          anywhere(.25),
          size.shortestSide * (.05 + seeded.nextDouble() * .09),
          i,
        ),
    ];
    _wipes.clear();
    _fingers.clear();
    _drops
      ..clear()
      ..addAll([
        for (var i = 0; i < 45; i++)
          _Drop(anywhere(), _unit * (.4 + seeded.nextDouble() * .8)),
      ]);
  }

  @override
  void down(int pointer, Offset at) {
    final wipe = _Wipe(at, _brush);
    _fingers[pointer] = wipe;
    _wipes.add(wipe);
    if (_wipes.length > 40) _wipes.removeAt(0);
    _raining = 7;
    feel.play(Sfx.squeak, buzz: Buzz.light, volume: .6);
    _touchDrops(at);
    wake();
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    final wipe = _fingers[pointer];
    if (wipe == null || (wipe.points.last - at).distance < 5) return;
    wipe.points.add(at);
    if (wipe.points.length > 400) wipe.points.removeAt(0);
    wipe.age = 0;
    _raining = 7;
    _travel += delta.distance;
    if (_travel > 24) {
      _travel = 0;
      feel.play(
        Sfx.squeak,
        buzz: Buzz.light,
        pitch: .8 + random.nextDouble() * .35,
        volume: .55,
      );
    }
    _touchDrops(at);
    wake();
  }

  @override
  void up(int pointer) => _fingers.remove(pointer);

  void _touchDrops(Offset at) {
    for (final drop in _drops) {
      if (drop.speed > 0 || (drop.at - at).distance > _brush + drop.size) {
        continue;
      }
      drop.size = max(drop.size, _unit * 1.3);
      _run(drop);
    }
  }

  void _run(_Drop drop) {
    if (drop.speed > 0) return;
    drop
      ..speed = 30
      ..phase = random.nextDouble() * 2 * pi;
    feel.play(
      Sfx.bead,
      buzz: Buzz.medium,
      pitch: 1.3 - drop.size / _unit * .2,
      volume: .7,
    );
  }

  @override
  bool step(double dt) {
    _raining -= dt;
    _next -= dt;
    if (_raining > 0 && _next <= 0 && _drops.length < _mostDrops) {
      _next = .12 + random.nextDouble() * .2;
      _drops.add(
        _Drop(
          Offset(
            random.nextDouble() * size.width,
            random.nextDouble() * size.height * .9,
          ),
          _unit * (.35 + random.nextDouble() * .75),
        ),
      );
    }
    for (final wipe in _wipes) {
      wipe.age += dt;
    }
    _wipes.removeWhere((wipe) => wipe.age > _mistAfter + _mistFor);
    var running = false;
    final gone = <_Drop>{};
    for (final drop in _drops) {
      if (drop.speed <= 0) continue;
      running = true;
      drop.speed = min(drop.speed + 260 * dt, 120 + drop.size * 14);
      // Water wanders as it runs.
      drop.at += Offset(
        sin(drop.at.dy / 26 + drop.phase) * drop.speed * .22 * dt,
        drop.speed * dt,
      );
      var streak = drop.streak;
      if (streak == null) {
        streak = _Wipe(drop.at, drop.size * .8);
        drop.streak = streak;
        _wipes.add(streak);
      }
      streak.age = _mistAfter * .45;
      if ((streak.points.last - drop.at).distance > 6) {
        streak.points.add(drop.at);
      }
      for (final other in _drops) {
        if (other == drop || gone.contains(other)) continue;
        if ((other.at - drop.at).distance > (other.size + drop.size) * .9) {
          continue;
        }
        gone.add(other);
        // Two drops make one with the same amount of water.
        drop.size = min(
          _unit * 3,
          sqrt(drop.size * drop.size + other.size * other.size * .5),
        );
        feel.play(
          Sfx.bead,
          buzz: Buzz.tick,
          pitch: 1.2 - drop.size / _unit * .15,
          volume: .5,
        );
      }
      if (drop.at.dy > size.height + drop.size * 2) {
        gone.add(drop);
        feel.play(Sfx.splash, buzz: Buzz.light, pitch: 1.5, volume: .25);
      }
    }
    _drops.removeWhere(gone.contains);
    return running || _raining > 0 || _wipes.isNotEmpty;
  }

  @override
  void draw(Canvas canvas) {
    final room = Offset.zero & size;
    canvas.drawRect(
      room,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF1B2447), Color(0xFF3C3560), Color(0xFF59405F)],
        ).createShader(room),
    );
    // City lights, out of focus.
    for (final (at, radius, color) in _lights) {
      canvas.drawCircle(
        at,
        radius,
        Paint()..color = look.color(color).withValues(alpha: .55),
      );
      canvas.drawCircle(
        at,
        radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = shade(look.color(color), .4).withValues(alpha: .6),
      );
    }
    canvas.saveLayer(room, Paint());
    final fog = Color.lerp(look.background[1], const Color(0xFFC9D3E2), .5)!;
    canvas.drawRect(room, Paint()..color = fog.withValues(alpha: .86));
    for (final wipe in _wipes) {
      final left = 1 - ((wipe.age - _mistAfter) / _mistFor).clamp(0.0, 1.0);
      final first = wipe.points.first;
      canvas.drawPath(
        Path()
          ..moveTo(first.dx, first.dy)
          ..lineTo(first.dx + .1, first.dy)
          ..addPolygon(wipe.points, false),
        Paint()
          ..blendMode = BlendMode.dstOut
          ..style = PaintingStyle.stroke
          ..strokeWidth = wipe.width * 2
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = Colors.black.withValues(alpha: left),
      );
    }
    canvas.restore();
    for (final drop in _drops) {
      final r = drop.size;
      final tall = 1 + min(drop.speed / 400, .5);
      final shape = Rect.fromCenter(
        center: drop.at,
        width: r * 2,
        height: r * 2 * tall,
      );
      canvas.drawOval(
        shape,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0x99344060), Color(0x66FFFFFF), Color(0xE6FFFFFF)],
          ).createShader(shape),
      );
      canvas.drawCircle(
        drop.at.translate(-r * .3, -r * .4),
        r * .2,
        Paint()..color = Colors.white,
      );
    }
  }
}
