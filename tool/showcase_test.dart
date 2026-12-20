// Saves the pictures used by tool/showcase.sh to build/showcase:
//   flutter test tool/showcase_test.dart
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zipplepop/core/look.dart';
import 'package:zipplepop/core/settings.dart';
import 'package:zipplepop/screens/toy_screen.dart';
import 'package:zipplepop/toys/catalog.dart';

import '../test/support.dart';
import 'gallery_test.dart' show loadFonts;

Future<void> _save(WidgetTester tester, String name, double scale) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byType(RepaintBoundary).first,
  );
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: scale);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    final file = File('build/showcase/$name.png');
    await file.create(recursive: true);
    await file.writeAsBytes(png!.buffer.asUint8List());
  });
}

void main() {
  setUpAll(loadFonts);

  Future<Settings> start(WidgetTester tester) async {
    debugDisableShadows = false;
    useFakeDevice(tester);
    final settings = await pumpApp(tester, screens['phone']!);
    await frames(tester, 5);
    return settings;
  }

  Future<Rect> open(WidgetTester tester, Toy toy) async {
    tester
        .state<NavigatorState>(find.byType(Navigator))
        .push(MaterialPageRoute<void>(builder: (_) => ToyScreen(toy: toy)))
        .ignore();
    await frames(tester, 40);
    return tester.getRect(find.byKey(ValueKey(toy)));
  }

  Future<void> close(WidgetTester tester) async {
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await frames(tester, 40);
  }

  testWidgets('stills', (tester) async {
    final settings = await start(tester);
    for (final look in Look.values) {
      settings.look = look;
      await frames(tester, 3);
      await _save(tester, 'home_${look.name}', 1.5);
      final area = await open(tester, Toy.gears);
      await tester.dragFrom(area.center, const Offset(30, 60));
      await frames(tester, 40);
      await _save(tester, 'gears_${look.name}', 1);
      await close(tester);
    }
    for (final (toy, look) in const [
      (Toy.bubbles, Look.candy),
      (Toy.spinner, Look.neon),
      (Toy.slime, Look.garden),
      (Toy.musicBox, Look.steam),
      (Toy.padlock, Look.retro),
      (Toy.marbleRun, Look.ocean),
    ]) {
      settings.look = look;
      final area = await open(tester, toy);
      await tester.dragFrom(area.center, const Offset(60, 40));
      await frames(tester, 40);
      await _save(tester, 'toy_${toy.name}', 1.5);
      await close(tester);
    }
    debugDisableShadows = true;
  });

  testWidgets('clips', (tester) async {
    final settings = await start(tester);
    var shot = 0;
    // Each clip moves a finger along a path, where t runs from 0 to 1.
    Future<void> clip(
      Toy toy,
      Look look,
      int length,
      Offset Function(double t, Rect area) path, {
      double release = 1,
    }) async {
      settings.look = look;
      final area = await open(tester, toy);
      final finger = await tester.startGesture(path(0, area));
      await frames(tester, 18);
      var down = true;
      for (var i = 1; i <= length; i++) {
        final t = i / length;
        // Three app frames for each picture, which plays at 20 a second.
        for (var step = 1; step <= 3; step++) {
          final at = (i - 1 + step / 3) / length;
          if (down && at < release) {
            await finger.moveTo(
              path(at / release, area),
              timeStamp: Duration(
                milliseconds: ((i * 3 + step) * 16.67).round(),
              ),
            );
          }
          await frames(tester, 1);
        }
        if (down && t >= release) {
          await finger.up();
          down = false;
        }
        await _save(tester, 'clip_${'${shot++}'.padLeft(4, '0')}', 1);
      }
      if (down) await finger.up();
      await close(tester);
    }

    await clip(Toy.bubbles, Look.candy, 34, (t, a) {
      final row = (t * 5).floor();
      final along = t * 5 - row;
      return a.topLeft +
          Offset(
            a.width * (.1 + .8 * (row.isEven ? along : 1 - along)),
            a.height * (.12 + t * .62),
          );
    });
    await clip(
      Toy.spinner,
      Look.neon,
      34,
      (t, a) => a.center + Offset.fromDirection(-2 + t * t * 4, 110),
      release: .25,
    );
    await clip(
      Toy.slime,
      Look.garden,
      34,
      (t, a) =>
          a.center + Offset(sin(t * 2 * pi) * 130, -sin(t * 3 * pi) * 110),
      release: .75,
    );
    await clip(
      Toy.musicBox,
      Look.steam,
      40,
      (t, a) =>
          Offset(a.center.dx, a.top + a.height * .73) +
          Offset.fromDirection(-pi / 2 + t * 4 * pi, 100),
    );
    await clip(
      Toy.gears,
      Look.wood,
      30,
      (t, a) => a.center + Offset.fromDirection(-1.5 + t * 3, 90),
      release: .5,
    );
    await clip(
      Toy.sequins,
      Look.ocean,
      34,
      (t, a) =>
          a.topLeft +
          Offset(
            a.width * (.5 + .42 * sin(t * 5 * pi)),
            a.height * (.1 + t * .8),
          ),
    );
    debugDisableShadows = true;
  });
}
