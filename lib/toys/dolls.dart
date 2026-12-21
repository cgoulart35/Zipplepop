import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import '../core/shapes.dart';
import 'toy_state.dart';

class NestingDolls extends StatefulWidget {
  const NestingDolls({super.key});

  @override
  State<NestingDolls> createState() => _NestingDollsState();
}

class _Doll {
  _Doll(this.size);

  final double size;
  Offset at = Offset.zero;
  double open = 0;
  double wiggle = 0;

  /// Hopping out of, or back into, a bigger doll: 0 to 1, or null.
  double? hop;
  Offset hopFrom = Offset.zero;
  bool hidden = true;
}

/// Open each doll to find a smaller one inside, then tuck them all away.
class _NestingDollsState extends ToyState<NestingDolls> {
  static const _count = 5;

  final _dolls = <_Doll>[];
  int _out = 1;

  /// Steps still to play, one doll at a time: opening or putting away.
  final _queue = <void Function()>[];
  double _busy = 0;
  bool _packing = false;

  double _floor = 0;

  @override
  String get semanticLabel =>
      'Tap the doll to open it. When all are out, tap to tuck them away.';

  @override
  void layout() {
    _floor = size.height * .7;
    final big = min(size.height * .42, size.width / 2.3);
    if (_dolls.isEmpty) {
      for (var i = 0; i < _count; i++) {
        _dolls.add(_Doll(big * pow(.78, i).toDouble()));
      }
      _dolls.first.hidden = false;
    } else {
      for (var i = 0; i < _count; i++) {
        final old = _dolls[i];
        _dolls[i] = _Doll(big * pow(.78, i).toDouble())..hidden = old.hidden;
      }
    }
    for (var i = 0; i < _count; i++) {
      _dolls[i].at = _home(i, _out);
    }
  }

  double _wide(int i) => _dolls[i].size * .62;

  /// Where doll [i] stands when [out] of them are out, in a row.
  Offset _home(int i, int out) {
    if (i >= out) return _home(out - 1, out);
    var total = 0.0;
    for (var k = 0; k < out; k++) {
      total += _wide(k) + 10;
    }
    var x = size.width / 2 - total / 2;
    for (var k = 0; k < i; k++) {
      x += _wide(k) + 10;
    }
    return Offset(x + _wide(i) / 2 + 5, _floor);
  }

  _Doll? _hit(Offset at) {
    for (var i = _count - 1; i >= 0; i--) {
      final doll = _dolls[i];
      if (doll.hidden) continue;
      final box = Rect.fromLTRB(
        doll.at.dx - _wide(i) / 2,
        doll.at.dy - doll.size,
        doll.at.dx + _wide(i) / 2,
        doll.at.dy,
      );
      if (box.inflate(8).contains(at)) return doll;
    }
    return null;
  }

  @override
  void down(int pointer, Offset at) {
    final doll = _hit(at);
    if (_busy > 0 || _queue.isNotEmpty || doll == null) {
      doll?.wiggle = 1;
      feel.play(Sfx.tick, buzz: Buzz.light, volume: .5);
      return wake();
    }
    if (_out == _count) {
      _pack();
    } else if (doll == _dolls[_out - 1]) {
      _openNext();
    } else {
      doll.wiggle = 1;
      feel.play(Sfx.clack, buzz: Buzz.light, pitch: 1.4, volume: .4);
    }
    wake();
  }

  void _openNext() {
    final outer = _dolls[_out - 1], inner = _dolls[_out];
    _queue
      ..add(() {
        outer.open = .01;
        feel.play(Sfx.pop, buzz: Buzz.medium, pitch: 1.1 - _out * .04);
        feel.play(Sfx.rub, buzz: Buzz.none, pitch: .8, volume: .3);
      })
      ..add(() {
        inner
          ..hidden = false
          ..hopFrom = outer.at
          ..at = outer.at
          ..hop = 0;
        _out++;
        feel.play(
          Sfx.boing,
          buzz: Buzz.light,
          pitch: 1.3 + _out * .06,
          volume: .3,
        );
      })
      ..add(() {
        outer.open = -1;
        feel.play(Sfx.clack, buzz: Buzz.medium, pitch: 1.2);
      });
    _busy = 0;
  }

  void _pack() {
    _packing = true;
    for (var k = _count - 1; k > 0; k--) {
      final outer = _dolls[k - 1], inner = _dolls[k];
      _queue
        ..add(() {
          outer.open = .01;
          feel.play(Sfx.pop, buzz: Buzz.light, pitch: 1.2);
        })
        ..add(() {
          inner
            ..hopFrom = inner.at
            ..hop = 0;
          feel.play(Sfx.boing, buzz: Buzz.none, pitch: 1.5, volume: .25);
        })
        ..add(() {
          inner.hidden = true;
          outer.open = -1;
          _out = k;
          feel.play(Sfx.clack, buzz: Buzz.medium, pitch: 1.0 + k * .08);
        });
    }
    _queue.add(() => _packing = false);
  }

