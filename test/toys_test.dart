import 'dart:math';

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

/// Tests run faster than real time, but vibrations are limited by the clock.
Future<void> realPause(WidgetTester tester) => tester.runAsync(
  () => Future<void>.delayed(const Duration(milliseconds: 40)),
);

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

  testWidgets('popping a bubble leaves the wand where it was', (tester) async {
    useFakeDevice(tester);
    final settings = await pumpApp(tester, screens['phone']!);
    settings.calm = true;
    await openToy(tester, Toy.bubbleWand);
    final area = stage(tester, Toy.bubbleWand);
    Future<List<int>> poke(Offset at) async {
      final finger = await tester.startGesture(at);
      // A finger is never perfectly still.
      await finger.moveBy(const Offset(3, 2));
      await finger.moveBy(const Offset(-2, 1));
      await finger.up();
      await frames(tester, 1500);
      return picture(tester);
    }

    final before = await poke(
      area.topLeft + Offset(area.width * .48, area.height * .34),
    );
    expect(await poke(area.center.translate(90, 90)), isNot(before));
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await frames(tester, 40);
    await openToy(tester, Toy.bubbleWand);
    await tester.tapAt(
      area.topLeft + Offset(area.width * .22, area.height * .2),
    );
    await frames(tester, 1500);
    expect(await picture(tester), before);
  });

  testWidgets('kinetic sand can be molded and sliced', (tester) async {
    useFakeDevice(tester);
    await pumpApp(tester, screens['phone']!);
    await openToy(tester, Toy.kinetic);
    final area = stage(tester, Toy.kinetic);
    await tester.tapAt(area.topLeft.translate(20, 20));
    var last = await picture(tester);
    for (final x in [-36.0, 36.0, 108.0, -108.0]) {
      await tester.tapAt(area.bottomCenter.translate(x, -40));
      await frames(tester, 40);
      final molded = await picture(tester);
      expect(molded, isNot(last));
      await tester.timedDragFrom(
        Offset(area.left + 10, area.center.dy),
        Offset(area.width - 20, 30),
        const Duration(milliseconds: 200),
      );
      await frames(tester, 120);
      last = await picture(tester);
      expect(last, isNot(molded));
    }
  });

  testWidgets('a circle maze can always be finished', (tester) async {
    final buzzes = useFakeDevice(tester);
    await pumpApp(tester, screens['phone']!);
    for (var round = 0; round < 6; round++) {
      await openToy(tester, Toy.maze);
      final area = stage(tester, Toy.maze);
      buzzes.clear();
      bool finished() => buzzes.any((buzz) => buzz.contains('heavy'));
      final finger = await tester.startGesture(area.center.translate(50, 0));
      // Feel along each wall one way, then back, as a person might.
      const inside = [.75, .56, .36, .12];
      for (var i = 0; i < 32000 && !finished(); i++) {
        final turn = i % 1600 < 800 ? i % 1600 : 1600 - i % 1600;
        await finger.moveTo(
          area.center +
              Offset.fromDirection(
                turn * pi / 190,
                area.width * .46 * inside[i ~/ 1600 % 4],
              ),
        );
        await frames(tester, 1);
      }
      await finger.up();
      expect(finished(), isTrue, reason: 'maze ${round + 1}');
      tester.state<NavigatorState>(find.byType(Navigator)).pop();
      await frames(tester, 40);
    }
  });

  testWidgets('a ping pong rally lasts while the paddle is held', (
    tester,
  ) async {
    useFakeDevice(tester);
    await pumpApp(tester, screens['phone']!);
    await openToy(tester, Toy.pingPong);
    final area = stage(tester, Toy.pingPong);
    final finger = await tester.startGesture(
      area.bottomCenter.translate(0, -60),
    );
    await frames(tester, 1200);
    expect(tester.binding.transientCallbackCount, greaterThan(0));
    await finger.up();
    await frames(tester, 300);
    expect(tester.binding.transientCallbackCount, 0);
  });

  testWidgets('a flick up scores in Hoops, gentle or hard', (tester) async {
    final buzzes = useFakeDevice(tester);
    for (final screen in ['phone', 'phone sideways', 'tablet']) {
      await pumpApp(tester, screens[screen]!);
      for (final (strength, aside) in const [
        (.1, 0.0),
        (.2, 14.0),
        (.3, -20.0),
      ]) {
        await openToy(tester, Toy.hoops);
        final area = stage(tester, Toy.hoops);
        await realPause(tester);
        buzzes.clear();
        await tester.timedDragFrom(
          area.center.translate(0, area.height * .3),
          Offset(aside * strength, -area.height * strength),
          const Duration(milliseconds: 100),
        );
        await frames(tester, 240);
        expect(
          buzzes.any((buzz) => buzz.contains('heavy')),
          isTrue,
          reason: '$screen, strength $strength',
        );
        tester.state<NavigatorState>(find.byType(Navigator)).pop();
        await frames(tester, 40);
      }
    }
  });

  testWidgets('every strong throw knocks down pins', (tester) async {
    final buzzes = useFakeDevice(tester);
    for (final screen in ['phone', 'phone sideways']) {
      await pumpApp(tester, screens[screen]!);
      await openToy(tester, Toy.bowling);
      final area = stage(tester, Toy.bowling);
      for (var turn = 0; turn < 6; turn++) {
        await realPause(tester);
        buzzes.clear();
        await tester.timedDragFrom(
          area.center,
          area.height > area.width
              ? Offset(turn * 8 - 20, -220)
              : Offset(220, turn * 8 - 20),
          const Duration(milliseconds: 100),
        );
        await frames(tester, 90);
        expect(
          buzzes.any((buzz) => buzz.contains('heavy')),
          isTrue,
          reason: 'throw ${turn + 1} on a $screen',
        );
        // Then it always gets ready for another go.
        await frames(tester, 420);
        expect(tester.binding.transientCallbackCount, 0);
      }
      tester.state<NavigatorState>(find.byType(Navigator)).pop();
      await frames(tester, 40);
    }
  });

  testWidgets('the pinball always comes back', (tester) async {
    useFakeDevice(tester);
    await pumpApp(tester, screens['phone']!);
    await openToy(tester, Toy.pinball);
    final area = stage(tester, Toy.pinball);
    for (var ball = 0; ball < 12; ball++) {
      await tester.tapAt(area.center.translate(ball.isEven ? 60 : -60, 0));
      for (var second = 0; second < 90; second++) {
        if (tester.binding.transientCallbackCount == 0) break;
        await frames(tester, 60);
      }
      expect(tester.binding.transientCallbackCount, 0, reason: 'ball $ball');
    }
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
