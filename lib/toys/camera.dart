import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import '../core/shapes.dart';
import 'toy_state.dart';

class InstantCamera extends StatefulWidget {
  const InstantCamera({super.key});

  @override
  State<InstantCamera> createState() => _InstantCameraState();
}

class _Photo {
  _Photo(this.scene, this.at, this.angle);

  final int scene;
  Offset at;
  double angle;

  /// How far out of the camera it has come, and how far it has developed.
  double out = 0;
  double ready = 0;
}

/// Snap, wait for the print, and shake it to bring the picture out.
class _InstantCameraState extends ToyState<InstantCamera> {
  final _photos = <_Photo>[];
  final _holding = <int, _Photo>{};
  double _flash = 0;
  double _button = 0;
  int _scene = 0;

  Rect _camera = Rect.zero;
  double _print = 120;

  @override
  String get semanticLabel =>
      'Press the button to take a photo, then shake the photo to develop it.';

  @override
  void layout() {
    final tall = size.height >= size.width;
    final width = tall
        ? min(size.width * .72, size.height * .4)
        : min(size.width * .36, size.height * .62);
    _camera = Rect.fromCenter(
      center: tall
          ? Offset(size.width / 2, size.height * .26)
          : Offset(size.width * .25, size.height * .45),
      width: width,
      height: width * .78,
    );
    _print = width * .58;
    for (final photo in _photos) {
      photo.at = Offset(
        photo.at.dx.clamp(_print * .6, size.width - _print * .6),
        photo.at.dy.clamp(_print * .7, size.height - _print * .7),
      );
    }
  }

  Offset get _shutter =>
      _camera.topRight + Offset(-_camera.width * .17, _camera.height * .02);
  Offset get _slot => _camera.bottomCenter;

  @override
  void down(int pointer, Offset at) {
    if ((at - _shutter).distance < _camera.width * .16) return _snap();
    for (final photo in _photos.reversed) {
      if (photo.out < 1) continue;
      final local = at - photo.at;
      if (local.dx.abs() < _print * .55 && local.dy.abs() < _print * .66) {
        _holding[pointer] = photo;
        // Picked up photos come to the top.
        _photos
          ..remove(photo)
          ..add(photo);
        feel.play(Sfx.rub, buzz: Buzz.light, pitch: 1.3, volume: .5);
        return wake();
      }
    }
    if (_camera.contains(at)) return _snap();
    feel.play(Sfx.tick, buzz: Buzz.light, pitch: .8);
    wake();
  }

  void _snap() {
    if (_photos.any((photo) => photo.out < 1)) {
      feel.play(Sfx.click, buzz: Buzz.light, pitch: .7);
      return wake();
    }
    _button = 1;
    _flash = calm ? .35 : .7;
    final photo = _Photo(_scene++ % 6, _slot, (random.nextDouble() - .5) * .14);
    _photos.add(photo);
    if (_photos.length > 7) _photos.removeAt(0);
    feel.play(Sfx.click, buzz: Buzz.heavy, pitch: .8);
    feel.play(Sfx.clack, buzz: Buzz.none, pitch: 1.4, volume: .6);
    wake();
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    final photo = _holding[pointer];
    if (photo == null) return;
    photo.at = Offset(
      (photo.at.dx + delta.dx).clamp(0, size.width),
      (photo.at.dy + delta.dy).clamp(0, size.height),
    );
    photo.angle = (photo.angle + delta.dx * .002).clamp(-.4, .4);
    // Waving it about develops it sooner.
    final before = photo.ready;
    photo.ready = min(
      1,
      photo.ready + delta.distance / size.shortestSide * .12,
    );
    if ((before * 12).floor() != (photo.ready * 12).floor()) {
      feel.play(
        Sfx.rub,
        buzz: Buzz.tick,
        volume: .45,
        pitch: 1.1 + photo.ready * .4,
      );
    }
    _done(photo, before);
    wake();
  }

  void _done(_Photo photo, double before) {
    if (before < 1 && photo.ready >= 1) {
      feel.play(Sfx.chime, buzz: Buzz.medium, volume: .5, pitch: 1.3);
    }
  }

  @override
  void up(int pointer) {
    _holding.remove(pointer);
    wake();
  }

