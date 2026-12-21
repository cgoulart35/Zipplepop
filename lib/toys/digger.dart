import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import '../core/pile.dart';
import 'toy_state.dart';

class Digger extends StatefulWidget {
  const Digger({super.key});

  @override
  State<Digger> createState() => _DiggerState();
}

/// Two levers work the arm and the bucket: scoop dirt and fill the truck.
class _DiggerState extends ToyState<Digger> {
  static const _dirt = [
    Color(0xFF8B5E3C),
    Color(0xFF9C6B45),
    Color(0xFF7A5034),
  ];

  final _pile = Pile()..drag = .7;
  final _colorOf = <Bit, int>{};

  /// The levers, from 0 (down) to 1 (up), and where the arm has got to.
  final _lever = [.85, .6];
  final _arm = [.85, .6];
  final _grabbed = <int, int>{};
  final _notch = [0, 0];

  /// The truck drives off when full, and comes back empty.
  double _truck = 0;
  int _trip = 0;
  final _load = <Bit>[];
  double _scrape = 0;
  double _sinceWhir = 0;

  double _ground = 0;
  double _unit = 60;
  double _scene = 0;
  Offset _pivot = Offset.zero;
  Rect _pit = Rect.zero;
  Rect _bed = Rect.zero;
  final _slots = <Rect>[];

  @override
  String get semanticLabel =>
      'Use the two levers to dig, then tip the dirt into the truck.';

  @override
  void layout() {
    final tall = size.height >= size.width;
    _scene = tall ? size.width : size.width - 170;
    // Sideways, the arm needs room above it to reach over the truck.
    _unit = min(_scene / 6.7, size.height * (tall ? .13 : .17));
    _ground = tall ? size.height * .5 : size.height * .58;
    _pivot = Offset(4 + _unit * 1.2, _ground - _unit);
    _pit = Rect.fromLTRB(
      4 + _unit * 1.75,
      _ground,
      4 + _unit * 3.75,
      _ground + _unit * 1.5,
    );
    _bed = Rect.fromLTRB(
      _pit.right + _unit * .15,
      _ground - _unit * 1.25,
      _pit.right + _unit * 1.35,
      _ground - _unit * .55,
    );
    _slots.clear();
    if (tall) {
      final top = _pit.bottom + _unit * .5, bottom = size.height - 24;
      for (final x in [.3, .7]) {
        _slots.add(
          Rect.fromCenter(
            center: Offset(size.width * x, (top + bottom) / 2),
            width: 26,
            height: min(bottom - top, 260),
          ),
        );
      }
    } else {
      for (final x in [size.width - 120, size.width - 50]) {
        _slots.add(
          Rect.fromLTRB(x - 13, size.height * .14, x + 13, size.height * .86),
        );
      }
    }
    _pile.bits.clear();
    _colorOf.clear();
    _load.clear();
    final r = _unit * .085;
    // The pit starts half full, with the bucket lifted clear of it.
    _lever[0] = _arm[0] = .5;
    _lever[1] = _arm[1] = .6;
    final across = ((_pit.width - r) / (r * 2)).floor();
    for (var i = 0; i < 72; i++) {
      final row = i ~/ across, col = i % across;
      final bit = Bit(
        Offset(
          _pit.left + r * 1.1 + col * r * 2 + (row.isOdd ? r * .5 : 0),
          _pit.bottom - r - row * r * 1.8,
        ),
        r * (.85 + random.nextDouble() * .3),
      );
      _pile.bits.add(bit);
      _colorOf[bit] = i % 3;
    }
    for (var i = 0; i < 90; i++) {
      _pile.step(1 / 60, _contain);
    }
  }

  /// Which way the bucket's open side faces: down and out to tip, up to
  /// hold. It stays level as the arm lifts, so nothing spills on the way.
  double get _mouth => .9 - 2.65 * _arm[1];

  /// Where the bucket hangs. The arm lever lifts it out of the pit, then
  /// swings it over the truck. Down in the pit, the scoop lever also draws
  /// it in as it curls, like digging.
  Offset get _hinge {
    final dig = Offset(
      _pit.right - _unit * (.45 + 1.05 * _arm[1]),
      _ground + _unit * (.35 + .45 * _arm[1]),
    );
    final dump = Offset(_bed.center.dx + _unit * .25, _bed.top - _unit * .95);
    return Offset(
      dig.dx + (dump.dx - dig.dx) * _ease(.45, 1, _arm[0]),
      dig.dy + (dump.dy - dig.dy) * _ease(0, .6, _arm[0]),
    );
  }

