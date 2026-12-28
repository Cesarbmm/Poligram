import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

// Measure the same glyphs and line breaks as the Android application.
Future<void> testExecutable(FutureOr<void> Function() run) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final (family, file) in [('Outfit', 'outfit'), ('DM Sans', 'dmsans')]) {
    final loader = FontLoader(family)
      ..addFont(rootBundle.load('assets/fonts/$file.ttf'));
    await loader.load();
  }
  await run();
}
