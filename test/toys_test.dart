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
}