  double _ease(double from, double to, double t) {
    final x = ((t - from) / (to - from)).clamp(0.0, 1.0);
    return x * x * (3 - 2 * x);
  }

  /// The boom's end, found from where the bucket hangs, with the elbow up.
  Offset get _elbow {
    final boom = _unit * 2, stick = _unit * 1.8;
    final to = _hinge - _pivot;
    final reach = to.distance.clamp(boom - stick + 1, boom + stick - 1);
    final bend = acos(
      ((boom * boom + reach * reach - stick * stick) / (2 * boom * reach))
          .clamp(-1.0, 1.0),
    );
    return _pivot + Offset.fromDirection(to.direction - bend, boom);
  }

  /// The bucket's outline: heel, back, bottom and teeth.
  List<Offset> get _bucket {
    final s = _unit * .9;
    final turn = _mouth + 1.03;
    final x = Offset.fromDirection(turn),
        y = Offset.fromDirection(turn + pi / 2);
    Offset at(double a, double b) => _hinge + x * (a * s) + y * (b * s);
    return [at(-.3, 0), at(-.45, .6), at(.1, .95), at(.62, .55)];
  }

  double get _truckShift => _truck * (_scene + _unit * 3);

  void _contain(Bit bit) {
    var at = bit.at;
    final r = bit.radius;
    at = Offset(at.dx.clamp(r, _scene - r), at.dy);
    final inPit = at.dx > _pit.left && at.dx < _pit.right;
    if (inPit && at.dy > _ground - r) {
      at = Offset(
        at.dx.clamp(_pit.left + r, _pit.right - r),
        min(at.dy, _pit.bottom - r),
      );
    } else {
      final bed = _bed.shift(Offset(_truckShift, 0));
      if (at.dx > bed.left - r &&
          at.dx < bed.right + r &&
          at.dy > bed.top - r) {
        // Inside the truck's bed, or bouncing off its sides.
        if (at.dx > bed.left && at.dx < bed.right) {
          at = Offset(
            at.dx.clamp(bed.left + r + 3, bed.right - r - 3),
            min(at.dy, bed.bottom - r),
          );
        } else {
          at = Offset(
            at.dx < bed.center.dx ? bed.left - r : bed.right + r,
            at.dy,
          );
        }
      }
      at = Offset(at.dx, min(at.dy, _ground - r));
    }
    // The bucket and the arm push dirt about.
    final bucket = _bucket;
    for (var i = 0; i + 1 < bucket.length; i++) {
      at = _push(at, r, bucket[i], bucket[i + 1], 4);
    }
    _scrape += (at - bit.at).distance;
    bit.at = at;
  }

  Offset _push(Offset p, double r, Offset a, Offset b, double thick) {
    final line = b - a;
    final t =
        (((p - a).dx * line.dx + (p - a).dy * line.dy) / line.distanceSquared)
            .clamp(0.0, 1.0);
    final q = a + line * t;
    final d = (p - q).distance;
    if (d >= r + thick || d < .01) return p;
    return q + (p - q) / d * (r + thick);
  }

  @override
  void down(int pointer, Offset at) {
    for (var i = 0; i < _slots.length; i++) {
      final knob = _knob(i);
      if ((at - knob).distance < 44 || _slots[i].inflate(20).contains(at)) {
        _grabbed[pointer] = i;
        feel.play(Sfx.click, buzz: Buzz.light, pitch: .8);
        return wake();
      }
    }
    feel.play(Sfx.grain, buzz: Buzz.light, volume: .3);
    wake();
  }

  Offset _knob(int i) {
    final slot = _slots[i];
    return Offset(
      slot.center.dx,
      slot.bottom - 20 - (slot.height - 40) * _lever[i],
    );
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    final i = _grabbed[pointer];
    if (i == null) return;
    _lever[i] = (_lever[i] - delta.dy / (_slots[i].height - 40)).clamp(
      0.0,
      1.0,
    );
    final notch = (_lever[i] * 10).round();
    if (notch != _notch[i]) {
      _notch[i] = notch;
      feel.play(Sfx.tick, buzz: Buzz.tick, volume: .35, pitch: .9);
    }
    wake();
  }

