import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'core/feel.dart';
import 'core/settings.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks([
      'Fredoka',
    ], await rootBundle.loadString('assets/fonts/OFL.txt'));
  });
  unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));

  final settings = await Settings.load();
  final feel = Feel(settings);
  // Sounds load in the background so the first screen appears right away.
  unawaited(feel.init());
  AppLifecycleListener(
    onPause: () => feel.setActive(false),
    onResume: () => feel.setActive(true),
  );
  runApp(ZipplepopApp(settings: settings, feel: feel));
}
