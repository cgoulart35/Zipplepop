import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import 'toy_state.dart';

class Icing extends StatefulWidget {
  const Icing({super.key});

  @override
  State<Icing> createState() => _IcingState();
}

class _Dollop {
  _Dollop(this.at, this.radius, this.color, this.turn);

  /// Where it sits on the cake, which turns.
  final Offset at;
  final Color color;
  final double turn;
  double radius;

  /// Springs up as it leaves the bag: 0 to 1.
  double puff = 0;
}

/// A cake on a turning stand. Hold still, and the icing makes its own ring.
class _IcingState extends ToyState<Icing> {
  static const _most = 620;

  final _icing = <_Dollop>[];
  final _bags = <int, ({Offset at, Color color})>{};
  final _last = <int, _Dollop>{};
  double _angle = 0;
  double _speed = 0;
  int _next = 0;
  int _cake = 0;

  /// The old cake sliding off and the next one on: 1 down to 0.
  double _swap = 0;

  Offset _center = Offset.zero;
  double _radius = 150;
  double _tip = 16;
  Rect _button = Rect.zero;

  @override
  String get semanticLabel =>
      'Hold a finger on the cake, and it turns while you ice it.';

  @override
  void layout() {
    final room = size.height - 70;
    final before = _radius;
    _radius = min(size.width, room) * .4;
    _center = Offset(size.width / 2, room / 2 + 4);
    _tip = _radius * .095;
    _button = Rect.fromCenter(
      center: Offset(size.width / 2, size.height - 38),
      width: 150,
      height: 46,
    );
    // Turning the phone keeps the decoration.
    final by = _radius / before;
    for (var i = 0; i < _icing.length; i++) {
      final old = _icing[i];
      _icing[i] = _Dollop(old.at * by, old.radius * by, old.color, old.turn)
        ..puff = old.puff;
    }
  }

  Offset _onCake(Offset at) {
    final from = at - _center;
    return Offset.fromDirection(from.direction - _angle, from.distance);
  }

  Color get _sponge => switch (_cake % 4) {
    0 => const Color(0xFFFFF3DC),
    1 => const Color(0xFF8A5A3B),
    2 => Color.lerp(look.color(0), Colors.white, .62)!,
    _ => Color.lerp(look.color(4), Colors.white, .62)!,
  };

  /// The next color that shows up on this cake.
  Color _nextColor() {
    final colors = [...look.palette, const Color(0xFFFFFCF5)];
    final under = _sponge.computeLuminance();
    for (var i = 0; i < colors.length; i++) {
      final color = colors[_next++ % colors.length];
      if ((color.computeLuminance() - under).abs() > .14) return color;
    }
    return look.color(0);
  }

  @override
  void down(int pointer, Offset at) {
    if (_swap > 0) return;
    if (_icing.isNotEmpty && _button.inflate(6).contains(at)) {
      _swap = 1;
      _bags.clear();
      feel.play(Sfx.thud, buzz: Buzz.heavy, volume: .7);
      return wake();
    }
    _bags[pointer] = (at: at, color: _nextColor());
    feel.play(Sfx.pop, buzz: Buzz.medium, pitch: .8, volume: .7);
    wake();
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    final bag = _bags[pointer];
    if (bag == null) return;
    _bags[pointer] = (at: at, color: bag.color);
    _pipe(pointer);
    wake();
  }

  @override
  void up(int pointer) {
    _bags.remove(pointer);
    _last.remove(pointer);
    wake();
  }

  /// Squeezes out icing wherever the cake has moved on under the tip.
  void _pipe(int pointer) {
    final bag = _bags[pointer]!;
    final to = _onCake(bag.at);
    if (to.distance > _radius - _tip * .6) {
      _last.remove(pointer);
      return;
    }
    final last = _last[pointer];
    if (last != null && (last.at - to).distance < _tip * 1.15) return;
    // Anything underneath is covered up.
    _icing.removeWhere((old) => (old.at - to).distance < _tip * .62);
    if (_icing.length >= _most) _icing.removeAt(0);
    final fresh = _Dollop(
      to,
      _tip * (.96 + random.nextDouble() * .1),
      bag.color,
      random.nextDouble() * pi,
    );
    _icing.add(fresh);
    _last[pointer] = fresh;
    feel.play(
      Sfx.rub,
      buzz: Buzz.tick,
      pitch: 1 + random.nextDouble() * .15,
      volume: .6,
    );
  }

