import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../app_theme.dart';
import '../models.dart';
import '../services/share_channel.dart';

/// The poster the share button draws for **آیت / حدیثِ وقت** (and for any other
/// moment line: an ayah, a hadith, a hikmat).
///
/// One tap on the card's share icon opens a preview of the finished picture —
/// the same emerald plate and gold hairline as the card, the matn in the
/// Hashmi Qalmi Arabic face, its Urdu translation, the reference the line was
/// read from, and the ShiaVerse mark — and a second tap hands it to the system
/// share sheet as a 1080 x 1350 PNG, so it can go to WhatsApp, Telegram, a
/// status, or anyone in the address book.
///
/// The poster is laid out at a fixed 360 x 450 design size and captured at
/// three times that, which keeps the file sharp on every phone without
/// depending on the screen the reader happens to hold.
const double kPosterWidth = 360;
const double kPosterHeight = 450;

/// Opens the preview dialog for [line] and shares it when the reader asks.
Future<void> showMomentPoster(BuildContext context, MomentPassage line) {
  return showDialog<void>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.72),
    builder: (context) => MomentPosterDialog(line: line),
  );
}

class MomentPosterDialog extends StatefulWidget {
  const MomentPosterDialog({super.key, required this.line});

  final MomentPassage line;

  @override
  State<MomentPosterDialog> createState() => _MomentPosterDialogState();
}

class _MomentPosterDialogState extends State<MomentPosterDialog> {
  final GlobalKey _boundary = GlobalKey();
  bool _sharing = false;

  /// What the platform answered, when it did not simply open the sheet. The
  /// dialog stays up and says why, instead of closing on a share that never
  /// left the phone.
  String? _trouble;

  /// Set once the poster has been written to the gallery, so a second tap does
  /// not leave two copies behind.
  bool _saved = false;

  /// The caption that travels with the picture, and the body of a text-only
  /// share when no image could be produced.
  String get _shareText {
    final line = widget.line;
    final buffer = StringBuffer();
    if (line.arabic.trim().isNotEmpty) {
      buffer.writeln(line.arabic.trim());
      buffer.writeln();
    }
    if (line.urdu.trim().isNotEmpty) buffer.writeln(line.urdu.trim());
    if (line.source.trim().isNotEmpty) buffer.writeln('— ${line.source.trim()}');
    buffer.writeln();
    buffer.write('ShiaVerse — قرآن، حدیث و دعا');
    return buffer.toString().trim();
  }

  Future<Uint8List?> _capture() async {
    // The boundary paints at its own size; the preview's FittedBox transform
    // does not take part, so the PNG is always 1080 x 1350.
    for (var attempt = 0; attempt < 2; attempt++) {
      // A boundary that has not painted yet throws instead of returning null,
      // and a dialog can be tapped in the same frame it opened.
      await WidgetsBinding.instance.endOfFrame;
      final object = _boundary.currentContext?.findRenderObject();
      if (object is! RenderRepaintBoundary) continue;
      try {
        final image = await object.toImage(pixelRatio: 1080 / kPosterWidth);
        try {
          final data = await image.toByteData(format: ui.ImageByteFormat.png);
          final bytes = data?.buffer.asUint8List();
          if (bytes != null && bytes.length > 1024) return bytes;
        } finally {
          image.dispose();
        }
      } catch (_) {
        // Try once more on the next frame before giving up.
      }
    }
    return null;
  }

