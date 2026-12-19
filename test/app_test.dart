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
    for (final choice in ['Pastel sounds', 'Strong']) {
      await tester.ensureVisible(find.text(choice));
      await frames(tester, 20);
      await tester.tap(find.text(choice));
      await frames(tester, 20);
    }

    final reloaded = await Settings.load();
    expect(reloaded.look, Look.retro);
    expect(reloaded.buzz, BuzzLevel.strong);
    expect(reloaded.soundPack, Look.pastel);
    expect(reloaded.sound, isTrue);
  });

  testWidgets('sounds follow the look until one is picked', (tester) async {
    useFakeDevice(tester);
    final settings = await Settings.load();
    settings.look = Look.neon;
    expect(settings.sounds, Look.neon);
    settings.soundPack = Look.retro;
    expect(settings.sounds, Look.retro);
    settings.soundPack = null;
    expect(settings.sounds, Look.neon);
  });

  testWidgets('turning vibration off really stops it', (tester) async {
    final buzzes = useFakeDevice(tester);
    final settings = await pumpApp(tester, screens['phone']!);
    settings.buzz = BuzzLevel.off;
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

  test('tilt points the right way however the screen is turned', () {
    // Each case is a phone held upright, so "up" must come out as +y.
    // Turned counterclockwise, Android reports rotation 1 and the phone's own
    // x axis points at the ceiling. Clockwise is rotation 3, and its x axis
    // points at the floor.
    const held = [(0.0, 9.8, 0), (9.8, 0.0, 1), (0.0, -9.8, 2), (-9.8, 0.0, 3)];
    for (final (x, y, rotation) in held) {
      final up = toScreen(x, y, 0, rotation);
      expect((up.x.abs(), up.y), (0.0, 9.8), reason: 'rotation $rotation');
    }
    // Lowering the right-hand edge must always come out as -x.
    const tipped = [
      (-5.0, 0.0, 0),
      (0.0, 5.0, 1),
      (5.0, 0.0, 2),
      (0.0, -5.0, 3),
    ];
    for (final (x, y, rotation) in tipped) {
      expect(toScreen(x, y, 8, rotation).x, -5, reason: 'rotation $rotation');
    }
  });
}
