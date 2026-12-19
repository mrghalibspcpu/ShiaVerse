import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../app_theme.dart';

// The Android resource is also used by the launcher widget. Reading it over a
// platform channel avoids embedding a second 26 MB copy in Flutter assets.
const MethodChannel _fontChannel = MethodChannel('com.shiaai.app/font');

Future<Uint8List> readHashmiFont() async {
  final bytes = await _fontChannel.invokeMethod<Uint8List>('readHashmi');
  if (bytes == null || bytes.isEmpty) {
    throw StateError('Hashmi font resource is empty');
  }
  return bytes;
}

Future<void> loadHashmiFont() async {
  final bytes = await readHashmiFont();
  final loader = FontLoader(kUrduFont)
    ..addFont(Future<ByteData>.value(ByteData.sublistView(bytes)));
  await loader.load();
  debugPrint('Hashmi font loaded successfully');
}