  @override
  bool step(double dt) {
    var moving = false;
    if (_flash > 0) {
      _flash = max(0, _flash - dt * 2.5);
      moving = true;
    }
    if (_button > 0) {
      _button = max(0, _button - dt * 6);
      moving = true;
    }
    for (final photo in _photos) {
      if (photo.out < 1) {
        final before = photo.out;
        photo.out = min(1, photo.out + dt * .8);
        if ((before * 8).floor() != (photo.out * 8).floor()) {
          feel.play(Sfx.zip, buzz: Buzz.tick, volume: .35, pitch: .6);
        }
        photo.at = _slot + Offset(0, _print * .62 * photo.out);
        if (photo.out == 1) {
          // It drops out and lands somewhere free on the table.
          final spot = _photos.length - 1;
          final tall = size.height >= size.width;
          photo.at = tall
              ? Offset(
                  size.width * (.27 + (spot % 3) * .23),
                  min(
                    size.height - _print * .7,
                    _camera.bottom + _print * (1 + (spot % 2) * .35),
                  ),
                )
              : Offset(
                  size.width * (.58 + (spot % 3) * .14),
                  size.height * (.32 + (spot % 2) * .36),
                );
          feel.play(Sfx.thud, buzz: Buzz.light, volume: .5, pitch: 1.5);
        }
        moving = true;
      } else if (photo.ready < 1) {
        // It develops by itself too, slowly.
        final before = photo.ready;
        photo.ready = min(1, photo.ready + dt * .09);
        _done(photo, before);
        moving = true;
      }
    }
    return moving;
  }

  @override
  void draw(Canvas canvas) {
    for (final photo in _photos) {
      if (photo.out < 1) _drawPhoto(canvas, photo);
    }
    _drawCamera(canvas);
    for (final photo in _photos) {
      if (photo.out >= 1) _drawPhoto(canvas, photo);
    }
    if (_flash > 0) {
      // A soft glow, not a hard flash.
      canvas.drawRect(
        Offset.zero & size,
        Paint()
          ..color = const Color(0xFFFFF6E0).withValues(alpha: _flash * .45),
      );
    }
  }

