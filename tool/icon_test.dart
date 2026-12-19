// Draws the app icon at every size:
//   flutter test tool/icon_test.dart
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zipplepop/core/look.dart';

const look = Look.candy;

void backdrop(Canvas canvas, Size size) {
  final box = Offset.zero & size;
  canvas.drawRect(
    box,
    Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFFF7DB6), Color(0xFF9A6BFF), Color(0xFF36B3FF)],
      ).createShader(box),
  );
}

/// An open zipper with a bubble popping out, in a 100 x 100 space.
void art(Canvas canvas, {bool silhouette = false}) {
  final white = Paint()..color = Colors.white;
  void shape(Path path, Color color) => silhouette
      ? canvas.drawPath(path, white)
      : look.solid(canvas, path, color, lift: 2);

  if (!silhouette) {
    canvas.save();
    canvas.clipPath(
      Path()..addPolygon(const [
        Offset(20, 12),
        Offset(80, 12),
        Offset(50, 66),
      ], true),
    );
    for (var i = 0; i < 6; i++) {
      canvas.drawRect(
        Rect.fromLTWH(0, 12 + i * 9, 100, 9.5),
        Paint()..color = look.color(i),
      );
    }
    canvas.restore();
  }
  for (final side in const [-1.0, 1.0]) {
    for (var i = 0; i < 6; i++) {
      canvas.save();
      canvas.translate(50 + side * (30 - i * 5), 14 + i * 9.0);
      canvas.rotate(side * .5);
      canvas.drawPath(
        pill(Rect.fromCenter(center: Offset.zero, width: 12, height: 5)),
        white,
      );
      canvas.restore();
    }
  }
  shape(disc(const Offset(50, 25), 13), look.color(2));
  shape(
    pill(
      Rect.fromCenter(center: const Offset(50, 66), width: 25, height: 21),
      8,
    ),
    look.color(0),
  );
  shape(
    Path()
      ..fillType = PathFillType.evenOdd
      ..addPath(
        pill(
          Rect.fromCenter(center: const Offset(50, 81), width: 13, height: 27),
        ),
        Offset.zero,
      )
      ..addPath(disc(const Offset(50, 88), 3), Offset.zero),
    look.color(1),
  );
}

Future<void> write(
  String path,
  double pixels,
  void Function(Canvas, Size) draw, {
  bool opaque = false,
}) async {
  final recorder = ui.PictureRecorder();
  draw(Canvas(recorder), Size.square(pixels));
  final image = await recorder.endRecording().toImage(
    pixels.round(),
    pixels.round(),
  );
  final png = await image.toByteData(format: ui.ImageByteFormat.png);
  final file = File(path);
  await file.create(recursive: true);
  await file.writeAsBytes(png!.buffer.asUint8List());
}

void main() {
  testWidgets('draw icons', (tester) async {
    debugDisableShadows = false;
    await tester.runAsync(() async {
      void Function(Canvas, Size) placed(
        double scale, {
        bool back = false,
        bool silhouette = false,
      }) => (canvas, size) {
        if (back) backdrop(canvas, size);
        canvas.translate(
          size.width * (1 - scale) / 2,
          size.height * (1 - scale) / 2,
        );
        canvas.scale(size.width * scale / 100);
        art(canvas, silhouette: silhouette);
      };
      final full = placed(.84, back: true);

      const android = 'android/app/src/main/res';
      const densities = {
        'mdpi': 1.0,
        'hdpi': 1.5,
        'xhdpi': 2.0,
        'xxhdpi': 3.0,
        'xxxhdpi': 4.0,
      };
      for (final MapEntry(key: name, value: scale) in densities.entries) {
        final folder = '$android/mipmap-$name';
        await write('$folder/ic_launcher.png', 48 * scale, full);
        // Launchers may crop adaptive icons to the middle two thirds.
        await write(
          '$folder/ic_launcher_foreground.png',
          108 * scale,
          placed(.54),
        );
        await write(
          '$folder/ic_launcher_monochrome.png',
          108 * scale,
          placed(.54, silhouette: true),
        );
        await write(
          '$folder/ic_launcher_background.png',
          108 * scale,
          backdrop,
        );
      }

      const ios = 'ios/Runner/Assets.xcassets/AppIcon.appiconset';
      final contents = jsonDecode(
        await File('$ios/Contents.json').readAsString(),
      ) as Map<String, Object?>;
      for (final entry in (contents['images']! as List).cast<Map>()) {
        final name = entry['filename'] as String?;
        if (name == null) continue;
        final points = double.parse((entry['size'] as String).split('x').first);
        final scale = double.parse(
          (entry['scale'] as String? ?? '1x').replaceAll('x', ''),
        );
        await write('$ios/$name', points * scale, full);
      }
      for (final size in [192.0, 512.0]) {
        await write('web/icons/Icon-${size.round()}.png', size, full);
        await write('web/icons/Icon-maskable-${size.round()}.png', size, full);
      }
      await write('web/favicon.png', 32, full);
      await write('docs/icon.png', 512, full);
    });
    debugDisableShadows = true;
  });
}
