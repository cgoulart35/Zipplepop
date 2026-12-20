// Saves pictures of every toy and look to build/gallery:
//   flutter test tool/gallery_test.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zipplepop/core/look.dart';
import 'package:zipplepop/screens/toy_screen.dart';
import 'package:zipplepop/toys/catalog.dart';

import '../test/support.dart';

Future<void> save(WidgetTester tester, String name) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byType(RepaintBoundary).first,
  );
  await tester.runAsync(() async {
    final image = await boundary.toImage();
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    final file = File('build/gallery/$name.png');
    await file.create(recursive: true);
    await file.writeAsBytes(png!.buffer.asUint8List());
  });
}

/// Tests draw text as blocks unless the real fonts are loaded.
Future<void> loadFonts() async {
  Future<ByteData> bytes(String path) async =>
      ByteData.sublistView(await File(path).readAsBytes());
  final sdk = File(Platform.resolvedExecutable).parent.parent.parent.parent;
  await (FontLoader(
    'Fredoka',
  )..addFont(bytes('assets/fonts/Fredoka.ttf'))).load();
  final icons = [
    '${sdk.path}/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    '${sdk.path}/artifacts/material_fonts/MaterialIcons-Regular.otf',
  ].where((p) => File(p).existsSync());
  if (icons.isNotEmpty) {
    await (FontLoader('MaterialIcons')..addFont(bytes(icons.first))).load();
  }
}

void main() => gallery(Look.values);

void gallery(List<Look> looks) {
  setUpAll(loadFonts);

  for (final look in looks) {
    testWidgets('gallery ${look.name}', (tester) async {
      debugDisableShadows = false;
      useFakeDevice(tester);
      final settings = await pumpApp(tester, screens['phone']!);
      settings.look = look;
      await frames(tester, 5);
      await save(tester, '${look.name}_home');
      for (final toy in Toy.values) {
        final navigator = tester.state<NavigatorState>(find.byType(Navigator));
        navigator
            .push(MaterialPageRoute<void>(builder: (_) => ToyScreen(toy: toy)))
            .ignore();
        await frames(tester, 40);
        final area = tester.getRect(find.byKey(ValueKey(toy)));
        await tester.dragFrom(
          area.center.translate(40, 20),
          const Offset(70, 60),
        );
        await frames(tester, 8);
        await save(tester, '${look.name}_${toy.name}');
        if (look == Look.candy) {
          tester.view.physicalSize = screens['phone sideways']!;
          await frames(tester, 12);
          await save(tester, 'sideways_${toy.name}');
          tester.view.physicalSize = screens['phone']!;
        }
        navigator.pop();
        await frames(tester, 40);
      }
      debugDisableShadows = true;
    });
  }
}
