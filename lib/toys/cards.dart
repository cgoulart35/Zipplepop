import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import '../core/shapes.dart';
import 'toy_state.dart';

class CardShuffler extends StatefulWidget {
  const CardShuffler({super.key});

  @override
  State<CardShuffler> createState() => _CardShufflerState();
}

class _Card {
  _Card(this.id, this.from, this.to, this.angle);

  final int id;
  Offset from, to;
  final double angle;

  /// How far it has slid, and whether it's sliding home to the deck.
  double moved = 0;
  bool home = false;
}

/// Riffle the deck, deal cards across the table, and sweep them back.
class _CardShufflerState extends ToyState<CardShuffler> {
  static const _ranks = [
    'A',
    '2',
    '3',
    '4',
    '5',
    '6',
    '7',
    '8',
    '9',
    '10',
    'J',
    'Q',
    'K',
  ];
  static const _suits = [Emblem.heart, Emblem.star, Emblem.moon, Emblem.flower];
  static const _riffleTime = 1.4;

  final _deck = List.generate(52, (i) => i);
  final _dealt = <_Card>[];
  final _starts = <int, (Offset, bool)>{};

  /// From 0 to 1 while riffling, or null.
  double? _riffle;
  int _riffled = 0;

  Offset _home = Offset.zero;
  Rect _table = Rect.zero;
  double _wide = 60;

  @override
  String get semanticLabel =>
      'Tap the deck to shuffle. Swipe to deal. Tap the cards to gather them.';

  @override
  void initState() {
    super.initState();
    _deck.shuffle(random);
  }

  @override
  void layout() {
    final tall = size.height >= size.width;
    _wide = tall
        ? min(size.width * .24, size.height * .16)
        : min(size.height * .26, size.width * .14);
    _home = tall
        ? Offset(size.width / 2, size.height - _wide * 1.1)
        : Offset(_wide * 1.2, size.height / 2);
    _table = tall
        ? Rect.fromLTRB(
            _wide * .6,
            _wide * .8,
            size.width - _wide * .6,
            _home.dy - _wide * 1.6,
          )
        : Rect.fromLTRB(
            _wide * 2.6,
            _wide * .75,
            size.width - _wide * .6,
            size.height - _wide * .75,
          );
    for (final card in _dealt) {
      card
        ..to = Offset(
          card.to.dx.clamp(_table.left, _table.right),
          card.to.dy.clamp(_table.top, _table.bottom),
        )
        ..from = _home;
    }
  }

  Rect _card(Offset center) =>
      Rect.fromCenter(center: center, width: _wide, height: _wide * 1.4);

  bool _onDeck(Offset at) => _card(_home).inflate(14).contains(at);

  @override
  void down(int pointer, Offset at) {
    _starts[pointer] = (at, false);
    final onCard = _dealt.any(
      (card) => !card.home && _card(card.to).contains(at),
    );
    if (onCard) {
      _gather();
    } else {
      feel.play(Sfx.tick, buzz: Buzz.light, volume: .5);
    }
    wake();
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    final start = _starts[pointer];
    if (start == null || start.$2) return;
    final (from, _) = start;
    if ((at - from).distance < 24 || !_onDeck(from)) return;
    _starts[pointer] = (from, true);
    _deal((at - from).direction);
  }

  @override
  void up(int pointer) {
    final start = _starts.remove(pointer);
    if (start == null) return;
    final (from, dealt) = start;
    if (!dealt && _onDeck(from) && _riffle == null) {
      _riffle = 0;
      _riffled = 0;
      feel.play(Sfx.rub, buzz: Buzz.light, pitch: 1.4, volume: .4);
      wake();
    }
  }

  void _deal(double direction) {
    if (_deck.isEmpty || _riffle != null) {
      feel.play(Sfx.tick, buzz: Buzz.light);
      return;
    }
    final reach = _table.shortestSide * (.35 + random.nextDouble() * .4);
    var to = _home + Offset.fromDirection(direction, reach + _wide);
    to = Offset(
      to.dx.clamp(_table.left, _table.right),
      to.dy.clamp(_table.top, _table.bottom),
    );
    _dealt.add(
      _Card(_deck.removeLast(), _home, to, (random.nextDouble() - .5) * .6),
    );
    feel.play(Sfx.zip, buzz: Buzz.light, pitch: 1.8, volume: .25);
    wake();
  }

  void _gather() {
    for (final card in _dealt) {
      if (card.home) continue;
      card
        ..home = true
        ..from = card.to
        ..to = _home
        ..moved = 0;
    }
    feel.play(Sfx.rub, buzz: Buzz.medium, volume: .5);
  }

