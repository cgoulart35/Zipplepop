import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:zipplepop/app.dart';
import 'package:zipplepop/core/feel.dart';
import 'package:zipplepop/core/settings.dart';

const screens = {
  'small phone': Size(320, 568),
  'phone': Size(412, 915),
  'phone sideways': Size(915, 412),
  'foldable': Size(720, 780),
  'tablet': Size(1280, 800),
};

/// Fake device: empty preferences, silent sensors, recorded vibrations.
List<String> useFakeDevice(WidgetTester tester) {
  SharedPreferencesAsyncPlatform.instance =
      InMemorySharedPreferencesAsync.empty();
  final buzzes = <String>[];
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
    if (call.method == 'HapticFeedback.vibrate') {
      buzzes.add('${call.arguments}');
    }
    return null;
  });
  for (final name in ['accelerometer', 'magnetometer']) {
    messenger.setMockStreamHandler(
      EventChannel('dev.fluttercommunity.plus/sensors/$name'),
      MockStreamHandler.inline(onListen: (_, _) {}),
    );
  }
  messenger.setMockMethodCallHandler(
    const MethodChannel('dev.fluttercommunity.plus/sensors/method'),
    (_) async => null,
  );
  messenger.setMockMethodCallHandler(
    const MethodChannel('zipplepop/display'),
    (_) async => 0,
  );
  messenger.setMockMethodCallHandler(const MethodChannel('zipplepop/buzz'), (
    call,
  ) async {
    buzzes.add('${call.arguments}');
    return null;
  });
  return buzzes;
}

Future<Settings> pumpApp(WidgetTester tester, Size size) async {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = size;
  addTearDown(tester.view.reset);
  final settings = await Settings.load();
  await tester.pumpWidget(
    RepaintBoundary(
      child: ZipplepopApp(settings: settings, feel: Feel(settings)),
    ),
  );
  return settings;
}

Future<void> frames(WidgetTester tester, int count) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}
