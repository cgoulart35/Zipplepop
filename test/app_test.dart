import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zipplepop/core/look.dart';
import 'package:zipplepop/core/motion.dart';
import 'package:zipplepop/core/settings.dart';
import 'package:zipplepop/screens/pocket_screen.dart';
import 'package:zipplepop/toys/catalog.dart';
import 'package:zipplepop/toys/gears.dart';

import 'support.dart';

/// Unfolds a part of the settings.
Future<void> openSection(WidgetTester tester, String title) async {
  await tester.ensureVisible(find.text(title));
  await frames(tester, 20);
  await tester.tap(find.text(title));
  await frames(tester, 30);
}

void main() {
  for (final MapEntry(key: name, value: size) in screens.entries) {
    testWidgets('home fits a $name, even with huge text', (tester) async {
      useFakeDevice(tester);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      await pumpApp(tester, size);
      await frames(tester, 5);
      await tester.scrollUntilVisible(
        find.text(Toy.values.last.title),
        200,
        maxScrolls: Toy.values.length * 4,
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a card opens its toy, and the buttons step through them', (
    tester,
  ) async {
    useFakeDevice(tester);
    await pumpApp(tester, screens['phone']!);
    await tester.tap(find.text('Bubbles'));
    await frames(tester, 40);
    await tester.tap(find.byTooltip('Next toy: Zipper'));
    await frames(tester, 10);
    expect(find.byKey(const ValueKey(Toy.zipper)), findsOneWidget);
    await tester.tap(find.byTooltip('Previous toy: Bubbles'));
    await frames(tester, 10);
    expect(find.byKey(const ValueKey(Toy.bubbles)), findsOneWidget);
    // It goes round, so the last toy comes before the first.
    final last = Toy.values.last;
    await tester.tap(find.byTooltip('Previous toy: ${last.title}'));
    await frames(tester, 10);
    expect(find.byKey(ValueKey(last)), findsOneWidget);
  });

  testWidgets('settings change the look and are remembered', (tester) async {
    useFakeDevice(tester);
    final settings = await pumpApp(tester, screens['phone']!);
    await tester.tap(find.byTooltip('Looks and settings'));
    await frames(tester, 40);
    expect(find.text('Retro'), findsNothing);
    await openSection(tester, 'Look');
    await tester.tap(find.text('Retro'));
    await frames(tester, 20);
    expect(settings.look, Look.retro);
    for (final (section, choice) in [
      ('Sound style', 'Pastel sounds'),
      ('Vibration', 'Strong'),
    ]) {
      await openSection(tester, section);
      final chip = find.widgetWithText(ChoiceChip, choice);
      await tester.ensureVisible(chip);
      await frames(tester, 20);
      await tester.tap(chip);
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

  testWidgets('search finds toys by name or by what they do', (tester) async {
    useFakeDevice(tester);
    final settings = await pumpApp(tester, screens['phone']!);
    await tester.tap(find.byTooltip('Find a toy'));
    await frames(tester, 10);
    final box = find.byType(TextField);
    await tester.enterText(box, 'HEDGE');
    await frames(tester, 5);
    expect(find.text('Hedgehog'), findsOneWidget);
    expect(find.text('Bubbles'), findsNothing);
    // Flytrap says "Snap!" on its card.
    await tester.enterText(box, 'snap');
    await frames(tester, 5);
    expect(find.text('Snap bracelet'), findsOneWidget);
    expect(find.text('Flytrap'), findsOneWidget);
    await tester.enterText(box, 'nothing like this');
    await frames(tester, 5);
    expect(find.text('No toy matches that.'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Back closes the search before it leaves the app.
    await tester.binding.handlePopRoute();
    await frames(tester, 10);
    expect(find.byType(TextField), findsNothing);
    expect(find.text('Bubbles'), findsOneWidget);

    settings.setHidden('hedgehog', true);
    await tester.tap(find.byTooltip('Find a toy'));
    await frames(tester, 10);
    await tester.enterText(find.byType(TextField), 'hedge');
    await frames(tester, 5);
    expect(find.textContaining('Hidden toys are left out'), findsOneWidget);
    await tester.tap(find.byTooltip('Stop searching'));
    await frames(tester, 10);
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('favorites move to the top, and hidden toys disappear', (
    tester,
  ) async {
    useFakeDevice(tester);
    final settings = await pumpApp(tester, screens['phone']!);
    expect(find.text('Favorites'), findsNothing);
    await tester.longPress(find.text('Bubbles'));
    await frames(tester, 10);
    await tester.tap(find.byTooltip('Hide Bubbles'));
    await tester.tap(find.byTooltip('Add Spinner to favorites'));
    await frames(tester, 10);
    await tester.tap(find.byTooltip('Done'));
    await frames(tester, 10);

    expect(find.text('Favorites'), findsOneWidget);
    expect(find.text('Bubbles'), findsNothing);
    expect(
      tester.getTopLeft(find.text('Spinner')).dy,
      lessThan(tester.getTopLeft(find.text('Zipper')).dy),
    );
    expect(Toy.spinner.next(settings), Toy.zipper);
    expect(Toy.values.last.next(settings), Toy.spinner);

    final reloaded = await Settings.load();
    expect(reloaded.isHidden('bubbles'), isTrue);
    expect(reloaded.isFavorite('spinner'), isTrue);
    settings.setFavorite('bubbles', true);
    expect(settings.isHidden('bubbles'), isFalse);
  });

  testWidgets('favorites can be dragged into any order', (tester) async {
    useFakeDevice(tester);
    final settings = await pumpApp(tester, screens['phone']!);
    for (final toy in [Toy.gears, Toy.blob, Toy.zipper]) {
      settings.setFavorite(toy.name, true);
    }
    await frames(tester, 5);
    Future<void> drag(String from, String to) async {
      final finger = await tester.startGesture(
        tester.getCenter(find.text(from)),
      );
      await frames(tester, 45);
      await finger.moveTo(tester.getCenter(find.text(to)));
      await frames(tester, 5);
      await finger.up();
      await frames(tester, 30);
    }

    await drag('Zipper', 'Gears');
    expect(settings.favorites, ['zipper', 'gears', 'blob']);
    await drag('Zipper', 'Blob');
    expect(settings.favorites, ['gears', 'blob', 'zipper']);
    // Everything else stays put.
    await drag('Blob', 'Bubbles');
    expect(settings.favorites, ['gears', 'blob', 'zipper']);
    expect(Toy.shown(settings).take(4), [
      Toy.gears,
      Toy.blob,
      Toy.zipper,
      Toy.bubbles,
    ]);
    expect((await Settings.load()).favorites, ['gears', 'blob', 'zipper']);
  });

  testWidgets('pocket mode fits small screens and large text', (tester) async {
    useFakeDevice(tester);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await pumpApp(tester, screens['small phone']!);
    await tester.tap(find.byTooltip('Pocket mode'));
    await frames(tester, 40);
    await tester.tap(find.text('Start'));
    await frames(tester, 40);
    expect(tester.takeException(), isNull);
    expect(find.byType(PocketScreen), findsOneWidget);
  });

  testWidgets('pocket mode only leaves after a two-finger hold', (
    tester,
  ) async {
    final buzzes = useFakeDevice(tester);
    await pumpApp(tester, screens['phone']!);
    await tester.tap(find.byTooltip('Pocket mode'));
    await frames(tester, 40);
    await tester.tap(find.text('Start'));
    await frames(tester, 40);
    final pocket = find.byType(PocketScreen);

    // One finger: taps, slides, long holds and Back never leave.
    buzzes.clear();
    final one = await tester.startGesture(const Offset(200, 400));
    expect(buzzes, hasLength(1));
    buzzes.clear();
    for (var i = 0; i < 10; i++) {
      await one.moveBy(const Offset(0, 22));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
    }
    expect(buzzes.length, greaterThan(6));
    buzzes.clear();
    await tester.pump(const Duration(milliseconds: 1400));
    expect(buzzes, isNotEmpty, reason: 'a resting finger feels a heartbeat');
    await tester.pump(const Duration(seconds: 5));
    await tester.binding.handlePopRoute();
    await frames(tester, 30);
    expect(pocket, findsOneWidget);

    // Two fingers that let go early, or slide around, don't leave either.
    var two = await tester.startGesture(const Offset(300, 400), pointer: 7);
    await tester.pump(const Duration(milliseconds: 1500));
    await two.up();
    await tester.pump(const Duration(seconds: 3));
    expect(pocket, findsOneWidget);
    two = await tester.startGesture(const Offset(300, 400), pointer: 8);
    await two.moveBy(const Offset(0, 90));
    await tester.pump(const Duration(seconds: 3));
    expect(pocket, findsOneWidget);
    await two.up();

    two = await tester.startGesture(const Offset(300, 400), pointer: 9);
    for (var i = 0; i < 9; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
    await one.up();
    await two.up();
    await frames(tester, 40);
    expect(pocket, findsNothing);
    expect(find.text('Bubbles'), findsOneWidget);
  });

  for (final (installer, shown) in [
    (null, true),
    ('com.google.android.packageinstaller', true),
    ('com.android.vending', false),
    ('com.sec.android.app.samsungapps', false),
  ]) {
    testWidgets('update link ${shown ? 'shows' : 'is hidden'} when installed '
        'by $installer', (tester) async {
      useFakeDevice(tester);
      final calls = <String>[];
      const channel = MethodChannel('zipplepop/install');
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call.method);
        return call.method == 'info'
            ? {'installer': installer, 'version': '1.2.3'}
            : true;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      await pumpApp(tester, screens['phone']!);
      await tester.tap(find.byTooltip('Looks and settings'));
      await frames(tester, 40);
      final link = find.text('Check for updates');
      expect(link, shown ? findsOneWidget : findsNothing);
      if (!shown) return;
      expect(find.textContaining('1.2.3'), findsOneWidget);
      await tester.ensureVisible(link);
      await frames(tester, 20);
      await tester.tap(link);
      expect(calls, ['info', 'openReleases']);
    });
  }

  testWidgets('a background sound can be chosen and is remembered', (
    tester,
  ) async {
    useFakeDevice(tester);
    final settings = await pumpApp(tester, screens['small phone']!);
    expect(settings.hum, isNull);
    await tester.tap(find.byTooltip('Looks and settings'));
    await frames(tester, 40);
    await openSection(tester, 'Background sound');
    expect(find.byType(Slider), findsNothing);
    await tester.ensureVisible(find.text('Purring cat'));
    await frames(tester, 20);
    await tester.tap(find.text('Purring cat'));
    await frames(tester, 20);
    await tester.ensureVisible(find.byType(Slider));
    await frames(tester, 20);
    await tester.drag(find.byType(Slider), const Offset(60, 0));
    await frames(tester, 5);
    expect(settings.humVolume, greaterThan(.5));
    final reloaded = await Settings.load();
    expect(reloaded.hum, Hum.purr);
    expect(reloaded.humVolume, settings.humVolume);
    await tester.ensureVisible(find.text('None'));
    await frames(tester, 20);
    await tester.tap(find.text('None'));
    expect(settings.hum, isNull);
    expect((await Settings.load()).hum, isNull);
  });

  testWidgets('hiding every toy still leaves a way back', (tester) async {
    useFakeDevice(tester);
    final settings = await pumpApp(tester, screens['phone']!);
    for (final toy in Toy.values) {
      settings.setHidden(toy.name, true);
    }
    await frames(tester, 5);
    expect(find.textContaining('Every toy is hidden'), findsOneWidget);
    await tester.tap(find.byTooltip('Choose favorites and hide toys'));
    await frames(tester, 5);
    expect(find.byTooltip('Show Bubbles'), findsOneWidget);
  });

  test('gear teeth meet gaps at every angle', () {
    for (var angle = 0.0; angle < 7; angle += .13) {
      const toward = 1.1;
      final other = meshedAngle(angle, 16, 10, toward);
      // How far through a tooth each gear is at the point where they touch.
      final here = (toward - angle) * 16 / (2 * pi);
      final there = (toward + pi - other) * 10 / (2 * pi);
      expect(cos((here + there) * 2 * pi), closeTo(-1, 1e-9));
    }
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
