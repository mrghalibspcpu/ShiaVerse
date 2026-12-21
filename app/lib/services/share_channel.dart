import 'dart:typed_data';

import 'package:flutter/services.dart';

/// What the platform said about a share.
///
/// It is deliberately not a boolean. A poster that could not be handed to the
/// chooser used to fall through to a text-only share without a word — which
/// reached the reader as "the picture never arrives on WhatsApp, only the text
/// on Telegram". The platform now answers with a status string, and the poster
/// dialog tells the reader what happened and offers the gallery instead.
class ShareOutcome {
  const ShareOutcome(this.status);

  /// `ok` when the chooser (or the gallery insert) was opened.
  final String status;

  static const String ok = 'ok';
  static const String notAnImage = 'not-an-image';
  static const String noTarget = 'no-target';
  static const String unsupported = 'unsupported';

  bool get succeeded => status == ok;

  /// A sentence for the reader, in Urdu, saying what to do next.
  String get messageUrdu {
    if (status.startsWith(noTarget)) {
      return 'شیئر کرنے کے لیے کوئی ایپ نہیں ملی۔ تصویر گیلری میں محفوظ کر لیں۔';
    }
    if (status.startsWith(notAnImage)) {
      return 'تصویر تیار نہیں ہو سکی۔ دوبارہ کوشش کریں۔';
    }
    if (status.startsWith(unsupported)) {
      return 'اس اینڈرائیڈ پر سیدھا گیلری میں محفوظ کرنا ممکن نہیں۔ شیئر مینو استعمال کریں۔';
    }
    if (status == ok) return 'شیئر مینو کھل گیا۔';
    return 'شیئر نہیں ہو سکا ($status)۔';
  }
}

/// The system share sheet, through the app's own platform channel.
///
/// A poster is drawn in Flutter and passed as PNG bytes; Android writes it
/// into the app's cache, hands the chooser a read-only URI and forgets about
/// it. Plain text shares the same way when no image could be produced.
class ShareChannel {
  const ShareChannel._();

  static const MethodChannel _channel = MethodChannel('com.shiaai.app/share');

  /// Opens the chooser with [png] as an image and [text] as its caption.
  static Future<ShareOutcome> shareImage(Uint8List png, {String text = ''}) async {
    try {
      final result = await _channel.invokeMethod<String>('image', <String, Object>{
        'bytes': png,
        'text': text,
      });
      return ShareOutcome(result ?? ShareOutcome.notAnImage);
    } catch (error) {
      return ShareOutcome('error: $error');
    }
  }

  /// Saves the same poster into `Pictures/ShiaVerse`, the path no messenger can
  /// refuse.
  static Future<ShareOutcome> saveToGallery(Uint8List png) async {
    try {
      final result = await _channel.invokeMethod<String>('save', <String, Object>{
        'bytes': png,
      });
      return ShareOutcome(result ?? ShareOutcome.notAnImage);
    } catch (error) {
      return ShareOutcome('error: $error');
    }
  }

  static Future<ShareOutcome> shareText(String text) async {
    try {
      final result = await _channel.invokeMethod<String>('text', <String, Object>{'text': text});
      return ShareOutcome(result ?? ShareOutcome.notAnImage);
    } catch (error) {
      return ShareOutcome('error: $error');
    }
  }

  /// Last resort — a test build, or an OS with no chooser at all.
  static Future<void> copy(String text) => Clipboard.setData(ClipboardData(text: text));
}
