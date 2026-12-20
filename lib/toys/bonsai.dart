import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import '../core/shapes.dart';
import 'toy_state.dart';

class Bonsai extends StatefulWidget {
  const Bonsai({super.key});

  @override
  State<Bonsai> createState() => _BonsaiState();
}

/// A point on the tree. Positions are shares of the tree's height, with the
/// foot of the trunk at the origin.
class _Bud {
  _Bud(this.at, this.parent, this.hue);

  final Offset at;
  final int parent;
  final double hue;

  /// Unfolds from 0 to 1.
  double age = 0;

  /// How many buds are above it, and how far the furthest tip is.
  int load = 1;
  int reach = 0;
}

class _Cutting {
  _Cutting(this.buds, this.speed, this.spin);

  final List<_Bud> buds;
  Offset moved = Offset.zero;
  Offset speed;
  double spin;
  double angle = 0;
}

/// Lead new growth with a finger, and snip off what you don't want.
class _BonsaiState extends ToyState<Bonsai> {
  static const _step = .042;
  static const _most = 300;
  static const _trunk = 4;

  List<_Bud> _buds = [];
  final _falling = <_Cutting>[];
  final _fingers = <int, ({Offset from, Offset at, double held})>{};
  double _due = 0;
  (Offset, double)? _scissors;
  Offset _foot = Offset.zero;
  double _tall = 400;

  @override
  String get semanticLabel =>
      'Hold to grow the tree toward your finger. Tap a branch to snip it, or '
      'the pot to start over.';

  @override
  void initState() {
    super.initState();
    _sprout();
  }

  @override
  void layout() {
    _foot = Offset(size.width / 2, size.height * .8);
    _tall = min(size.height * .72, size.width * 1.15);
  }

  void _sprout() {
    _buds = [];
    final side = random.nextBool() ? 1.0 : -1.0;
    // A trunk with a lazy S in it.
    for (var i = 0; i < 9; i++) {
      _buds.add(
        _Bud(
          Offset(side * sin(i * .62) * .062, -i * _step * .95),
          i - 1,
          random.nextDouble(),
        )..age = 1,
      );
    }
    for (final goal in [
      Offset(-side * .26, -.42),
      Offset(side * .34, -.5),
      Offset(side * .05, -.72),
      Offset(-side * .17, -.64),
    ]) {
      for (var i = 0; i < 16; i++) {
        _grow(goal);
      }
    }
    for (final bud in _buds) {
      bud.age = 1;
    }
    _weigh(_buds);
  }

  static void _weigh(List<_Bud> buds) {
    for (final bud in buds) {
      bud
        ..load = 1
        ..reach = 0;
    }
    for (var i = buds.length - 1; i > 0; i--) {
      final parent = buds[buds[i].parent];
      parent
        ..load += buds[i].load
        ..reach = max(parent.reach, buds[i].reach + 1);
    }
  }

  Offset _onTree(Offset at) => (at - _foot) / _tall;

  int _nearest(Offset at, {int from = 0}) {
    var best = from;
    for (var i = from; i < _buds.length; i++) {
      if ((_buds[i].at - at).distance < (_buds[best].at - at).distance) {
        best = i;
      }
    }
    return best;
  }

  /// Adds one bud nearer to [goal]. Returns false if there's no room for it.
  bool _grow(Offset goal) {
    if (_buds.length >= _most) return false;
    final near = _nearest(goal, from: _trunk);
    final from = _buds[near];
    final gap = goal - from.at;
    var way = gap.direction;
    if (gap.distance < _step) {
      // It's there already, so it fills out with twigs instead.
      way = random.nextDouble() * 2 * pi;
    } else {
      final before = from.at - _buds[max(0, from.parent)].at;
      final lead =
          Offset.fromDirection(way) +
          (before.distance == 0 ? Offset.zero : before / before.distance) * .45;
      way = lead.direction + (random.nextDouble() - .5) * .7;
    }
    final at = from.at + Offset.fromDirection(way, _step);
    if (at.dy > -.12) return false;
    var crowd = 0;
    for (final bud in _buds) {
      if ((bud.at - at).distance < _step * .62) crowd++;
    }
    if (crowd > 1) return false;
    _buds.add(_Bud(at, near, random.nextDouble()));
    return true;
  }

