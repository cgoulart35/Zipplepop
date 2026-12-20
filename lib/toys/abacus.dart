import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import 'toy_state.dart';

class Abacus extends StatefulWidget {
  const Abacus({super.key});

  @override
  State<Abacus> createState() => _AbacusState();
}

class _AbacusState extends ToyState<Abacus> {
  static const _beads = 6;

  /// Bead centers and speeds along each rod.
  var _at = <List<double>>[];
  var _speed = <List<double>>[];
  final _held = <int, (int, int)>{};
  final _flings = <int, Fling>{};
  double _rowHeight = 80;
  double _bead = 36;
  double _left = 20;
  double _right = 300;

  @override
  String get semanticLabel => 'Slide and flick the beads.';

  @override
  void layout() {
    final rows = (size.height / 92).floor().clamp(3, 9);
    _rowHeight = size.height / rows;
    _left = 22;
    _right = size.width - 22;
    _bead = min((_right - _left) / (_beads + 3.5), _rowHeight * .85);
    _held.clear();
    _at = [
      for (var row = 0; row < rows; row++)
        [
          // Alternate rows start on opposite sides.
          for (var i = 0; i < _beads; i++)
            row.isEven
                ? _left + (i + .5) * _bead
                : _right - (_beads - i - .5) * _bead,
        ],
    ];
    _speed = [for (final _ in _at) List.filled(_beads, 0)];
  }

  double _rowY(int row) => (row + .5) * _rowHeight;

  @override
  void down(int pointer, Offset at) {
    final row = (at.dy / _rowHeight).floor().clamp(0, _at.length - 1);
    final beads = _at[row];
    var nearest = 0;
    for (var i = 1; i < _beads; i++) {
      if ((beads[i] - at.dx).abs() < (beads[nearest] - at.dx).abs()) {
        nearest = i;
      }
    }
    if (_held.containsValue((row, nearest))) return;
    _held[pointer] = (row, nearest);
    _flings[pointer] = Fling();
    _speed[row][nearest] = 0;
    feel.play(Sfx.tick, buzz: Buzz.medium);
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    final held = _held[pointer];
    if (held == null) return;
    final (row, bead) = held;
    _flings[pointer]!.add(delta.dx, time);
    _at[row][bead] += delta.dx;
    _speed[row][bead] = _flings[pointer]!.velocity;
    _settle(row);
    wake();
  }

  @override
  void up(int pointer) {
    final held = _held.remove(pointer);
    final fling = _flings.remove(pointer);
    if (held == null || fling == null) return;
    _speed[held.$1][held.$2] = fling.velocity.clamp(-3500, 3500);
    wake();
  }

  void _clack(double force) {
    if (force < 25) return;
    feel.play(
      Sfx.clack,
      buzz: force > 500 ? Buzz.heavy : Buzz.medium,
      pitch: 1 + random.nextDouble() * .25,
      volume: (force / 1100).clamp(.15, .9),
    );
  }

  /// Keeps beads apart and on the rod, passing speed along as they hit.
  void _settle(int row) {
    final at = _at[row];
    final speed = _speed[row];
    for (var pass = 0; pass < _beads; pass++) {
      for (var i = 0; i < _beads - 1; i++) {
        final overlap = at[i] + _bead - at[i + 1];
        if (overlap <= 0) continue;
        final holdsLeft = _held.containsValue((row, i));
        final holdsRight = _held.containsValue((row, i + 1));
        final share = holdsLeft == holdsRight ? .5 : (holdsLeft ? 0.0 : 1.0);
        at[i] -= overlap * share;
        at[i + 1] += overlap * (1 - share);
        final closing = speed[i] - speed[i + 1];
        if (closing <= 0) continue;
        _clack(closing);
        final first = speed[i];
        speed[i] = speed[i + 1] * .9;
        speed[i + 1] = first * .9;
      }
      if (at.first < _left + _bead / 2) {
        at.first = _left + _bead / 2;
        _clack(-speed.first);
        speed.first = max(0, -speed.first * .35);
      }
      if (at.last > _right - _bead / 2) {
        at.last = _right - _bead / 2;
        _clack(speed.last);
        speed.last = min(0, -speed.last * .35);
      }
    }
  }

  @override
  bool step(double dt) {
    var busy = false;
    for (var row = 0; row < _at.length; row++) {
      var moving = false;
      for (var i = 0; i < _beads; i++) {
        if (_speed[row][i] == 0 || _held.containsValue((row, i))) continue;
        moving = true;
        _at[row][i] += _speed[row][i] * dt;
        _speed[row][i] *= exp(-1.7 * dt);
        if (_speed[row][i].abs() < 8) _speed[row][i] = 0;
      }
      if (moving) _settle(row);
      busy |= moving;
    }
    return busy;
  }

  @override
  void draw(Canvas canvas) {
    for (var row = 0; row < _at.length; row++) {
      final y = _rowY(row);
      look.recess(
        canvas,
        pill(Rect.fromLTRB(_left - 8, y - 5, _right + 8, y + 5)),
      );
      for (final x in _at[row]) {
        look.solid(
          canvas,
          pill(
            Rect.fromCenter(
              center: Offset(x, y),
              width: _bead - 3,
              height: min(_rowHeight * .74, _bead * 1.5),
            ),
            _bead * .42,
          ),
          look.color(row),
          lift: 5,
          light: true,
        );
      }
    }
    for (final x in [_left - 12, _right + 12]) {
      look.solid(
        canvas,
        pill(
          Rect.fromCenter(
            center: Offset(x, size.height / 2),
            width: 16,
            height: size.height - 12,
          ),
        ),
        look.color(5),
        lift: 4,
      );
    }
  }
}
