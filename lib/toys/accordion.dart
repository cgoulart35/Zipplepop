import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import 'toy_state.dart';

class Accordion extends StatefulWidget {
  const Accordion({super.key});

  @override
  State<Accordion> createState() => _AccordionState();
}

/// Pull and squeeze the bellows to play. Hold a button for another chord.
class _AccordionState extends ToyState<Accordion> {
  static const _folds = 12;

  /// C, F, G and A minor, as pitches against the sound's own note.
  static const _chords = [
    ('C', [1.0, 1.26, 1.498, 2.0]),
    ('F', [.667, .841, 1.0, 1.335]),
    ('G', [.749, .944, 1.122, 1.498]),
    ('Am', [.841, 1.0, 1.26, 1.682]),
  ];

  /// How far open the bellows are, from 0 (shut) to 1, and where it's going.
  double _open = .45;
  double _aim = .45;
  double _played = .45;
  int _chord = 0;
  int _note = 0;
  final _ends = <int, (bool, double)>{};
  final _buttons = <int, int>{};
  double _breath = 0;

  bool _across = true;
  Rect _fixed = Rect.zero;
  double _shut = 0;
  double _wide = 0;
  double _deep = 0;

  @override
  String get semanticLabel =>
      'Pull and squeeze the end to play. Hold a button for a new chord.';

  @override
  void layout() {
    _across = size.width >= size.height;
    final long = _across ? size.width : size.height;
    final short = _across ? size.height : size.width;
    _deep = min(short * .62, long * .5);
    final handle = _deep * .38;
    _shut = handle + long * .14;
    _wide = long - handle - 20;
    _fixed = _across
        ? Rect.fromLTWH(14, (size.height - _deep) / 2, handle, _deep)
        : Rect.fromLTWH((size.width - _deep) / 2, 14, _deep, handle);
  }

  /// Where the moving end sits along the long side.
  double get _end => _shut + (_wide - _shut) * _open;
  double get _handle => _across ? _fixed.width : _fixed.height;

  Rect get _moving => _across
      ? Rect.fromLTWH(_end, _fixed.top, _handle, _deep)
      : Rect.fromLTWH(_fixed.left, _end, _deep, _handle);

  Offset _button(int i) {
    final along = _deep * (.2 + i * .2);
    final c = _fixed.center;
    return _across
        ? Offset(c.dx, _fixed.top + along)
        : Offset(_fixed.left + along, c.dy);
  }

  double _along(Offset at) => _across ? at.dx : at.dy;

  @override
  void down(int pointer, Offset at) {
    for (var i = 0; i < _chords.length; i++) {
      if ((at - _button(i)).distance > _handle * .3) continue;
      _buttons[pointer] = i;
      _chord = i;
      _note = 0;
      feel.play(Sfx.click, buzz: Buzz.light, pitch: 1.4);
      return wake();
    }
    // Grabbing the fixed end too lets two fingers squeeze it.
    final nearMoving = (_along(at) - (_end + _handle / 2)).abs();
    final nearFixed = _fixed.contains(at);
    _ends[pointer] = (nearFixed && nearMoving > _handle, _along(at));
    feel.play(Sfx.tick, buzz: Buzz.light, volume: .5);
    wake();
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    final end = _ends[pointer];
    if (end == null) return;
    final (fixed, from) = end;
    final now = _along(at);
    _ends[pointer] = (fixed, now);
    final change = (now - from) / (_wide - _shut);
    // The fixed end pulled back opens it just like the far end pulled out.
    _aim = (_aim + (fixed ? -change : change)).clamp(0.0, 1.0);
    wake();
  }

  @override
  void up(int pointer) {
    _ends.remove(pointer);
    if (_buttons.remove(pointer) != null && _buttons.isEmpty) _chord = 0;
    wake();
  }

  @override
  bool step(double dt) {
    final before = _open;
    _open += (_aim - _open) * (1 - exp(-18 * dt));
    if ((_aim - _open).abs() < .0005) _open = _aim;
    final speed = (_open - before).abs() / max(dt, .001);
    _breath += (min(1, speed * 1.6) - _breath) * (1 - exp(-10 * dt));
    // Each fold of bellows that moves sounds the next note of the chord.
    final fold = 1 / (_folds * 1.5);
    if ((_open - _played).abs() >= fold) {
      final pulling = _open > _played;
      _played = _open;
      final notes = _chords[_chord].$2;
      _note = (_note + 1) % notes.length;
      final i = pulling ? _note : notes.length - 1 - _note;
      feel.play(
        Sfx.note,
        buzz: Buzz.tick,
        pitch: notes[i],
        volume: (.3 + .4 * _breath).clamp(.3, .7),
      );
    }
    if (_breath < .01 && _open == _aim) {
      _breath = 0;
      return false;
    }
    return true;
  }

  @override
  void draw(Canvas canvas) {
    final start = _along(_fixed.bottomRight);
    final end = _end;
    final length = end - start;
    final pleat = length / _folds;
    // The bellows: each pleat has a lit face and a shaded one, folding in
    // deeper the more it's squeezed.
    final squash = _deep * (.03 + .07 * (1 - _open));
    Offset at(double along, double across) =>
        _across ? Offset(along, across) : Offset(across, along);
    final near = _across ? _fixed.top + 6 : _fixed.left + 6;
    final far = _across ? _fixed.bottom - 6 : _fixed.right - 6;
    final lit = look.color(0), shaded = shade(look.color(0), -.25);
    for (var i = 0; i < _folds; i++) {
      final a = start + i * pleat, m = a + pleat / 2, b = a + pleat;
      canvas.drawPath(
        Path()..addPolygon([
          at(a, near),
          at(m, near + squash),
          at(m, far - squash),
          at(a, far),
        ], true),
        Paint()..color = lit,
      );
      canvas.drawPath(
        Path()..addPolygon([
          at(m, near + squash),
          at(b, near),
          at(b, far),
          at(m, far - squash),
        ], true),
        Paint()..color = shaded,
      );
      canvas.drawLine(at(a, near), at(a, far), stroke(1.2, shade(lit, .25)));
      // Little metal corners on every pleat.
      for (final corner in [at(a, near), at(a, far)]) {
        canvas.drawCircle(corner, 3, Paint()..color = const Color(0xFFE2C26B));
      }
    }
    look.solid(canvas, pill(_fixed, _handle * .2), look.color(5), lift: 8);
    look.solid(canvas, pill(_moving, _handle * .2), look.color(5), lift: 8);
    for (var i = 0; i < _chords.length; i++) {
      final held = _buttons.values.contains(i);
      final center = _button(i);
      final key = i == _chord
          ? const Color(0xFFFFF4D6)
          : const Color(0xFFF2EDE4);
      look.circle(
        canvas,
        center,
        _handle * (held ? .22 : .25),
        key,
        lift: held ? 1 : 3,
      );
      look.label(
        canvas,
        _chords[i].$1,
        center,
        _handle * .17,
        color: look.on(key),
      );
    }
    // A strap on the moving end.
    final strap = _moving.deflate(_handle * .25);
    canvas.drawRRect(
      RRect.fromRectAndRadius(strap, Radius.circular(_handle * .1)),
      stroke(_handle * .06, Colors.black.withValues(alpha: .25)),
    );
  }
}
