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

/// Frames with real pauses between, so that vibrations close together in a
/// toy's time aren't merged by the real clock.
Future<void> slowFrames(WidgetTester tester, int count) async {
  for (var i = 0; i < count; i += 4) {
    await frames(tester, 4);
    await realPause(tester);
  }
}

Future<void> closeToy(WidgetTester tester) async {
  tester.state<NavigatorState>(find.byType(Navigator)).pop();
  await frames(tester, 40);
}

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
      // Feel along each wall one way, then back, as a person might. Every
      // other time round, start the other way: a ball held against a bar
      // sometimes needs leading the long way round.
      const inside = [.75, .56, .36, .12];
      for (var i = 0; i < 32000 && !finished(); i++) {
        final turn = i % 1600 < 800 ? i % 1600 : 1600 - i % 1600;
        final way = i ~/ 6400 % 2 == 1 ? -1 : 1;
        await finger.moveTo(
          area.center +
              Offset.fromDirection(
                way * turn * pi / 190,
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

  testWidgets('the gear stick goes into every gear, even with a wobbly hand', (
    tester,
  ) async {
    final buzzes = useFakeDevice(tester);
    for (final screen in ['phone', 'phone sideways']) {
      await pumpApp(tester, screens[screen]!);
      await openToy(tester, Toy.gearStick);
      final area = stage(tester, Toy.gearStick);
      final tall = area.height >= area.width;
      final half = min(area.width * .34, area.height * (tall ? .22 : .34));
      var at = Offset.zero;
      for (final (column, end) in const [
        (-1, -1),
        (-1, 1),
        (0, -1),
        (0, 1),
        (1, -1),
        (1, 1),
      ]) {
        final finger = await tester.startGesture(area.center);
        // Back to the middle, across with a wobble, then into the gear.
        for (var i = 0; i < 10; i++) {
          await finger.moveBy(Offset(0, -at.dy * half / 10));
        }
        for (var i = 0; i < 12; i++) {
          await finger.moveBy(
            Offset((column - at.dx) * half / 12, i.isEven ? 3 : -3),
          );
        }
        await realPause(tester);
        buzzes.clear();
        for (var i = 0; i < 10; i++) {
          await finger.moveBy(Offset(i.isEven ? 2 : -2, end * half * .11));
        }
        await finger.up();
        await frames(tester, 60);
        expect(
          buzzes.any((buzz) => buzz.contains('heavy')),
          isTrue,
          reason: '$screen, gear at $column, $end',
        );
        at = Offset(column.toDouble(), end.toDouble());
      }
      await closeToy(tester);
    }
  });

  testWidgets('the digger can fill the truck', (tester) async {
    final buzzes = useFakeDevice(tester);
    for (final screen in ['phone', 'phone sideways', 'tablet']) {
      await pumpApp(tester, screens[screen]!);
      await openToy(tester, Toy.digger);
      final area = stage(tester, Toy.digger);
      final tall = area.height >= area.width;
      final scene = tall ? area.width : area.width - 170;
      final unit = min(scene / 6.7, area.height * (tall ? .13 : .17));
      final ground = tall ? area.height * .5 : area.height * .58;
      Rect slot(int i) {
        if (!tall) {
          final x = area.width - (i == 0 ? 120 : 50);
          return Rect.fromLTRB(
            x - 13,
            area.height * .14,
            x + 13,
            area.height * .86,
          );
        }
        final top = ground + unit * 2, bottom = area.height - 24;
        return Rect.fromCenter(
          center: Offset(area.width * (i == 0 ? .3 : .7), (top + bottom) / 2),
          width: 26,
          height: min(bottom - top, 260),
        );
      }

      final lever = [.5, .6];
      Future<void> pull(int i, double to, int wait) async {
        final box = slot(i);
        final finger = await tester.startGesture(
          area.topLeft +
              Offset(
                box.center.dx,
                box.bottom - 20 - (box.height - 40) * lever[i],
              ),
        );
        for (var k = 0; k < 10; k++) {
          await finger.moveBy(
            Offset(0, -(to - lever[i]) * (box.height - 40) / 10),
          );
        }
        lever[i] = to;
        await frames(tester, wait);
        await finger.up();
        await frames(tester, 30);
      }

      buzzes.clear();
      bool gone() => buzzes.any((buzz) => buzz.contains('medium'));
      for (var load = 0; load < 4 && !gone(); load++) {
        await pull(1, 0, 40);
        await pull(0, 0, 120);
        await pull(1, 1, 90);
        await pull(0, 1, 150);
        await pull(1, 0, 90);
        await frames(tester, 90);
      }
      expect(gone(), isTrue, reason: 'the truck drove off on a $screen');
      await closeToy(tester);
    }
  });

  testWidgets('a longer, quicker flick skips a stone further', (tester) async {
    final buzzes = useFakeDevice(tester);
    await pumpApp(tester, screens['phone']!);
    await openToy(tester, Toy.skipping);
    final area = stage(tester, Toy.skipping);
    Future<int> splashes(Offset flick, int milliseconds) async {
      await frames(tester, 120);
      await tester.timedDragFrom(
        area.bottomCenter.translate(0, -40),
        flick,
        Duration(milliseconds: milliseconds),
      );
      buzzes.clear();
      await slowFrames(tester, 360);
      return buzzes.length;
    }

    final gentle = await splashes(const Offset(0, -60), 500);
    final strong = await splashes(Offset(0, -area.height * .45), 150);
    expect(gentle, inInclusiveRange(2, 4));
    expect(strong, greaterThan(gentle + 2));
  });

  testWidgets('every sale opens the drawer and drops the money in', (
    tester,
  ) async {
    final buzzes = useFakeDevice(tester);
    await pumpApp(tester, screens['phone']!);
    await openToy(tester, Toy.register);
    final area = stage(tester, Toy.register);
    final w = min(area.width * .9, area.height * .62);
    final h = min(area.height * .62, w * 1.05);
    final body = Rect.fromCenter(
      center: Offset(area.width / 2, area.height * .06 + h * .58),
      width: w,
      height: h,
    );
    final pad = Rect.fromLTRB(
      body.left + w * .08,
      body.top + h * .36,
      body.right - w * .08,
      body.bottom - h * .06,
    );
    final key = min(pad.width / 4.3, pad.height / 4.3);
    final gap = min(pad.width - key * 4, pad.height - key * 4) / 3;
    final sale = area.topLeft + Offset(pad.right - key / 2, pad.center.dy);
    final tray = Rect.fromLTRB(
      body.left + w * .03,
      body.bottom,
      body.right - w * .03,
      min(area.height - 10, body.bottom + h * .75),
    );
    final out = tray.height * .92;
    final drawer =
        area.topLeft + Offset(tray.center.dx, tray.top + out * .62 + key * .3);

    Future<(int, int)> ring(String amount) async {
      for (final digit in amount.split('')) {
        final i = '7894561230'.indexOf(digit);
        final row = i ~/ 3, column = i == 9 ? 1 : i % 3;
        await tester.tapAt(
          area.topLeft +
              Offset(
                pad.left + column * (key + gap) + key / 2,
                pad.top + row * (key + gap) + key / 2,
              ),
        );
        await frames(tester, 6);
      }
      await realPause(tester);
      buzzes.clear();
      await tester.tapAt(sale);
      // A drawer that's already out springs open again within a few frames.
      for (var i = 0; i < 12; i++) {
        await frames(tester, 1);
        await realPause(tester);
      }
      await slowFrames(tester, 68);
      return (
        buzzes.where((buzz) => buzz.contains('heavy')).length,
        buzzes.where((b) => b.contains('light') || b.contains('tick')).length,
      );
    }

    final (opened, money) = await ring('135');
    expect(opened, 2, reason: 'the key, then the drawer opening');
    expect(money, greaterThan(1));
    // Push it shut, wait until the till is still, then ring up a sale.
    final shove = await tester.startGesture(drawer);
    for (var i = 0; i < 14; i++) {
      await shove.moveBy(Offset(0, -out * .08));
    }
    await shove.up();
    await frames(tester, 90);
    expect(tester.binding.hasScheduledFrame, isFalse, reason: 'at rest');
    for (final digit in [5, 8]) {
      final row = '7894561230'.indexOf('$digit') ~/ 3;
      await tester.tapAt(
        area.topLeft +
            Offset(
              pad.left + 1 * (key + gap) + key / 2,
              pad.top + row * (key + gap) + key / 2,
            ),
      );
    }
    await frames(tester, 90);
    final rested = await ring('');
    expect(rested.$1, 2, reason: 'the key, then the drawer opening');
    expect(rested.$2, greaterThan(1), reason: 'the 58 cents drops in');
    // Again with the drawer still out.
    expect((await ring('1200')).$1, 2);
    // A drawer half pushed in, and still held, opens all the way.
    final hand = await tester.startGesture(drawer);
    for (var i = 0; i < 5; i++) {
      await hand.moveBy(Offset(0, -out * .08));
    }
    await frames(tester, 10);
    expect((await ring('')).$1, 2);
    await hand.up();
    await frames(tester, 60);
  });

  testWidgets('a ten-number call rings, answers and plays a tune', (
    tester,
  ) async {
    final buzzes = useFakeDevice(tester);
    await pumpApp(tester, screens['phone']!);
    await openToy(tester, Toy.rotaryPhone);
    final area = stage(tester, Toy.rotaryPhone);
    final r = min(area.width * .4, area.height * .3);
    final center = area.topLeft + Offset(area.width / 2, area.height * .58);
    Future<List<String>> call(String number) async {
      for (final (i, digit) in number.split('').map(int.parse).indexed) {
        final home = pi / 3 - ((digit == 0 ? 10 : digit) + 1) * pi / 6.4;
        final finger = await tester.startGesture(
          center + Offset.fromDirection(home, r * .78),
        );
        for (var a = home; a < pi / 3 + .1; a += .05) {
          await finger.moveTo(center + Offset.fromDirection(a, r * .78));
        }
        // Listen from the moment the last number is let go.
        if (i == number.length - 1) {
          await realPause(tester);
          buzzes.clear();
        }
        await finger.up();
        if (i < number.length - 1) await frames(tester, 72);
      }
      await slowFrames(tester, 660);
      return [...buzzes];
    }

    // The dial coming to rest, then the other end picking up.
    final tune = await call('2125551234');
    expect(tune.where((buzz) => buzz.contains('medium')), hasLength(2));
    expect(tune.length, greaterThanOrEqualTo(16));
    final busy = await call('5555550123');
    expect(busy.where((buzz) => buzz.contains('tick')), hasLength(6));
    expect(busy.where((buzz) => buzz.contains('medium')), hasLength(1));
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
