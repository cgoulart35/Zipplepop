import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import 'toy_state.dart';

class Marbling extends StatefulWidget {
  const Marbling({super.key});

  @override
  State<Marbling> createState() => _MarblingState();
}

class _Ink {
  _Ink(this.edge, this.color);

  List<Offset> edge;
  final Color color;

  /// Spreads from a speck to full size: 0 to 1.
  double grow = 0;
}

/// Drop ink on water, comb it into swirls, and print it.
class _MarblingState extends ToyState<Marbling> {
  static const _points = 22000;

  final _inks = <_Ink>[];
  final _drops = <int, Offset>{};
  final _combing = <int>{};
  int _color = 0;
  double _sinceSound = 0;

  /// The paper coming down, resting, and lifting away with the print.
  double? _print;

  /// The print waits to be looked at until a tap sends it away.
  bool _sending = false;
  List<_Ink> _printed = [];

  Rect _tray = Rect.zero;
  Rect _button = Rect.zero;
  double _radius = 40;

  @override
  String get semanticLabel =>
      'Tap to drop ink. Drag through it to swirl. Tap Print.';

  @override
  void layout() {
    _button = Rect.fromCenter(
      center: Offset(size.width / 2, size.height - 38),
      width: 130,
      height: 46,
    );
    _tray = Rect.fromLTRB(16, 14, size.width - 16, size.height - 78);
    _radius = _tray.shortestSide * .1;
    _inks.clear();
  }

  int get _count => _inks.fold(0, (sum, ink) => sum + ink.edge.length);

  @override
  void down(int pointer, Offset at) {
    if (_print case final print?) {
      if (print >= .7 && !_sending) {
        _sending = true;
        feel.play(Sfx.zip, buzz: Buzz.light, pitch: .8);
        wake();
      }
      return;
    }
    if (_button.inflate(6).contains(at)) {
      if (_inks.isEmpty) {
        feel.play(Sfx.click, buzz: Buzz.light, pitch: .8);
      } else {
        _print = 0;
        _sending = false;
        _printed = [
          for (final ink in _inks) _Ink(List.of(ink.edge), ink.color)..grow = 1,
        ];
        feel.play(Sfx.thud, buzz: Buzz.heavy, pitch: 1.2, volume: .7);
      }
      return wake();
    }
    if (!_tray.contains(at)) return;
    _drops[pointer] = at;
    wake();
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    final from = _drops[pointer];
    if (from != null && (from - at).distance > 10) {
      _drops.remove(pointer);
      _combing.add(pointer);
      feel.play(Sfx.rub, buzz: Buzz.light, volume: .5);
    }
    if (!_combing.contains(pointer) || _print != null) return;
    _comb(at, delta);
    _sinceSound += delta.distance;
    if (_sinceSound > 26) {
      _sinceSound = 0;
      feel.play(
        Sfx.rub,
        buzz: Buzz.tick,
        volume: .45,
        pitch: 1.1 + random.nextDouble() * .2,
      );
    }
    wake();
  }

  @override
  void up(int pointer) {
    final at = _drops.remove(pointer);
    _combing.remove(pointer);
    if (at != null && _print == null) _drop(at);
    wake();
  }

  /// A new drop pushes all the ink around it outwards, keeping each one's area.
  void _drop(Offset at) {
    if (_count > _points) _inks.removeAt(0);
    final r = _radius * (.75 + random.nextDouble() * .5);
    for (final ink in _inks) {
      ink.edge = [
        for (final p in ink.edge)
          at + (p - at) * sqrt(1 + r * r / max(.01, (p - at).distanceSquared)),
      ];
      _refine(ink);
    }
    final edge = [
      for (var i = 0; i < 90; i++)
        at + Offset.fromDirection(i * 2 * pi / 90, r),
    ];
    _inks.add(_Ink(edge, look.color(_color++)));
    feel.play(
      Sfx.splash,
      buzz: Buzz.medium,
      pitch: 1.2 + random.nextDouble() * .3,
      volume: .6,
    );
  }

