import 'dart:typed_data';

import 'package:flutter/services.dart';

/// The system share sheet, through the app's own platform channel.
///
/// A poster is drawn in Flutter and passed as PNG bytes; Android writes it
/// into the app's cache, hands the chooser a read-only URI and forgets about
/// it. Plain text shares the same way when no image could be produced.
class ShareChannel {
  const ShareChannel._();

  static const MethodChannel _channel = MethodChannel('com.shiaai.app/share');

  /// Opens the chooser with [png] as an image and [text] as its caption.
  /// Returns false when the platform could not take the picture, so the caller
  /// can fall back to [shareText].
  static Future<bool> shareImage(Uint8List png, {String text = ''}) async {
    try {
      final result = await _channel.invokeMethod<bool>('image', <String, Object>{
        'bytes': png,
        'text': text,
      });
      return result ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> shareText(String text) async {
    try {
      final result = await _channel.invokeMethod<bool>('text', <String, Object>{'text': text});
      return result ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Last resort — a test build, or an OS with no chooser at all.
  static Future<void> copy(String text) => Clipboard.setData(ClipboardData(text: text));
}