  Future<void> _share() async {
    if (_sharing) return;
    setState(() {
      _sharing = true;
      _trouble = null;
    });
    try {
      final png = await _capture();
      if (png == null) {
        setState(() => _trouble = 'تصویر تیار نہیں ہو سکی۔ دوبارہ کوشش کریں۔');
        return;
      }
      final outcome = await ShareChannel.shareImage(png, text: _shareText);
      if (!mounted) return;
      if (outcome.succeeded) {
        Navigator.of(context).pop();
        return;
      }
      // The sheet did not open. Keep the poster on screen, say why, and give
      // the reader the one route that always works: the gallery.
      setState(() => _trouble = outcome.messageUrdu);
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  Future<void> _save() async {
    if (_sharing || _saved) return;
    setState(() {
      _sharing = true;
      _trouble = null;
    });
    try {
      final png = await _capture();
      if (png == null) {
        setState(() => _trouble = 'تصویر تیار نہیں ہو سکی۔ دوبارہ کوشش کریں۔');
        return;
      }
      final outcome = await ShareChannel.saveToGallery(png);
      if (!mounted) return;
      setState(() {
        if (outcome.succeeded) {
          _saved = true;
          _trouble = 'تصویر گیلری کے ShiaVerse فولڈر میں محفوظ ہو گئی۔';
        } else {
          _trouble = outcome.messageUrdu;
        }
      });
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Flexible(
            child: FittedBox(
              fit: BoxFit.contain,
              child: RepaintBoundary(
                key: _boundary,
                child: SizedBox(
                  width: kPosterWidth,
                  height: kPosterHeight,
                  child: MomentPoster(line: widget.line),
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          if (_trouble != null) ...<Widget>[
            Container(
              key: const ValueKey<String>('moment-share-status'),
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white24),
              ),
              child: JustifiedText(
                _trouble!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontSize: 13, height: 1.6),
              ),
            ),
          ],
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              TextButton(
                onPressed: _sharing ? null : () => Navigator.of(context).pop(),
                child: const JustifiedText(
                  'بند کریں',
                  style: TextStyle(color: Colors.white70, fontSize: 14),
                ),
              ),
              const SizedBox(width: 8),
              TextButton.icon(
                key: const ValueKey<String>('moment-save-gallery'),
                onPressed: _sharing || _saved ? null : () => unawaited(_save()),
                icon: const Icon(Icons.download_rounded, size: 17, color: Colors.white70),
                label: const JustifiedText(
                  'گیلری میں',
                  style: TextStyle(color: Colors.white70, fontSize: 14),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                key: const ValueKey<String>('moment-share-confirm'),
                onPressed: _sharing ? null : () => unawaited(_share()),
                icon: _sharing
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.share_rounded, size: 18),
                label: const JustifiedText(
                  'شیئر کریں',
                  style: TextStyle(color: Colors.white, fontSize: 15),
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: kForest,
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The picture itself. Pure painting: no state, no timers, so the same widget
/// is both the preview and the source of the PNG.
class MomentPoster extends StatelessWidget {
  const MomentPoster({super.key, required this.line});

  final MomentPassage line;

  @override
  Widget build(BuildContext context) {
    final hasArabic = line.arabic.trim().isNotEmpty;
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          stops: <double>[0, 0.5, 1],
          colors: <Color>[Color(0xFF0E3B34), Color(0xFF0B1C19), Color(0xFF1B1530)],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          const _PosterGlow(),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _PosterHeader(kind: line.kind),
                const SizedBox(height: 12),
                Expanded(
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: SizedBox(
                        width: 252,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: <Widget>[
                            if (hasArabic) ...<Widget>[
                              Text(
                                line.arabic.trim(),
                                textAlign: TextAlign.center,
                                textDirection: TextDirection.rtl,
                                maxLines: 5,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontFamily: kArabicFont,
                                  fontSize: 22,
                                  height: 1.95,
                                  color: Color(0xFFF7EBC9),
                                ),
                              ),
                              const SizedBox(height: 10),
                              const _PosterOrnament(),
                              const SizedBox(height: 10),
                            ],
                            if (line.urdu.trim().isNotEmpty)
                              Text(
                                line.urdu.trim(),
                                textAlign: TextAlign.center,
                                textDirection: TextDirection.rtl,
                                maxLines: 6,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: urduFont.value,
                                  fontSize: hasArabic ? 16 : 19,
                                  height: 1.85,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFFF2FAF4),
                                ),
                              ),
                            const SizedBox(height: 12),
                            Text(
                              line.source.trim(),
                              textAlign: TextAlign.center,
                              textDirection: TextDirection.rtl,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: urduFont.value,
                                fontSize: 12.5,
                                height: 1.5,
                                color: const Color(0xFFE4BC70),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                _PosterFooter(),
              ],
            ),
          ),
          // The gold double frame, painted over everything so no glyph can
          // touch the edge of the picture.
          const IgnorePointer(child: _PosterFrame()),
        ],
      ),
    );
  }
}

/// The ShiaVerse mark, the app's name and the آیت / حدیث / حکمت tag.
class _PosterHeader extends StatelessWidget {
  const _PosterHeader({required this.kind});

  final String kind;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white,
            border: Border.all(color: kGold, width: 1.2),
          ),
          child: ClipOval(
            child: Image.asset(
              'assets/images/shiaverse_icon.png',
              fit: BoxFit.cover,
              cacheWidth: 96,
              cacheHeight: 96,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Text(
              'ShiaVerse',
              textDirection: TextDirection.ltr,
              style: TextStyle(
                fontFamily: kDigitFont,
                fontSize: 15,
                height: 1.1,
                letterSpacing: 0.6,
                fontWeight: FontWeight.w800,
                color: Color(0xFFF0D9A8),
              ),
            ),
            Text(
              'شیعہ ورس',
              textDirection: TextDirection.rtl,
              style: TextStyle(
                fontFamily: urduFont.value,
                fontSize: 10,
                height: 1.2,
                color: const Color(0xFFB9D5C6),
              ),
            ),
          ],
        ),
        const Spacer(),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: kGold.withValues(alpha: 0.65)),
          ),
          child: Text(
            kind,
            textDirection: TextDirection.rtl,
            maxLines: 1,
            style: TextStyle(
              fontFamily: urduFont.value,
              fontSize: 12,
              height: 1.1,
              fontWeight: FontWeight.w800,
              color: const Color(0xFFF0D9A8),
            ),
          ),
        ),
      ],
    );
  }
}

