import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shiaverse/services/hashmi_font.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.shiaai.app/font');

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('reads the shared font resource from Android', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'readHashmi');
      return Uint8List.fromList(<int>[1, 2, 3]);
    });
    expect(await readHashmiFont(), <int>[1, 2, 3]);
  });

  test('does not silently accept a missing font', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (_) async => Uint8List(0));
    await expectLater(readHashmiFont(), throwsStateError);
  });
}