  @override
  bool step(double dt) {
    var moving = false;
    final target = _bags.isEmpty ? 0.0 : (calm ? .55 : 1.05);
    _speed += (target - _speed) * (1 - exp(-3.2 * dt));
    if (_bags.isEmpty && _speed < .02) {
      _speed = 0;
    } else {
      _angle += _speed * dt;
      moving = true;
    }
    for (final pointer in _bags.keys.toList()) {
      _pipe(pointer);
      // In the very middle nothing turns, so it piles up instead.
      final last = _last[pointer];
      if (last != null && last.radius < _tip * 1.9) {
        last.radius += dt * _tip * .5;
      }
    }
    for (final dollop in _icing.reversed) {
      if (dollop.puff >= 1) continue;
      dollop.puff = min(1, dollop.puff + dt * 7);
      moving = true;
    }
    if (_swap > 0) {
      final before = _swap;
      _swap = max(0, _swap - dt * 1.9);
      if (before > .5 && _swap <= .5) {
        _icing.clear();
        _last.clear();
        _cake++;
      }
      if (_swap == 0) feel.play(Sfx.clack, buzz: Buzz.medium, pitch: .8);
      moving = true;
    }
    return moving;
  }

  @override
  void draw(Canvas canvas) {
    look.circle(canvas, _center, _radius * 1.2, look.color(4), lift: 9);
    canvas.drawCircle(
      _center,
      _radius * 1.13,
      stroke(3, look.on(look.color(4)).withValues(alpha: .25)),
    );
    canvas.save();
    if (_swap > 0) {
      final out = _swap > .5 ? (1 - _swap) * 2 : -_swap * 2;
      canvas.translate(out * out.abs() * (size.width / 2 + _radius * 1.5), 0);
    }
    final sponge = _sponge;
    canvas.drawCircle(
      _center.translate(0, _radius * .05),
      _radius,
      Paint()..color = Colors.black.withValues(alpha: .18),
    );
    look.circle(canvas, _center, _radius, sponge, lift: 4);
    canvas.drawCircle(
      _center,
      _radius * .965,
      stroke(_radius * .03, shade(sponge, .4).withValues(alpha: .7)),
    );
    canvas.translate(_center.dx, _center.dy);
    // Crumbs and sugar, so that the turning shows on a bare cake.
    canvas.save();
    canvas.rotate(_angle);
    final crumb = Paint()..color = shade(sponge, -.13);
    for (var i = 0; i < 44; i++) {
      canvas.drawCircle(
        Offset.fromDirection(i * 2.39996, _radius * .9 * sqrt((i + .5) / 44)),
        _radius * (i.isEven ? .011 : .017),
        crumb,
      );
    }
    canvas.restore();
    for (final dollop in _icing) {
      _drawDollop(canvas, dollop);
    }
    canvas.restore();
    for (final bag in _bags.values) {
      _drawBag(canvas, bag.at, bag.color);
    }
    if (_icing.isNotEmpty && _swap == 0) {
      look.button(canvas, _button, 'New cake', look.color(1));
    }
  }

  /// A star of icing, from above: a dark edge, ridges and a lit peak.
  void _drawDollop(Canvas canvas, _Dollop dollop) {
    final at = Offset.fromDirection(
      dollop.at.direction + _angle,
      dollop.at.distance,
    );
    final back = dollop.puff - 1;
    final r = dollop.radius * (1 + back * back * back * .75);
    final color = dollop.color;
    canvas.drawCircle(
      at.translate(0, r * .16),
      r,
      Paint()..color = shade(color, -.3),
    );
    canvas.drawCircle(at, r * .95, Paint()..color = color);
    final ridge = stroke(r * .13, shade(color, -.16));
    for (var i = 0; i < 3; i++) {
      final way = Offset.fromDirection(dollop.turn + _angle + i * pi / 3, r);
      canvas.drawLine(at - way * .74, at + way * .74, ridge);
    }
    canvas.drawCircle(
      at.translate(-r * .1, -r * .16),
      r * .34,
      Paint()..color = shade(color, .42),
    );
  }

  void _drawBag(Canvas canvas, Offset at, Color color) {
    // The bag leans away from the finger, so the icing stays in view.
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.rotate(.6);
    final s = _radius * .5;
    look.solid(
      canvas,
      Path()
        ..moveTo(-s * .09, -s * .22)
        ..quadraticBezierTo(-s * .36, -s * .85, -s * .26, -s * 1.15)
        ..quadraticBezierTo(0, -s * 1.3, s * .26, -s * 1.15)
        ..quadraticBezierTo(s * .36, -s * .85, s * .09, -s * .22)
        ..close(),
      Color.lerp(color, Colors.white, .5)!,
      lift: 6,
    );
    look.solid(
      canvas,
      Path()..addPolygon([
        Offset(-s * .1, -s * .24),
        Offset(s * .1, -s * .24),
        Offset(s * .035, -s * .02),
        Offset(-s * .035, -s * .02),
      ], true),
      const Color(0xFFB9C2CF),
      lift: 1,
    );
    canvas.restore();
  }
}