class _PosterFooter extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Container(
          height: 1,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: <Color>[Color(0x00E4BC70), Color(0xFFE4BC70), Color(0x00E4BC70)],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            // All Urdu on one side: mixing the Latin wordmark into an RTL
            // sentence made the bidi algorithm scramble it.
            Text(
              'شیعہ ورس ایپ سے شیئر کیا گیا',
              textDirection: TextDirection.rtl,
              style: TextStyle(
                fontFamily: urduFont.value,
                fontSize: 10.5,
                color: const Color(0xFFB9D5C6),
              ),
            ),
            const Text(
              'قرآن • حدیث • دعا',
              textDirection: TextDirection.rtl,
              style: TextStyle(
                fontFamily: kDigitFont,
                fontSize: 10.5,
                color: Color(0xFFE4BC70),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// A soft gold glow in the top corner and a plum one at the foot: the same
/// light the moment card sits in, without a second image in the APK.
class _PosterGlow extends StatelessWidget {
  const _PosterGlow();

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(0.85, -0.92),
            radius: 0.9,
            colors: <Color>[kGold.withValues(alpha: 0.22), Colors.transparent],
          ),
        ),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _PosterFrame extends StatelessWidget {
  const _PosterFrame();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(9),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xCCE4BC70), width: 1.4),
        ),
        child: Padding(
          padding: const EdgeInsets.all(3),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: const Color(0x66E4BC70), width: 0.8),
            ),
          ),
        ),
      ),
    );
  }
}

/// A short gold rule with a diamond in the middle, between matn and tarjuma.
class _PosterOrnament extends StatelessWidget {
  const _PosterOrnament();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        const SizedBox(width: 56, child: Divider(color: Color(0x88E4BC70), thickness: 0.8)),
        const SizedBox(width: 6),
        Transform.rotate(
          angle: 0.785398,
          child: Container(
            width: 5,
            height: 5,
            color: const Color(0xCCE4BC70),
          ),
        ),
        const SizedBox(width: 6),
        const SizedBox(width: 56, child: Divider(color: Color(0x88E4BC70), thickness: 0.8)),
      ],
    );
  }
}
