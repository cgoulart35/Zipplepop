import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zipplepop/core/look.dart';
import 'package:zipplepop/core/motion.dart';
import 'package:zipplepop/core/settings.dart';
import 'package:zipplepop/toys/catalog.dart';

import 'support.dart';

void main() {
  for (final MapEntry(key: name, value: size) in screens.entries) {
    testWidgets('home fits a $name, even with huge text', (tester) async {
      useFakeDevice(tester);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      await pumpApp(tester, size);
      await frames(tester, 5);
      await tester.scrollUntilVisible(find.text(Toy.values.last.title), 200);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a card opens its toy, and next goes to the one after', (
    tester,
  ) async {
    useFakeDevice(tester);
    await pumpApp(tester, screens['phone']!);
    await tester.tap(find.text('Bubbles'));
    await frames(tester, 40);
    await tester.tap(find.byTooltip('Next toy: Zipper'));
    await frames(tester, 10);
    expect(find.byKey(const ValueKey(Toy.zipper)), findsOneWidget);
  });

  testWidgets('settings change the look and are remembered', (tester) async {
    useFakeDevice(tester);
    final settings = await pumpApp(tester, screens['phone']!);
    await tester.tap(find.byTooltip('Looks and settings'));
    await frames(tester, 40);
    await tester.tap(find.text('Retro'));
    await frames(tester, 20);
    expect(settings.look, Look.retro);
    await tester.ensureVisible(find.text('Vibration'));
    await frames(tester, 20);
    await tester.tap(find.text('Vibration'));
    await frames(tester, 20);

    final reloaded = await Settings.load();
    expect(reloaded.look, Look.retro);
    expect(reloaded.haptics, isFalse);
    expect(reloaded.sound, isTrue);
  });

  testWidgets('turning vibration off really stops it', (tester) async {
    final buzzes = useFakeDevice(tester);
    final settings = await pumpApp(tester, screens['phone']!);
    settings.haptics = false;
    await tester.tap(find.text('Bubbles'));
    await frames(tester, 40);
    await tester.tapAt(const Offset(206, 480));
    await frames(tester, 10);
    expect(buzzes, isEmpty);
  });

  group('compass heading', () {
    // A device lying flat, turned clockwise from north by [turn].
    double flat(double turn) => headingFrom(
      (x: 0, y: 0, z: 9.8),
      (x: -20 * sin(turn), y: 20 * cos(turn), z: -40),
    )!;

    test('matches the direction the device faces', () {
      for (final turn in [0.0, pi / 2, -pi / 2, 1.0, -2.5]) {
        expect(flat(turn), closeTo(turn, 1e-9));
      }
    });

    test('is unaffected by tilting the top of the device up', () {
      const tilt = .6;
      final heading = headingFrom(
        (x: 0, y: 9.8 * sin(tilt), z: 9.8 * cos(tilt)),
        (
          x: 0,
          y: 20 * cos(tilt) - 40 * sin(tilt),
          z: -20 * sin(tilt) - 40 * cos(tilt),
        ),
      );
      expect(heading, closeTo(0, 1e-9));
    });

    test('is unknown in free fall', () {
      expect(headingFrom((x: 0, y: 0, z: 0), (x: 0, y: 20, z: -40)), isNull);
    });
  });

  test('sensor axes follow screen rotation', () {
    // Device turned a quarter counterclockwise: its x axis now points up.
    final up = toScreen(9.8, 0, 0, 3);
    expect((up.x, up.y), (0.0, 9.8));
    final other = toScreen(-9.8, 0, 0, 1);
    expect((other.x, other.y), (0.0, 9.8));
  });
}
