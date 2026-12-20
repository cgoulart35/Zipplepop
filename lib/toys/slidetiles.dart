import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import 'toy_state.dart';

class SlideTiles extends StatefulWidget {
  const SlideTiles({super.key});

  @override
  State<SlideTiles> createState() => _SlideTilesState();
}

/// Tiles that slide into the one gap, several at a time. Nothing has to be
/// solved, but putting them in order plays a chime.
class _SlideTilesState extends ToyState<SlideTiles> {
  static const _side = 4;
  static const _gapTile = _side * _side - 1;

  /// Which tile is in each spot. The last one is the gap.
  var _tiles = <int>[];
  Rect _board = Rect.zero;
  Rect _button = Rect.zero;
  double _cell = 80;

  int? _finger;
  Offset _from = Offset.zero;
  var _moving = <int>[];
  Offset _way = Offset.zero;

  /// How far the moving tiles have gone, from 0 to 1 cell.
  double _slid = 0;
  double _notch = 0;

  /// Tiles that were let go: still easing to 0 or 1.
  bool _easing = false;
  double _to = 0;

  /// Runs from 0 to 1 as a ripple crosses the finished board.
  double _party = 1;

  @override
  String get semanticLabel =>
      'Slide tiles into the gap, even a few at once. Tap Mix to shuffle.';

  @override
  void initState() {
    super.initState();
    _tiles = List.generate(_side * _side, (i) => i);
    _mix();
  }

  @override
  void layout() {
    final most = min(size.width * .92, size.height - 84);
    _board = Rect.fromCenter(
      center: Offset(size.width / 2, (size.height - 64) / 2),
      width: most,
      height: most,
    );
    _cell = (most - 12) / _side;
    _button = Rect.fromCenter(
      center: Offset(size.width / 2, min(_board.bottom + 40, size.height - 30)),
      width: 120,
      height: 46,
    );
    _drop();
  }

  void _drop() {
    _finger = null;
    _moving = [];
    _slid = 0;
    _easing = false;
  }

  int get _gap => _tiles.indexOf(_gapTile);

  /// Shuffled with real moves, so it can always be put back in order.
  void _mix() {
    var last = -1;
    for (var i = 0; i < 160; i++) {
      final gap = _gap;
      final near = [
        if (gap % _side > 0) gap - 1,
        if (gap % _side < _side - 1) gap + 1,
        if (gap >= _side) gap - _side,
        if (gap < _side * (_side - 1)) gap + _side,
      ]..remove(last);
      final from = near[random.nextInt(near.length)];
      _tiles[gap] = _tiles[from];
      _tiles[from] = _gapTile;
      last = gap;
    }
  }

  @override
  void down(int pointer, Offset at) {
    if (_button.inflate(6).contains(at)) {
      _drop();
      _mix();
      _party = 1;
      feel.play(Sfx.splash, buzz: Buzz.heavy);
      return wake();
    }
    if (_finger != null) return;
    _finish();
    final spot = at - _board.topLeft - const Offset(6, 6);
    final x = (spot.dx / _cell).floor(), y = (spot.dy / _cell).floor();
    feel.play(Sfx.tick, buzz: Buzz.light);
    if (x < 0 || y < 0 || x >= _side || y >= _side) return;
    final gap = _gap;
    final gx = gap % _side, gy = gap ~/ _side;
    if ((x == gx) == (y == gy)) return;
    // Everything between the finger and the gap moves together.
    final step = Offset((gx - x).sign.toDouble(), (gy - y).sign.toDouble());
    _finger = pointer;
    _from = at;
    _way = step;
    _slid = _notch = 0;
    _moving = [
      for (
        var cx = x, cy = y;
        cx != gx || cy != gy;
        cx += step.dx.toInt(), cy += step.dy.toInt()
      )
        cy * _side + cx,
    ];
    wake();
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    if (pointer != _finger) return;
    final gone = at - _from;
    _slid = ((gone.dx * _way.dx + gone.dy * _way.dy) / _cell).clamp(0.0, 1.0);
    if ((_slid - _notch).abs() > .16) {
      _notch = _slid;
      feel.play(Sfx.tick, buzz: Buzz.tick, pitch: 1.1, volume: .4);
    }
    wake();
  }

  @override
  void up(int pointer) {
    if (pointer != _finger) return;
    _finger = null;
    // A tap slides it all the way.
    _to = _slid < .04 || _slid > .4 ? 1 : 0;
    _easing = true;
    wake();
  }

  /// Puts tiles that are still easing where they were going.
  void _finish() {
    if (!_easing) return;
    _easing = false;
    if (_to == 1) {
      var gap = _gap;
      for (final spot in _moving.reversed) {
        _tiles[gap] = _tiles[spot];
        _tiles[spot] = _gapTile;
        gap = spot;
      }
      feel.play(Sfx.clack, buzz: Buzz.heavy, pitch: 1.25 - _moving.length * .1);
      if (_tiles.indexed.every((it) => it.$1 == it.$2)) {
        _party = 0;
        feel.play(Sfx.chime, buzz: Buzz.heavy);
      }
    }
    _moving = [];
    _slid = 0;
  }

  @override
  bool step(double dt) {
    if (_easing) {
      final left = _to - _slid;
      _slid += left.sign * min(left.abs(), dt * 9);
      if (_slid == _to) _finish();
    }
    _party = min(1, _party + dt * .9);
    return _easing || _party < 1;
  }

  @override
  void draw(Canvas canvas) {
    look.recess(canvas, pill(_board, 20));
    for (var spot = 0; spot < _tiles.length; spot++) {
      final tile = _tiles[spot];
      if (tile == _gapTile) continue;
      var at =
          _board.topLeft +
          const Offset(6, 6) +
          Offset(spot % _side + .5, spot ~/ _side + .5) * _cell;
      if (_moving.contains(spot)) at += _way * _slid * _cell;
      final wave = (_party * 2.2 - (spot % _side + spot ~/ _side) / 5).clamp(
        0.0,
        1.0,
      );
      final swell = _party >= 1 ? 0.0 : sin(wave * pi) * (calm ? .03 : .1);
      final color = look.color(tile ~/ _side + (tile % _side == 3 ? 4 : 0));
      look.solid(
        canvas,
        pill(
          Rect.fromCenter(
            center: at,
            width: _cell * (.93 + swell),
            height: _cell * (.93 + swell),
          ),
          _cell * .18,
        ),
        color,
        lift: 4,
      );
      look.label(canvas, '${tile + 1}', at, _cell * .38, color: look.on(color));
    }
    look.solid(canvas, pill(_button), look.color(4), lift: 4);
    look.label(
      canvas,
      'Mix',
      _button.center,
      19,
      color: look.on(look.color(4)),
    );
  }
}
