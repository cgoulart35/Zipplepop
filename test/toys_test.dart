import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zipplepop/core/look.dart';
import 'package:zipplepop/screens/toy_screen.dart';
import 'package:zipplepop/toys/catalog.dart';

import 'support.dart';

Future<void> openToy(WidgetTester tester, Toy toy) async {
  tester
      .state<NavigatorState>(find.byType(Navigator))
      .push(MaterialPageRoute<void>(builder: (_) => ToyScreen(toy: toy)))
      .ignore();
  await frames(tester, 40);
}

Rect stage(WidgetTester tester, Toy toy) =>
    tester.getRect(find.byKey(ValueKey(toy)));

void main() {
  for (final toy in Toy.values) {
    for (final MapEntry(key: name, value: size) in screens.entries) {
      testWidgets('${toy.title} survives rough play on a $name', (
        tester,
      ) async {
        useFakeDevice(tester);
        await pumpApp(tester, size);
        await openToy(tester, toy);
        final area = stage(tester, toy);
        for (final at in [
          area.center,
          area.center.translate(0, area.height * .2),
          area.topLeft.translate(30, 30),
        ]) {
          await tester.flingFrom(at, const Offset(60, 140), 2500);
          await frames(tester, 20);
        }
        final one = await tester.startGesture(area.center);
        final two = await tester.startGesture(area.center.translate(40, 30));
        await one.moveBy(const Offset(900, -900));
        await two.moveBy(const Offset(-900, 900));
        await frames(tester, 5);
        await one.up();
        await two.cancel();
        await frames(tester, 60);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('${toy.title} vibrates, then comes to rest', (tester) async {
      final buzzes = useFakeDevice(tester);
      await pumpApp(tester, screens['phone']!);
      await openToy(tester, toy);
      final area = stage(tester, toy);
      buzzes.clear();
      await tester.timedDragFrom(
        switch (toy) {
          // Aim at something to grab, since these toys have empty space.
          Toy.cradle => area.center.translate(0, 127),
          Toy.marbles =>
            area.topLeft + Offset(area.width * .2, area.height * .2),
          Toy.switchboard =>
            area.topLeft + Offset(area.width * .15, area.height * .17),
          _ => area.center.translate(60, 0),
        },
        const Offset(90, 170),
        const Duration(milliseconds: 120),
      );
      await frames(tester, 30);
      expect(buzzes, isNotEmpty);
      // A toy that never stops animating would drain the battery.
      for (var second = 0; second < 180; second++) {
        if (tester.binding.transientCallbackCount == 0) return;
        await frames(tester, 60);
      }
      fail('${toy.title} never came to rest');
    });

    testWidgets('${toy.title} works in every look', (tester) async {
      useFakeDevice(tester);
      final settings = await pumpApp(tester, screens['phone']!);
      await openToy(tester, toy);
      for (final look in Look.values) {
        settings.look = look;
        await frames(tester, 30);
        expect(tester.takeException(), isNull);
      }
    });
  }

  Future<List<int>> picture(WidgetTester tester) async {
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byType(RepaintBoundary).first,
    );
    return (await tester.runAsync(() async {
      final image = await boundary.toImage();
      return (await image.toByteData())!.buffer.asUint8List();
    }))!;
  }

  testWidgets('Sand can be smoothed out', (tester) async {
    useFakeDevice(tester);
    await pumpApp(tester, screens['phone']!);
    await openToy(tester, Toy.sand);
    final area = stage(tester, Toy.sand);
    Future<void> rake() => tester.dragFrom(
      area.topLeft + Offset(area.width * .6, area.height * .75),
      const Offset(90, 60),
    );
    Future<void> smooth() async {
      await tester.tapAt(area.bottomCenter.translate(0, -40));
      await frames(tester, 120);
    }

    await rake();
    await smooth();
    final clean = await picture(tester);
    await rake();
    await frames(tester, 5);
    expect(await picture(tester), isNot(clean));
    await smooth();
    expect(await picture(tester), clean);
  });

  testWidgets('calm motion makes a wobble settle sooner', (tester) async {
    Future<int> wobble({required bool calm}) async {
      useFakeDevice(tester);
      final settings = await pumpApp(tester, screens['phone']!);
      settings.calm = calm;
      await openToy(tester, Toy.coil);
      await tester.dragFrom(
        stage(tester, Toy.coil).center,
        const Offset(0, 150),
      );
      var count = 0;
      while (tester.binding.transientCallbackCount > 0) {
        await frames(tester, 1);
        count++;
      }
      tester.state<NavigatorState>(find.byType(Navigator)).pop();
      await frames(tester, 40);
      return count;
    }

    final lively = await wobble(calm: false);
    expect(await wobble(calm: true), lessThan(lively * .6));
  });

  testWidgets('a seat belt clicks in, holds, and lets go', (tester) async {
    useFakeDevice(tester);
    await pumpApp(tester, screens['phone']!);
    await openToy(tester, Toy.belt);
    final area = stage(tester, Toy.belt);
    final open = await picture(tester);
    await tester.dragFrom(area.center, Offset(0, area.height * .8));
    await frames(tester, 120);
    final locked = await picture(tester);
    expect(locked, isNot(open));
    await tester.dragFrom(area.center, const Offset(0, -200));
    await frames(tester, 120);
    expect(await picture(tester), locked);
    await tester.tapAt(area.bottomCenter.translate(0, -area.height * .2));
    await frames(tester, 120);
    expect(await picture(tester), isNot(locked));
  });

  testWidgets('the hint goes away on first touch', (tester) async {
    useFakeDevice(tester);
    await pumpApp(tester, screens['small phone']!);
    await openToy(tester, Toy.gears);
    double opacity() =>
        tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity)).opacity;
    expect(opacity(), 1);
    await tester.tapAt(stage(tester, Toy.gears).center);
    await frames(tester, 2);
    expect(opacity(), 0);
  });

  testWidgets('Magnet needles follow a finger', (tester) async {
    useFakeDevice(tester);
    await pumpApp(tester, screens['phone']!);
    await openToy(tester, Toy.magnet);
    final area = stage(tester, Toy.magnet);
    Future<List<int>> hold(Offset at) async {
      final finger = await tester.startGesture(at);
      await frames(tester, 90);
      await finger.up();
      await frames(tester, 300);
      return picture(tester);
    }

    final first = await hold(area.topLeft.translate(50, 50));
    expect(await hold(area.bottomRight.translate(-50, -50)), isNot(first));
  });
}