  @override
  void down(int pointer, Offset at) {
    if (at.dy > _foot.dy - 4 && (at.dx - _foot.dx).abs() < _tall * .34) {
      feel.play(Sfx.thud, buzz: Buzz.heavy);
      _snip(1);
      _sprout();
      for (final bud in _buds) {
        bud.age = bud.at.dy * 1.6;
      }
      return wake();
    }
    _fingers[pointer] = (from: at, at: at, held: 0);
    feel.play(Sfx.tick, buzz: Buzz.light);
    wake();
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    final finger = _fingers[pointer];
    if (finger == null) return;
    _fingers[pointer] = (from: finger.from, at: at, held: finger.held);
    wake();
  }

  @override
  void up(int pointer) {
    final finger = _fingers.remove(pointer);
    if (finger == null) return;
    if (finger.held < .24 && (finger.from - finger.at).distance < 16) {
      final at = _onTree(finger.at);
      final near = _nearest(at);
      if ((_buds[near].at - at).distance * _tall < 40) {
        _scissors = (finger.at, 1);
        if (near >= _trunk) {
          _snip(near);
        } else {
          feel.play(Sfx.clack, buzz: Buzz.medium, pitch: 1.2);
        }
      }
    }
    wake();
  }

  /// Cuts bud [at] off with everything that grows from it.
  void _snip(int at) {
    final gone = <int, int>{at: 0};
    final cut = [_Bud(_buds[at].at, -1, _buds[at].hue)..age = 1];
    final kept = <_Bud>[];
    final moved = <int, int>{};
    for (var i = 0; i < _buds.length; i++) {
      final bud = _buds[i];
      if (i == at) continue;
      final parent = gone[bud.parent];
      if (parent != null && i > at) {
        gone[i] = cut.length;
        cut.add(_Bud(bud.at, parent, bud.hue)..age = bud.age);
      } else {
        moved[i] = kept.length;
        kept.add(_Bud(bud.at, moved[bud.parent] ?? -1, bud.hue)..age = bud.age);
      }
    }
    _buds = kept;
    _weigh(_buds);
    _weigh(cut);
    final piece = _Cutting(
      cut,
      Offset((random.nextDouble() - .5) * .3, -.12),
      (random.nextDouble() - .5) * (calm ? .6 : 2.4),
    );
    _falling.add(piece);
    final big = cut.length > 12;
    feel.play(
      Sfx.clack,
      buzz: big ? Buzz.heavy : Buzz.medium,
      pitch: big ? 1.1 : 1.35,
    );
    feel.play(Sfx.rub, buzz: Buzz.none, volume: .6);
  }

  @override
  bool step(double dt) {
    var moving = _fingers.isNotEmpty;
    for (final pointer in _fingers.keys.toList()) {
      final finger = _fingers[pointer]!;
      _fingers[pointer] = (
        from: finger.from,
        at: finger.at,
        held: finger.held + dt,
      );
    }
    _due += dt;
    if (_due > .055) {
      _due = 0;
      var grew = false;
      for (final finger in _fingers.values) {
        if (finger.held < .22) continue;
        final goal = _onTree(finger.at);
        for (var tries = 0; tries < 5; tries++) {
          if (!_grow(goal)) continue;
          grew = true;
          break;
        }
      }
      if (grew) {
        _weigh(_buds);
        feel.play(
          Sfx.rub,
          buzz: Buzz.tick,
          volume: .5,
          pitch: 1.1 + random.nextDouble() * .4,
        );
      }
    }
    for (final bud in _buds) {
      if (bud.age >= 1) continue;
      bud.age = min(1, bud.age + dt * 3.4);
      moving = true;
    }
    for (var i = _falling.length - 1; i >= 0; i--) {
      final piece = _falling[i];
      piece
        ..speed += Offset(0, 2.1 * dt)
        ..moved += piece.speed * dt
        ..angle += piece.spin * dt;
      if (piece.moved.dy > 1.6) _falling.removeAt(i);
      moving = true;
    }
    if (_scissors case (final at, final left)?) {
      _scissors = left <= 0 ? null : (at, left - dt * 4);
      moving = true;
    }
    return moving;
  }

  @override
  void draw(Canvas canvas) {
    canvas.save();
    canvas.translate(_foot.dx, _foot.dy);
    _drawTree(canvas, _buds);
    _drawPot(canvas);
    for (final piece in _falling) {
      final pin = piece.buds.first.at * _tall;
      canvas.save();
      canvas.translate(
        pin.dx + piece.moved.dx * _tall,
        pin.dy + piece.moved.dy * _tall,
      );
      canvas.rotate(piece.angle);
      canvas.translate(-pin.dx, -pin.dy);
      _drawTree(canvas, piece.buds);
      canvas.restore();
    }
    canvas.restore();
    if (_scissors case (final at, final left)?) _drawScissors(canvas, at, left);
  }

