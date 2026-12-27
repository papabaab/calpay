import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Tests measure text with the app's real font, or overflows would be wrong.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  final font = File('assets/fonts/HankenGrotesk.ttf').readAsBytesSync();
  await (FontLoader(
    'HankenGrotesk',
  )..addFont(Future.value(ByteData.sublistView(font)))).load();
  await testMain();
}