  @override
  void up(int pointer) => _grabbed.remove(pointer);

  @override
  bool step(double dt) {
    var moving = false;
    // The pile splits each frame itself, and judges rest by whole frames.
    const parts = 1;
    _scrape = 0;
    for (var part = 0; part < parts; part++) {
      final t = dt / parts;
      for (var i = 0; i < 2; i++) {
        final speed = i == 0 ? .55 : .9;
        final gap = _lever[i] - _arm[i];
        if (gap.abs() > .0005) {
          _arm[i] += gap.sign * min(gap.abs(), speed * t);
          moving = true;
        }
      }
      if (_pile.step(t, _contain, onHit: _hit)) moving = true;
    }
    if (moving &&
        (_lever[0] - _arm[0]).abs() + (_lever[1] - _arm[1]).abs() > .001) {
      _sinceWhir += dt;
      if (_sinceWhir > .14) {
        _sinceWhir = 0;
        feel.play(Sfx.rub, buzz: Buzz.none, volume: .22, pitch: .55);
      }
    }
    if (_scrape > _unit * .3) {
      feel.play(
        Sfx.grain,
        buzz: Buzz.tick,
        volume: min(.6, _scrape / (_unit * 3)),
      );
    }
    if (_drive(dt)) moving = true;
    return moving;
  }

  void _hit(Bit bit, double speed) {
    if (speed > 300 && bit.at.dy < _ground) {
      feel.play(
        Sfx.thud,
        buzz: Buzz.tick,
        volume: min(.5, speed / 1500),
        pitch: 1.3,
      );
    }
  }

  /// Counts the dirt in the truck, and sends it off once it's full.
  bool _drive(double dt) {
    if (_trip == 0) {
      final bed = _bed.inflate(2);
      final inside = _pile.bits
          .where((bit) => bed.contains(bit.at) && bit.velocity.distance < 20)
          .length;
      if (inside >= 14 && _grabbed.isEmpty) {
        _trip = 1;
        _load
          ..clear()
          ..addAll(_pile.bits.where((bit) => bed.contains(bit.at)));
        _pile.bits.removeWhere(_load.contains);
        feel.play(Sfx.note, buzz: Buzz.medium, pitch: 1.2, volume: .5);
        feel.play(Sfx.note, buzz: Buzz.none, pitch: 1.5, volume: .4);
      }
      return false;
    }
    final before = _truck;
    _truck = _trip == 1 ? min(1, _truck + dt * .7) : max(0, _truck - dt * .7);
    for (final bit in _load) {
      bit.at += Offset((_truck - before) * (_scene + _unit * 3), 0);
    }
    if (_trip == 1 && _truck >= 1) {
      _trip = 2;
      // The dirt goes back in the pit, so there's always more to dig.
      for (final bit in _load) {
        bit
          ..at = Offset(
            _pit.left +
                bit.radius +
                random.nextDouble() * (_pit.width - bit.radius * 2),
            -bit.radius - random.nextDouble() * 60,
          )
          ..velocity = Offset.zero;
        _pile.bits.add(bit);
      }
      _load.clear();
      feel.play(Sfx.grain, buzz: Buzz.light, volume: .4);
    } else if (_trip == 2 && _truck <= 0) {
      _trip = 0;
      feel.play(Sfx.clack, buzz: Buzz.light, pitch: .7);
    }
    return true;
  }

  @override
  void draw(Canvas canvas) {
    final earth = look.dark ? const Color(0xFF5B4330) : const Color(0xFFC79A6B);
    final sceneBox = Rect.fromLTRB(
      0,
      _ground,
      _scene,
      _pit.bottom + _unit * .35,
    );
    canvas.drawRect(sceneBox, Paint()..color = earth);
    canvas.drawRect(_pit, Paint()..color = shade(earth, -.3));
    canvas.drawLine(
      Offset(0, _ground),
      Offset(_scene, _ground),
      stroke(3, shade(earth, -.15)),
    );
    _drawTruck(canvas);
    // The digger goes behind the dirt, so a full bucket shows its load.
    _drawDigger(canvas);
    for (final bit in [..._pile.bits, ..._load]) {
      final color = _dirt[_colorOf[bit] ?? 0];
      canvas.drawCircle(
        bit.at,
        bit.radius * 1.08,
        Paint()..color = look.dark ? shade(color, .12) : color,
      );
    }
    for (var i = 0; i < _slots.length; i++) {
      final slot = _slots[i];
      look.recess(canvas, pill(slot, 13));
      final knob = _knob(i);
      canvas.drawLine(
        Offset(knob.dx, slot.bottom - 8),
        knob,
        stroke(8, const Color(0xFF59606B)),
      );
      look.circle(canvas, knob, 22, look.color(i == 0 ? 2 : 1), lift: 5);
      look.label(
        canvas,
        i == 0 ? 'Arm' : 'Scoop',
        Offset(slot.center.dx, slot.top - 14),
        14,
        color: look.ink,
      );
    }
  }