  void _drawCamera(Canvas canvas) {
    final w = _camera.width, h = _camera.height;
    final button = _shutter.translate(0, _button * 3);
    look.circle(canvas, button, w * .085, look.color(0), lift: 4 - _button * 3);
    look.solid(
      canvas,
      pill(_camera, w * .14),
      const Color(0xFFF7F1E3),
      lift: 10,
    );
    // A rainbow stripe down the front.
    for (var i = 0; i < 5; i++) {
      canvas.drawRect(
        Rect.fromLTWH(
          _camera.center.dx - w * .14 + i * w * .056,
          _camera.top + h * .55,
          w * .056,
          h * .45 - w * .02,
        ),
        Paint()..color = look.color(i),
      );
    }
    final lens = _camera.center.translate(0, -h * .06);
    look.circle(canvas, lens, h * .34, const Color(0xFF3A4152), lift: 4);
    look.circle(canvas, lens, h * .24, const Color(0xFF232838), lift: 0);
    canvas.drawCircle(
      lens,
      h * .16,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-.4, -.4),
          colors: [Color(0xFF7FB6E8), Color(0xFF2C3D63)],
        ).createShader(Rect.fromCircle(center: lens, radius: h * .16)),
    );
    canvas.drawCircle(
      lens.translate(-h * .06, -h * .06),
      h * .045,
      Paint()..color = Colors.white.withValues(alpha: .8),
    );
    final flash = Rect.fromLTWH(
      _camera.left + w * .1,
      _camera.top + h * .1,
      w * .2,
      h * .16,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(flash, Radius.circular(h * .04)),
      Paint()
        ..color = Color.lerp(const Color(0xFFC9D0DA), Colors.white, _flash)!,
    );
    look.recess(
      canvas,
      pill(
        Rect.fromCenter(
          center: _slot.translate(0, -h * .04),
          width: _print * 1.1,
          height: h * .05,
        ),
      ),
    );
  }

  void _drawPhoto(Canvas canvas, _Photo photo) {
    final w = _print, h = _print * 1.2;
    canvas.save();
    if (photo.out < 1) {
      // Still sliding out of the slot, so it's cut off at the top.
      canvas.clipRect(
        Rect.fromLTRB(
          0,
          _slot.dy - _camera.height * .04,
          size.width,
          size.height,
        ),
      );
    }
    canvas.translate(photo.at.dx, photo.at.dy);
    canvas.rotate(photo.angle);
    final card = Rect.fromCenter(center: Offset.zero, width: w, height: h);
    look.solid(
      canvas,
      Path()..addRect(card),
      const Color(0xFFFDFBF5),
      lift: _holding.containsValue(photo) ? 10 : 4,
    );
    final window = Rect.fromLTWH(
      card.left + w * .07,
      card.top + w * .07,
      w * .86,
      w * .86,
    );
    canvas.save();
    canvas.clipRect(window);
    _drawScene(canvas, window, photo.scene);
    // Undeveloped, it's a dark grey that clears.
    canvas.drawRect(
      window,
      Paint()
        ..color = const Color(0xFF3B3F4A)
            .withValues(alpha: 1 - Curves.easeIn.transform(photo.ready)),
    );
    canvas.restore();
    canvas.restore();
  }

  void _drawScene(Canvas canvas, Rect box, int scene) {
    final c = box.center, s = box.width;
    final sky = [
      look.color(4),
      look.color(5),
      look.color(1),
      look.color(4),
      look.color(2),
      look.color(0),
    ][scene];
    canvas.drawRect(box, Paint()..color = Color.lerp(sky, Colors.white, .45)!);
    final ground = Paint()..color = shade(look.color(3), -.05);
    switch (scene) {
      case 0: // Hills and the sun.
        canvas.drawCircle(
          c + Offset(s * .22, -s * .2),
          s * .14,
          Paint()..color = look.color(2),
        );
        canvas.drawOval(
          Rect.fromCenter(
            center: c + Offset(-s * .2, s * .5),
            width: s * 1.2,
            height: s * .7,
          ),
          ground,
        );
        canvas.drawOval(
          Rect.fromCenter(
            center: c + Offset(s * .35, s * .55),
            width: s,
            height: s * .6,
          ),
          Paint()..color = shade(look.color(3), -.2),
        );
      case 1: // A smiling face.
        canvas.drawCircle(c, s * .32, Paint()..color = look.color(2));
        final dark = Paint()..color = const Color(0xFF3A2F45);
        canvas.drawCircle(c + Offset(-s * .11, -s * .07), s * .04, dark);
        canvas.drawCircle(c + Offset(s * .11, -s * .07), s * .04, dark);
        canvas.drawArc(
          Rect.fromCircle(center: c, radius: s * .18),
          .4,
          pi - .8,
          false,
          stroke(s * .035, const Color(0xFF3A2F45)),
        );
      case 2: // A flower.
        canvas.drawLine(
          c,
          c + Offset(0, s * .5),
          stroke(s * .05, look.color(3)),
        );
        canvas.drawPath(
          Emblem.flower.at(c, s * .3),
          Paint()..color = look.color(0),
        );
        canvas.drawCircle(c, s * .12, Paint()..color = look.color(2));
      case 3: // A boat on the sea.
        canvas.drawRect(
          Rect.fromLTRB(box.left, c.dy + s * .12, box.right, box.bottom),
          Paint()..color = shade(look.color(4), -.1),
        );
        canvas.drawPath(
          Path()..addPolygon([
            c + Offset(-s * .22, s * .05),
            c + Offset(s * .22, s * .05),
            c + Offset(s * .15, s * .16),
            c + Offset(-s * .15, s * .16),
          ], true),
          Paint()..color = look.color(0),
        );
        canvas.drawPath(
          Path()..addPolygon([
            c + Offset(0, -s * .3),
            c + Offset(0, s * .02),
            c + Offset(s * .2, s * .02),
          ], true),
          Paint()..color = Colors.white,
        );
      case 4: // A cat.
        final fur = Paint()..color = look.color(1);
        canvas.drawCircle(c + Offset(0, s * .05), s * .26, fur);
        for (final side in const [-1, 1]) {
          canvas.drawPath(
            Path()..addPolygon([
              c + Offset(side * s * .25, -s * .06),
              c + Offset(side * s * .22, -s * .32),
              c + Offset(side * s * .05, -s * .18),
            ], true),
            fur,
          );
        }
        final dark = Paint()..color = const Color(0xFF3A2F45);
        canvas.drawCircle(c + Offset(-s * .09, 0), s * .03, dark);
        canvas.drawCircle(c + Offset(s * .09, 0), s * .03, dark);
      default: // Stars at night.
        canvas.drawRect(box, Paint()..color = const Color(0xFF2B2F5E));
        canvas.drawPath(
          Emblem.moon.at(c + Offset(-s * .15, -s * .1), s * .2),
          Paint()..color = look.color(2),
        );
        for (var i = 0; i < 6; i++) {
          canvas.drawPath(
            Emblem.star.at(
              box.topLeft +
                  Offset(
                    s * (.15 + (i * 37 % 70) / 100),
                    s * (.15 + (i * 53 % 70) / 100),
                  ),
              s * .05,
            ),
            Paint()..color = Colors.white,
          );
        }
    }
  }
}
