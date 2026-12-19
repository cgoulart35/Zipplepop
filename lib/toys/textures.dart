import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/feel.dart';
import '../core/look.dart';
import 'toy_state.dart';

class Textures extends StatefulWidget {
  const Textures({super.key});

  @override
  State<Textures> createState() => _TexturesState();
}

/// Each material is a pattern of vibrations laid out along the finger's path.
enum _Material {
  corduroy('Corduroy', Buzz.medium, Sfx.zip, 1, .5),
  gravel('Gravel', Buzz.heavy, Sfx.clack, .8, .45),
  sandpaper('Sandpaper', Buzz.light, Sfx.zip, 1.7, .3),
  bumps('Bumps', Buzz.heavy, Sfx.pop, .8, .5),
  velvet('Velvet', Buzz.tick, Sfx.zip, .5, .15),
  ice('Cracking ice', Buzz.heavy, Sfx.clink, .7, .5);

  const _Material(this.title, this.buzz, this.sound, this.pitch, this.volume);

  final String title;
  final Buzz buzz;
  final Sfx sound;
  final double pitch;
  final double volume;
}

class _TexturesState extends ToyState<Textures> {
  var _patches = <Rect>[];
  var _specks = <List<(Offset, double)>>[];
  final _fingers = <int, Offset>{};
  final _cracks = <(Path, double)>[];

  /// Distance left until the next bump, for the irregular materials.
  double _untilBump = 20;
  (int, int, int) _cell = (-1, 0, 0);

  @override
  String get semanticLabel =>
      'Six materials you can feel through vibration. Slide a finger slowly.';

  @override
  void layout() {
    final columns = size.width > size.height ? 3 : 2;
    final rows = 6 ~/ columns;
    const gap = 14.0;
    final width = (size.width - gap * (columns + 1)) / columns;
    final height = (size.height - gap * (rows + 1)) / rows;
    _patches = [
      for (var i = 0; i < 6; i++)
        Rect.fromLTWH(
          gap + (i % columns) * (width + gap),
          gap + (i ~/ columns) * (height + gap),
          width,
          height,
        ),
    ];
    // Fixed seed, so the pattern doesn't change when the look does.
    final seeded = Random(7);
    _specks = [
      for (final (i, patch) in _patches.indexed)
        [
          for (var n = 0; n < const [0, 46, 150, 0, 0, 0][i]; n++)
            (
              patch.topLeft +
                  Offset(
                    seeded.nextDouble() * patch.width,
                    seeded.nextDouble() * patch.height,
                  ),
              seeded.nextDouble(),
            ),
        ],
    ];
    _cracks.clear();
  }

  @override
  void down(int pointer, Offset at) {
    _fingers[pointer] = at;
    feel.play(Sfx.tick, buzz: Buzz.light, volume: .3);
    wake();
  }

  @override
  void move(int pointer, Offset at, Offset delta, Duration time) {
    _fingers[pointer] = at;
    final index = _patches.indexWhere((patch) => patch.contains(at));
    if (index >= 0) _rub(index, at, delta.distance);
    wake();
  }

  void _rub(int index, Offset at, double distance) {
    final material = _Material.values[index];
    final local = at - _patches[index].topLeft;
    bool entered(int x, int y) {
      final cell = (index, x, y);
      if (cell == _cell) return false;
      _cell = cell;
      return true;
    }

    bool travelled(double shortest, double longest) {
      _untilBump -= distance;
      if (_untilBump > 0) return false;
      _untilBump = shortest + random.nextDouble() * (longest - shortest);
      return true;
    }

    final bump = switch (material) {
      _Material.corduroy => entered(local.dx ~/ 16, 0),
      _Material.bumps => entered(local.dx ~/ 38, local.dy ~/ 38),
      _Material.gravel => travelled(8, 34),
      _Material.sandpaper => travelled(5, 9),
      _Material.velvet => travelled(12, 18),
      _Material.ice => travelled(60, 190),
    };
    if (!bump) return;
    if (material == _Material.ice) _crack(at, _patches[index]);
    // Gravel is uneven, so some stones are smaller than others.
    final small = material == _Material.gravel && random.nextDouble() < .4;
    feel.play(
      material.sound,
      buzz: small ? Buzz.light : material.buzz,
      pitch: material.pitch * (.85 + random.nextDouble() * .3),
      volume: material.volume,
    );
  }

  void _crack(Offset at, Rect patch) {
    final path = Path();
    for (var arm = 0; arm < 4; arm++) {
      var point = at;
      var angle = random.nextDouble() * 2 * pi;
      path.moveTo(point.dx, point.dy);
      for (var i = 0; i < 4; i++) {
        angle += random.nextDouble() - .5;
        point += Offset.fromDirection(angle, 8 + random.nextDouble() * 16);
        path.lineTo(point.dx, point.dy);
      }
    }
    _cracks.add((path, 1.5 + random.nextDouble()));
    if (_cracks.length > 30) _cracks.removeAt(0);
  }

  @override
  void up(int pointer) {
    _fingers.remove(pointer);
    wake();
  }

  @override
  void draw(Canvas canvas) {
    for (final material in _Material.values) {
      final i = material.index;
      final patch = _patches[i];
      final color = look.color(i);
      final shape = pill(patch, 24);
      look.solid(canvas, shape, color);
      canvas.save();
      canvas.clipPath(shape);
      final mark = Paint()
        ..color = look.finish == Finish.glow
            ? color.withValues(alpha: .55)
            : shade(color, -.25).withValues(alpha: .7)
        ..strokeCap = StrokeCap.round;
      switch (material) {
        case _Material.corduroy:
          mark.strokeWidth = 6;
          for (var x = patch.left + 8; x < patch.right; x += 16) {
            canvas.drawLine(
              Offset(x, patch.top),
              Offset(x, patch.bottom),
              mark,
            );
          }
        case _Material.bumps:
          for (var x = patch.left + 19; x < patch.right; x += 38) {
            for (var y = patch.top + 19; y < patch.bottom; y += 38) {
              canvas.drawCircle(Offset(x, y), 11, mark);
            }
          }
        case _Material.gravel || _Material.sandpaper:
          final scale = material == _Material.gravel ? 9.0 : 1.6;
          for (final (at, s) in _specks[i]) {
            canvas.drawCircle(at, scale * (.5 + s * .8), mark);
          }
        case _Material.velvet:
          break;
        case _Material.ice:
          mark
            ..style = PaintingStyle.stroke
            ..color = Colors.white.withValues(alpha: .85);
          for (final (path, width) in _cracks) {
            canvas.drawPath(path, mark..strokeWidth = width);
          }
      }
      for (final finger in _fingers.values) {
        if (!patch.contains(finger)) continue;
        canvas.drawCircle(
          finger,
          46,
          Paint()..color = Colors.white.withValues(alpha: .3),
        );
      }
      canvas.restore();
      final plate = Rect.fromCenter(
        center: patch.bottomCenter - const Offset(0, 24),
        width: min(patch.width - 16, 128),
        height: 30,
      );
      canvas.drawPath(
        pill(plate),
        Paint()..color = look.background.first.withValues(alpha: .88),
      );
      look.label(canvas, material.title, plate.center, 15);
    }
  }
}