  /// A comb dragged through the water pulls the ink along behind it.
  void _comb(Offset at, Offset delta) {
    final reach = _radius * 1.3;
    for (final ink in _inks) {
      final edge = ink.edge;
      for (var i = 0; i < edge.length; i++) {
        final gap = (edge[i] - at).distance;
        edge[i] +=
            delta * (reach / (reach + gap * 2.2)) * exp(-gap / (reach * 3));
      }
      _refine(ink);
    }
  }

  /// Adds points where the edge has stretched, so it stays smooth.
  void _refine(_Ink ink) {
    if (_count > _points) return;
    final edge = ink.edge;
    final out = <Offset>[];
    for (var i = 0; i < edge.length; i++) {
      final a = edge[i], b = edge[(i + 1) % edge.length];
      out.add(a);
      if ((a - b).distance > 7) out.add(Offset.lerp(a, b, .5)!);
    }
    ink.edge = out;
  }

  @override
  bool step(double dt) {
    var moving = false;
    for (final ink in _inks) {
      if (ink.grow >= 1) continue;
      ink.grow = min(1, ink.grow + dt * 6);
      moving = true;
    }
    if (_print case final print?) {
      var next = print + dt * .7;
      if (!_sending && next >= .7) next = .7;
      if (print < .35 && next >= .35) {
        // The paper touches down and takes up the ink.
        _inks.clear();
        feel.play(Sfx.peel, buzz: Buzz.medium);
      }
      _print = next >= 1.4 ? null : next;
      if (next != print) moving = true;
    }
    return moving;
  }

  @override
  void draw(Canvas canvas) {
    final water = look.dark ? const Color(0xFF2E4A63) : const Color(0xFFF4F1E8);
    look.solid(canvas, pill(_tray.inflate(8), 22), look.color(4), lift: 8);
    canvas.drawRRect(
      RRect.fromRectAndRadius(_tray, const Radius.circular(16)),
      Paint()..color = water,
    );
    canvas.save();
    canvas.clipRRect(RRect.fromRectAndRadius(_tray, const Radius.circular(16)));
    _drawInks(canvas, _inks);
    canvas.restore();
    if (_print case final print?) _drawPaper(canvas, print);
    look.button(canvas, _button, 'Print', look.color(1));
  }

  void _drawInks(Canvas canvas, List<_Ink> inks) {
    for (final ink in inks) {
      final path = Path()..addPolygon(ink.edge, true);
      if (ink.grow < 1) {
        final c =
            ink.edge.fold(Offset.zero, (sum, p) => sum + p) /
            ink.edge.length.toDouble();
        canvas.save();
        canvas.translate(c.dx, c.dy);
        canvas.scale(.3 + .7 * Curves.easeOut.transform(ink.grow));
        canvas.translate(-c.dx, -c.dy);
        canvas.drawPath(path, Paint()..color = ink.color);
        canvas.restore();
      } else {
        canvas.drawPath(path, Paint()..color = ink.color);
      }
      canvas.drawPath(
        path,
        stroke(1.2, shade(ink.color, -.2).withValues(alpha: .6)),
      );
    }
  }

  /// Paper comes down over the tray, then flies off with the picture on it.
  void _drawPaper(Canvas canvas, double print) {
    final down = print < .35 ? print / .35 : 1.0;
    final away = print > .7 ? (print - .7) / .7 : 0.0;
    final sheet = _tray
        .deflate(10)
        .shift(
          Offset(
            away * away * size.width * 1.2,
            -(1 - down) * (_tray.bottom + 30),
          ),
        );
    canvas.save();
    canvas.translate(sheet.center.dx, sheet.center.dy);
    canvas.rotate(away * .3);
    canvas.translate(-sheet.center.dx, -sheet.center.dy);
    look.solid(
      canvas,
      Path()..addRect(sheet),
      const Color(0xFFFFFCF4),
      lift: 10 * (1 - down) + 4,
    );
    if (print >= .35) {
      canvas.save();
      canvas.clipRect(sheet);
      canvas.translate(sheet.center.dx, sheet.center.dy);
      // A print is the mirror image of the tray.
      canvas.scale(-1, 1);
      canvas.translate(-_tray.center.dx, -_tray.center.dy);
      canvas.saveLayer(
        null,
        Paint()..color = Colors.white.withValues(alpha: .9),
      );
      _drawInks(canvas, _printed);
      canvas.restore();
      canvas.restore();
    }
    canvas.restore();
  }
}