  @override
  bool step(double dt) {
    var moving = false;
    _busy -= dt;
    if (_busy <= 0 && _queue.isNotEmpty) {
      _queue.removeAt(0)();
      _busy = _packing ? .22 : .32;
    }
    if (_queue.isNotEmpty || _busy > 0) moving = true;
    for (var i = 0; i < _count; i++) {
      final doll = _dolls[i];
      if (doll.open > 0) {
        doll.open = min(1, doll.open + dt * 5);
        moving = true;
      } else if (doll.open < 0) {
        doll.open = min(0, doll.open + dt * 5);
        moving = true;
      }
      if (doll.wiggle > 0) {
        doll.wiggle = max(0, doll.wiggle - dt * 2.5);
        moving = true;
      }
      if (doll.hop case final hop?) {
        final next = min(1.0, hop + dt * 2.6);
        doll.hop = next == 1 ? null : next;
        if (next == 1 && !_packing) {
          feel.play(Sfx.clack, buzz: Buzz.light, pitch: .9, volume: .5);
        }
        moving = true;
      }
      if (doll.hop == null && !doll.hidden) {
        final home = _home(i, _out);
        if ((home - doll.at).distance > .3) {
          doll.at += (home - doll.at) * min(1, dt * 8);
          moving = true;
        } else {
          doll.at = home;
        }
      }
    }
    return moving;
  }

  @override
  void draw(Canvas canvas) {
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(size.width / 2, _floor + 6),
        width: size.width * .9,
        height: 22,
      ),
      Paint()..color = Colors.black.withValues(alpha: .06),
    );
    // Smallest last, so one hopping out shows in front of its big sister.
    for (var i = 0; i < _count; i++) {
      final doll = _dolls[i];
      if (doll.hidden) continue;
      var at = doll.at;
      if (doll.hop case final hop?) {
        final to = _packing ? _dolls[i - 1].at : _home(i, _out);
        final from = doll.hopFrom;
        final t = Curves.easeInOut.transform(hop);
        at =
            Offset.lerp(from, to, t)! -
            Offset(0, sin(hop * pi) * doll.size * .8);
      }
      _drawDoll(canvas, i, at, doll);
    }
  }

  void _drawDoll(Canvas canvas, int i, Offset at, _Doll doll) {
    final h = doll.size, w = _wide(i);
    final color = look.color(i);
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.rotate(sin(doll.wiggle * 14) * doll.wiggle * .12);
    final body = Path()
      ..addOval(
        Rect.fromCenter(center: Offset(0, -h * .36), width: w, height: h * .72),
      );
    final head = Path()
      ..addOval(Rect.fromCircle(center: Offset(0, -h * .76), radius: w * .38));
    final shape = Path.combine(PathOperation.union, body, head);
    final waist = -h * .48;
    final bottom = Path.combine(
      PathOperation.intersect,
      shape,
      Path()..addRect(Rect.fromLTRB(-w, waist, w, 0)),
    );
    final top = Path.combine(
      PathOperation.intersect,
      shape,
      Path()..addRect(Rect.fromLTRB(-w, -h * 1.2, w, waist)),
    );
    look.solid(canvas, bottom, color, lift: 4);
    // Her apron with a flower on it.
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(0, -h * .24),
        width: w * .62,
        height: h * .4,
      ),
      Paint()..color = Colors.white.withValues(alpha: .85),
    );
    canvas.drawPath(
      Emblem.flower.at(Offset(0, -h * .25), w * .2),
      Paint()..color = look.color(i + 2),
    );
    // Opening lifts the top; closing (below zero) brings it back down.
    final lifted = doll.open > 0 ? doll.open : -doll.open;
    canvas.save();
    canvas.translate(0, -lifted * h * .45);
    canvas.rotate(-lifted * .2);
    look.solid(canvas, top, color, lift: 4);
    final face = Offset(0, -h * .76);
    canvas.drawOval(
      Rect.fromCenter(center: face, width: w * .52, height: w * .5),
      Paint()..color = const Color(0xFFFFE6D2),
    );
    for (final side in [-1, 1]) {
      canvas.drawCircle(
        face + Offset(side * w * .1, -w * .03),
        w * .035,
        Paint()..color = const Color(0xFF2A2440),
      );
      canvas.drawCircle(
        face + Offset(side * w * .16, w * .08),
        w * .05,
        Paint()..color = const Color(0x55FF6F91),
      );
    }
    canvas.drawArc(
      Rect.fromCenter(
        center: face + Offset(0, w * .07),
        width: w * .12,
        height: w * .07,
      ),
      .2,
      pi - .4,
      false,
      stroke(1.6, const Color(0xFFD0506E)),
    );
    canvas.restore();
    canvas.drawLine(
      Offset(-w * .5, waist),
      Offset(w * .5, waist),
      stroke(1.5, shade(color, -.3)),
    );
    canvas.restore();
  }
}
