import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import 'toy_state.dart';

class MusicBox extends StatefulWidget {
  const MusicBox({super.key});

  @override
  State<MusicBox> createState() => _MusicBoxState();
}

/// Turn the crank and pins on the drum pluck out a lullaby, at your own speed.
class _MusicBoxState extends ToyState<MusicBox> {
  /// Semitones above the lowest tooth.
  static const _teeth = [0, 2, 4, 7, 9, 12, 14, 16];

  /// Our own tune. Each number is a tooth, or -1 for a rest.
  static const _tune = [
    2, -1, 4, 3, 2, -1, 0, -1, //
    1, -1, 2, 4, 3, -1, -1, -1,
    5, -1, 4, 3, 4, -1, 2, -1,
    1, 2, 1, -1, 0, -1, -1, -1,
    2, -1, 4, 5, 7, -1, 6, -1,
    5, -1, 4, 2, 3, -1, -1, -1,
    4, 5, 4, 3, 2, -1, 1, -1,
    3, 2, 1, -1, 0, -1, -1, -1,
  ];
  static const _stepsPerTurn = 8;

  /// Position in the tune, in steps. It never runs backward.
  double _at = 0;
  double _crank = -pi / 2;
  double _speed = 0;
  int? _pointer;
  Offset _last = Offset.zero;
  final _fling = Fling();
  final _ringing = List.filled(_teeth.length, 0.0);
  Rect _drum = Rect.zero;
  Offset _hub = Offset.zero;
  double _arm = 70;

  @override
  String get semanticLabel =>
      'Turn the crank round and round, as slowly as you like.';

  @override
  void layout() {
    final wide = size.width > size.height;
    if (wide) {
      _drum = Rect.fromLTWH(
        size.width * .06,
        size.height * .12,
        size.width * .5,
        size.height * .7,
      );
      _hub = Offset(size.width * .78, size.height * .48);
      _arm = min(size.width * .16, size.height * .32);
    } else {
      _drum = Rect.fromLTWH(
        size.width * .1,
        size.height * .07,
        size.width * .8,
        size.height * .4,
      );
      _hub = Offset(size.width / 2, size.height * .73);
      _arm = min(size.width * .3, size.height * .17);
    }
  }

  @override
  void down(int pointer, Offset at) {
    if (_pointer != null) return;
    _pointer = pointer;
    _last = at;
    _speed = 0;
    _fling.reset();
    feel.play(Sfx.click, buzz: Buzz.light, volume: .5);
    wake();
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    if (pointer != _pointer) return;
    if ((at - _hub).distance < _arm * .2) {
      _last = at;
      return;
    }
    final turned = wrapAngle((at - _hub).direction - (_last - _hub).direction)
        .clamp(-.6, .6);
    _last = at;
    _fling.add(turned, time);
    _turn(turned);
    wake();
  }

  @override
  void up(int pointer) {
    if (pointer != _pointer) return;
    _pointer = null;
    _speed = _fling.velocity.clamp(-9.0, 9.0);
    wake();
  }

  /// Either way round plays the tune forward.
  void _turn(double angle) {
    _crank += angle;
    final before = _at.floor();
    _at += angle.abs() / (2 * pi) * _stepsPerTurn;
    for (var step = before + 1; step <= _at.floor(); step++) {
      final tooth = _tune[step % _tune.length];
      if (tooth < 0) {
        feel.play(Sfx.tick, buzz: Buzz.tick, pitch: .6, volume: .3);
        continue;
      }
      _ringing[tooth] = 1;
      feel.play(
        Sfx.note,
        buzz: Buzz.medium,
        pitch: pow(2, (_teeth[tooth] - 7) / 12).toDouble(),
      );
    }
  }

  @override
  bool step(double dt) {
    if (_pointer == null && _speed != 0) {
      _turn(_speed * dt);
      _speed *= exp(-1.1 * dt);
      _speed -= _speed.sign * min(_speed.abs(), .5 * dt);
    }
    var ringing = false;
    for (var i = 0; i < _ringing.length; i++) {
      _ringing[i] *= exp(-settle(5) * dt);
      _ringing[i] < .03 ? _ringing[i] = 0 : ringing = true;
    }
    return _speed != 0 || ringing;
  }

  @override
  void draw(Canvas canvas) {
    final lanes = _teeth.length;
    look.solid(canvas, pill(_drum.inflate(14), 24), look.color(1));
    final comb = _drum.height * .3;
    final barrel = Rect.fromLTRB(
      _drum.left,
      _drum.top,
      _drum.right,
      _drum.bottom - comb,
    );
    canvas.save();
    canvas.clipPath(pill(_drum, 14));
    canvas.drawRect(_drum, Paint()..color = look.background[1]);
    final metal = look.color(2);
    canvas.drawRect(
      barrel,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            shade(metal, -.45),
            shade(metal, .3),
            metal,
            shade(metal, -.4),
          ],
          stops: const [0, .38, .6, 1],
        ).createShader(barrel),
    );
    final lane = _drum.width / lanes;
    final pin = min(lane * .2, barrel.height * .05);
    // Pins come over the top of the barrel and reach the comb on the beat.
    const shown = 12;
    for (var ahead = 0; ahead <= shown; ahead++) {
      final step = _at.floor() + ahead + 1;
      final tooth = _tune[step % _tune.length];
      if (tooth < 0) continue;
      final turn = (step - _at) / shown * pi;
      look.circle(
        canvas,
        Offset(
          barrel.left + (tooth + .5) * lane,
          barrel.center.dy + cos(turn) * barrel.height / 2,
        ),
        pin * (.55 + .45 * sin(turn).abs()),
        look.color(tooth.isEven ? 0 : 5),
        lift: 0,
        light: true,
      );
    }
    for (var i = 0; i < lanes; i++) {
      final shake = sin(_at * 40 + i) * _ringing[i] * 3;
      final x = barrel.left + (i + .5) * lane + shake;
      final tooth = Rect.fromLTRB(
        x - lane * .36,
        barrel.bottom + 3,
        x + lane * .36,
        // Longer teeth play lower notes.
        _drum.bottom - comb * (.1 + .5 * i / lanes),
      );
      look.solid(
        canvas,
        pill(tooth, lane * .16),
        Color.lerp(look.color(4), Colors.white, _ringing[i] * .55)!,
        lift: 0,
      );
    }
    canvas.restore();

    look.circle(canvas, _hub, _arm * .34, look.color(5));
    final knob = _hub + Offset.fromDirection(_crank, _arm);
    canvas.save();
    canvas.translate(_hub.dx, _hub.dy);
    canvas.rotate(_crank);
    look.solid(
      canvas,
      pill(Rect.fromLTRB(-_arm * .16, -_arm * .13, _arm * 1.1, _arm * .13)),
      look.color(4),
      lift: 0,
    );
    canvas.restore();
    look.circle(canvas, _hub, _arm * .14, look.color(2), lift: 2);
    look.circle(canvas, knob, _arm * .3, look.color(0));
  }
}