  @override
  bool step(double dt) {
    var moving = false;
    for (final card in _dealt.toList()) {
      if (card.moved >= 1) continue;
      card.moved = min(1, card.moved + dt * (card.home ? 3.5 : 3));
      moving = true;
      if (card.moved < 1) continue;
      if (card.home) {
        _dealt.remove(card);
        _deck.insert(0, card.id);
      } else {
        feel.play(Sfx.click, buzz: Buzz.tick, volume: .35, pitch: 1.2);
      }
    }
    if (_riffle case final riffle?) {
      final next = riffle + dt / _riffleTime;
      // Cards fall from each half in turn, then the halves are pushed together.
      final falling = ((next - .2) / .55).clamp(0.0, 1.0);
      final count = (falling * _deck.length).floor();
      while (_riffled < count) {
        _riffled++;
        feel.play(
          Sfx.tick,
          buzz: _riffled.isEven ? Buzz.tick : Buzz.none,
          volume: .22,
          pitch: 1.6 + random.nextDouble() * .3,
        );
      }
      if (riffle < .85 && next >= .85) {
        feel.play(Sfx.clack, buzz: Buzz.medium, pitch: 1.3, volume: .5);
      }
      if (next >= 1) {
        _riffle = null;
        _deck.shuffle(random);
      } else {
        _riffle = next;
      }
      moving = true;
    }
    return moving;
  }

  @override
  void draw(Canvas canvas) {
    final riffle = _riffle;
    if (riffle == null) {
      _drawPile(canvas, _home, _deck.length, 0);
    } else {
      final apart = riffle < .2
          ? riffle / .2
          : (riffle > .85 ? (1 - riffle) / .15 : 1.0);
      final falling = ((riffle - .2) / .55).clamp(0.0, 1.0);
      final half = (_deck.length / 2).ceil();
      final fallen = (falling * _deck.length).floor();
      final gap = _wide * .6 * apart;
      final across = size.height >= size.width
          ? Offset(gap, 0)
          : Offset(0, gap);
      _drawPile(canvas, _home, fallen, 0);
      _drawPile(canvas, _home - across, half - (fallen + 1) ~/ 2, -.18 * apart);
      _drawPile(
        canvas,
        _home + across,
        _deck.length - half - fallen ~/ 2,
        .18 * apart,
      );
    }
    for (final card in _dealt) {
      final t = Curves.easeOutCubic.transform(card.moved);
      final at = Offset.lerp(card.from, card.to, t)!;
      // Turns face up on the way out, and face down on the way home.
      final face = card.home ? 1 - t : t;
      final angle = card.home ? card.angle * (1 - t) : card.angle * t;
      _drawCard(canvas, card.id, at, angle, face);
    }
  }

  void _drawPile(Canvas canvas, Offset center, int count, double angle) {
    if (count <= 0) return;
    final layers = min(12, (count / 4).ceil());
    for (var i = 0; i < layers; i++) {
      _drawCard(canvas, null, center - Offset(0, i * 1.8), angle, 0);
    }
  }

  /// A card at [at], showing its face by [face] from 0 (back) to 1.
  void _drawCard(Canvas canvas, int? id, Offset at, double angle, double face) {
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.rotate(angle);
    final flip = (face * 2 - 1).abs();
    canvas.scale(max(.05, flip), 1);
    final box = _card(Offset.zero);
    final showFace = face > .5 && id != null;
    final paper = look.dark ? const Color(0xFFF1EDE6) : const Color(0xFFFFFDF8);
    look.solid(canvas, pill(box, _wide * .1), paper, lift: 3, light: true);
    if (showFace) {
      final suit = id ~/ 13;
      final color = look.color(
        suit == 0
            ? 0
            : suit == 1
            ? 1
            : suit == 2
            ? 4
            : 5,
      );
      canvas.drawPath(
        _suits[suit].at(Offset.zero, _wide * .26),
        Paint()..color = color,
      );
      final rank = _ranks[id % 13];
      // Darker numbers on a light card, but bright ones where cards are dark.
      final text = look.on(paper) == Colors.white ? color : shade(color, -.25);
      look.label(
        canvas,
        rank,
        box.topLeft + Offset(_wide * .18, _wide * .2),
        _wide * .2,
        color: text,
      );
      canvas.save();
      canvas.rotate(pi);
      look.label(
        canvas,
        rank,
        box.topLeft + Offset(_wide * .18, _wide * .2),
        _wide * .2,
        color: text,
      );
      canvas.restore();
    } else {
      final back = box.deflate(_wide * .07);
      final color = look.color(4);
      canvas.drawRRect(
        RRect.fromRectAndRadius(back, Radius.circular(_wide * .07)),
        Paint()..color = color,
      );
      canvas.save();
      canvas.clipRect(back);
      final line = stroke(1.4, Colors.white.withValues(alpha: .35));
      for (var d = -back.height; d < back.width; d += _wide * .12) {
        canvas.drawLine(
          back.topLeft + Offset(d, 0),
          back.topLeft + Offset(d + back.height, back.height),
          line,
        );
      }
      canvas.restore();
    }
    canvas.restore();
  }
}