  void _drawTree(Canvas canvas, List<_Bud> buds) {
    final bark = look.dark ? const Color(0xFFA47A58) : const Color(0xFF8A5E3C);
    double wide(_Bud bud) => _tall * .0085 * sqrt(bud.load.toDouble());
    for (final (extra, color) in [
      (_tall * .008, shade(bark, -.35)),
      (0.0, bark),
    ]) {
      for (final bud in buds) {
        if (bud.parent < 0 || bud.age <= 0) continue;
        final from = buds[bud.parent];
        final to = Offset.lerp(from.at, bud.at, bud.age)!;
        canvas.drawLine(
          from.at * _tall,
          to * _tall,
          stroke(wide(bud) + extra * 2 + 2, color),
        );
      }
    }
    final light = stroke(_tall * .006, shade(bark, .3));
    for (final bud in buds) {
      if (bud.parent < 0 || bud.load < 14) continue;
      final side = Offset(-wide(bud) * .22, 0);
      canvas.drawLine(
        buds[bud.parent].at * _tall + side,
        bud.at * _tall + side,
        light,
      );
    }
    // Leaves gather where the branches are young.
    final green = look.color(3);
    for (final pass in const [0, 1]) {
      for (final bud in buds) {
        if (bud.reach > 2 || bud.age <= 0 || bud.load > 9) continue;
        final r =
            _tall *
            (.052 - bud.reach * .007 + bud.hue * .012) *
            Curves.easeOutBack.transform(bud.age.clamp(0, 1));
        final at = bud.at * _tall;
        if (pass == 0) {
          canvas.drawCircle(
            at.translate(0, r * .24),
            r * 1.04,
            Paint()..color = shade(green, -.34),
          );
        } else {
          look.circle(
            canvas,
            at,
            r,
            shade(green, bud.hue * .3 - .1),
            lift: 0,
            light: true,
          );
        }
      }
    }
    for (final bud in buds) {
      if (bud.reach > 0 || bud.age < 1 || bud.hue < .62) continue;
      final at = bud.at * _tall;
      canvas.drawPath(
        Emblem.flower.at(at, _tall * .021, bud.hue * 20),
        Paint()..color = shade(look.color(0), .3),
      );
      canvas.drawCircle(at, _tall * .006, Paint()..color = look.color(2));
    }
  }

  void _drawPot(Canvas canvas) {
    final w = _tall * .27;
    final h = min(_tall * .17, size.height - _foot.dy - 12);
    look.solid(
      canvas,
      Path()..addPolygon([
        Offset(-w, 2),
        Offset(w, 2),
        Offset(w * .78, h),
        Offset(-w * .78, h),
      ], true),
      look.color(4),
      lift: 7,
    );
    look.solid(
      canvas,
      pill(Rect.fromLTRB(-w * 1.12, -h * .16, w * 1.12, h * .2), h * .12),
      look.color(4),
      lift: 3,
    );
    // Moss around the foot.
    look.solid(
      canvas,
      Path()
        ..moveTo(-w * .92, -h * .14)
        ..quadraticBezierTo(-w * .3, -h * .5, 0, -h * .34)
        ..quadraticBezierTo(w * .4, -h * .56, w * .92, -h * .14)
        ..close(),
      shade(look.color(3), -.22),
      lift: 0,
    );
  }

  void _drawScissors(Canvas canvas, Offset at, double left) {
    final open = .5 * (left * 2 - 1).abs();
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.rotate(-.6);
    for (final side in const [-1.0, 1.0]) {
      canvas.save();
      canvas.rotate(side * open);
      canvas.drawLine(
        const Offset(0, 0),
        const Offset(0, -44),
        stroke(8, const Color(0xFFAEB8C6)),
      );
      canvas.drawLine(
        const Offset(-1, -4),
        const Offset(-1, -40),
        stroke(2, Colors.white),
      );
      canvas.drawOval(
        Rect.fromCenter(center: Offset(-side * 13, 30), width: 24, height: 36),
        stroke(8, look.color(0)),
      );
      canvas.restore();
    }
    canvas.drawCircle(Offset.zero, 4, Paint()..color = const Color(0xFF6E7888));
    canvas.restore();
  }
}