  void _drawTruck(Canvas canvas) {
    final shift = Offset(_truckShift, 0);
    final bed = _bed.shift(shift);
    final cab = Rect.fromLTRB(
      bed.right + 4,
      bed.top + _unit * .1,
      bed.right + _unit * .75,
      _ground - _unit * .3,
    ).shift(Offset.zero);
    look.solid(
      canvas,
      pill(
        Rect.fromLTRB(bed.left, bed.top, bed.right, bed.bottom + _unit * .12),
        6,
      ),
      look.color(0),
      lift: 4,
    );
    canvas.drawRect(
      bed.deflate(3).translate(0, -2),
      Paint()..color = shade(look.color(0), -.35),
    );
    look.solid(canvas, pill(cab, 8), look.color(4), lift: 4);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(
          cab.left + 6,
          cab.top + 6,
          cab.right - 6,
          cab.top + cab.height * .45,
        ),
        const Radius.circular(4),
      ),
      Paint()..color = Colors.white.withValues(alpha: .7),
    );
    for (final x in [
      bed.left + _unit * .3,
      bed.right - _unit * .2,
      cab.center.dx,
    ]) {
      look.circle(
        canvas,
        Offset(x, _ground - _unit * .22),
        _unit * .2,
        const Color(0xFF2F333A),
        lift: 2,
      );
    }
  }

  void _drawDigger(Canvas canvas) {
    final yellow = look.color(2);
    final body = Rect.fromLTRB(
      4,
      _ground - _unit * 1.35,
      4 + _unit * 1.35,
      _ground - _unit * .38,
    );
    final tracks = Rect.fromLTRB(
      body.left - _unit * .1,
      _ground - _unit * .42,
      body.right + _unit * .1,
      _ground,
    );
    look.solid(
      canvas,
      pill(tracks, tracks.height / 2),
      const Color(0xFF3A3F47),
      lift: 3,
    );
    for (var i = 0; i < 4; i++) {
      canvas.drawCircle(
        Offset(
          tracks.left +
              tracks.height / 2 +
              i * (tracks.width - tracks.height) / 3,
          tracks.center.dy,
        ),
        tracks.height * .28,
        Paint()..color = const Color(0xFF6B7280),
      );
    }
    look.solid(canvas, pill(body, _unit * .15), yellow, lift: 6);
    final window = Rect.fromLTRB(
      body.left + _unit * .15,
      body.top + _unit * .12,
      body.left + _unit * .75,
      body.top + _unit * .5,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(window, Radius.circular(_unit * .06)),
      Paint()..color = const Color(0xFFBFE3F5),
    );
    final arm = stroke(_unit * .22, shade(yellow, -.08));
    canvas.drawLine(_pivot, _elbow, arm);
    canvas.drawLine(_elbow, _hinge, stroke(_unit * .16, shade(yellow, -.08)));
    // A hydraulic ram along the boom.
    canvas.drawLine(
      Offset.lerp(_pivot, body.bottomRight, .5)!,
      Offset.lerp(_pivot, _elbow, .6)!,
      stroke(_unit * .07, const Color(0xFFD1D5DB)),
    );
    final bucket = _bucket;
    look.solid(
      canvas,
      Path()..addPolygon(bucket, true),
      const Color(0xFF59606B),
      lift: 3,
    );
    for (final joint in [_pivot, _elbow, _hinge]) {
      canvas.drawCircle(
        joint,
        _unit * .06,
        Paint()..color = const Color(0xFF2F333A),
      );
    }
  }
}
