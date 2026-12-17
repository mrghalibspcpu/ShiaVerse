import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_theme.dart';
import '../widgets/sky_card_theme.dart';
import '../library_repository.dart';
import '../models.dart';
import '../text_utils.dart';
import '../widgets/resume_card.dart';
import 'duas_screen.dart';
import 'library_screen.dart';

/// Opens a floating, transparent frosted-glass (glassmorphism) mini-window
/// displaying **مفاتیح الجنان** alongside all six Sahifa collections.
Future<void> showDuaCollectionSheet(
  BuildContext context, {
  required LibraryRepository library,
  VoidCallback? onOpenData,
}) {
  final rootNavigator = Navigator.of(context);
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: kDuaCollectionTitle,
    barrierColor: Colors.transparent,
    transitionDuration: const Duration(milliseconds: 240),
    pageBuilder: (dialogContext, _, __) => _DuaGlassModal(
      library: library,
      onOpenData: onOpenData,
      onSelectBook: (book) {
        HapticFeedback.selectionClick();
        Navigator.of(dialogContext).pop();
        _openDuaBook(
          rootNavigator,
          library: library,
          book: book,
          onOpenData: onOpenData,
        );
      },
    ),
    transitionBuilder: (dialogContext, animation, _, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      final dark = Theme.of(dialogContext).brightness == Brightness.dark;
      final veilAlpha = (dark ? 0.44 : 0.30) * curved.value;
      final blurSigma = 14.0 * curved.value;
      return Stack(
        children: <Widget>[
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => Navigator.of(dialogContext).maybePop(),
              child: BackdropFilter(
                filter: ui.ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
                child: ColoredBox(
                  color: (dark ? const Color(0xFF040B0E) : const Color(0xFF0D221C))
                      .withValues(alpha: veilAlpha),
                ),
              ),
            ),
          ),
          FadeTransition(
            opacity: curved,
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.91, end: 1.0).animate(curved),
              child: child,
            ),
          ),
        ],
      );
    },
  );
}

void _openDuaBook(
  NavigatorState navigator, {
  required LibraryRepository library,
  required BookDefinition book,
  VoidCallback? onOpenData,
}) {
  if (!library.isInstalled(book)) {
    onOpenData?.call();
    return;
  }
  unawaited(navigator.push(MaterialPageRoute<void>(
    builder: (_) => book.key == 'mafatih'
        ? DuasHomeScreen(library: library)
        : ChapterListScreen(library: library, book: book),
  )));
}

class _DuaGlassModal extends StatefulWidget {
  const _DuaGlassModal({
    required this.library,
    required this.onSelectBook,
    this.onOpenData,
  });

  final LibraryRepository library;
  final ValueChanged<BookDefinition> onSelectBook;
  final VoidCallback? onOpenData;

  @override
  State<_DuaGlassModal> createState() => _DuaGlassModalState();
}

class _DuaGlassModalState extends State<_DuaGlassModal> {
  final Map<String, int> _counts = <String, int>{};
  final Set<String> _hasLastRead = <String>{};

  @override
  void initState() {
    super.initState();
    unawaited(_loadMeta());
  }

  Future<void> _loadMeta() async {
    for (final book in duaCollectionBooks) {
      final installed = widget.library.isInstalled(book);
      if (installed) {
        final count = book.key == 'sahifa'
            ? (await widget.library.getChapters(book)).length
            : await widget.library.countRecords(book);
        final last = await widget.library.getLastReadFor(book.key);
        if (!mounted) return;
        setState(() {
          if (count > 0) _counts[book.key] = count;
          if (last != null) _hasLastRead.add(book.key);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final screen = MediaQuery.sizeOf(context);
    final books = duaCollectionBooks;
    final mafatih = books.first;
    final sahifas = books.sublist(1);
    final hasMissing = books.any((book) => !widget.library.isInstalled(book));

    final surfaceTop = dark
        ? const Color(0xFF10303B).withValues(alpha: 0.48)
        : const Color(0xFFFFFFFF).withValues(alpha: 0.64);
    final surfaceBottom = dark
        ? const Color(0xFF06151B).withValues(alpha: 0.64)
        : const Color(0xFFEEF6F3).withValues(alpha: 0.76);
    final borderColor = dark
        ? kGold.withValues(alpha: 0.56)
        : kForest.withValues(alpha: 0.28);
    final titleColor = dark ? Colors.white : const Color(0xFF0F2921);
    final mutedColor = dark
        ? Colors.white.withValues(alpha: 0.74)
        : const Color(0xFF28483E).withValues(alpha: 0.78);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: 410,
                maxHeight: screen.height * 0.78,
              ),
              child: DecoratedBox(
                key: const ValueKey<String>('dua-glass-modal'),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(28),
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: Colors.black.withValues(alpha: dark ? 0.56 : 0.22),
                      blurRadius: 34,
                      offset: const Offset(0, 16),
                    ),
                    if (dark)
                      BoxShadow(
                        color: kGold.withValues(alpha: 0.08),
                        blurRadius: 20,
                        spreadRadius: 1,
                      ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(28),
                  child: BackdropFilter(
                    filter: ui.ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                    child: Material(
                      type: MaterialType.transparency,
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(28),
                          gradient: LinearGradient(
                            begin: Alignment.topRight,
                            end: Alignment.bottomLeft,
                            colors: <Color>[surfaceTop, surfaceBottom],
                          ),
                          border: Border.all(color: borderColor, width: 1.2),
                        ),
                        child: Stack(
                          children: <Widget>[
                            // Subtle top specular highlight simulating frosted glass.
                            Positioned(
                              top: 0,
                              left: 0,
                              right: 0,
                              height: 74,
                              child: IgnorePointer(
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      colors: <Color>[
                                        Colors.white.withValues(alpha: dark ? 0.14 : 0.42),
                                        Colors.white.withValues(alpha: 0),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            Column(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                const SizedBox(height: 10),
                                Container(
                                  width: 40,
                                  height: 4,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(99),
                                    color: (dark ? kGold : kForest).withValues(alpha: 0.45),
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(14, 12, 16, 10),
                                  child: Row(
                                    children: <Widget>[
                                      Container(
                                        width: 40,
                                        height: 40,
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(14),
                                          gradient: LinearGradient(
                                            begin: Alignment.topRight,
                                            end: Alignment.bottomLeft,
                                            colors: <Color>[
                                              kGold.withValues(alpha: dark ? 0.34 : 0.28),
                                              kForest.withValues(alpha: dark ? 0.40 : 0.20),
                                            ],
                                          ),
                                          border: Border.all(
                                            color: kGold.withValues(alpha: 0.55),
                                          ),
                                        ),
                                        child: Icon(
                                          Icons.mosque_rounded,
                                          size: 21,
                                          color: dark ? const Color(0xFFF3D48B) : kForestDark,
                                        ),
                                      ),
                                      const SizedBox(width: 11),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: <Widget>[
                                            Text(
                                              kDuaCollectionTitle,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontFamily: kUrduFont,
                                                fontSize: 20,
                                                height: 1.2,
                                                fontWeight: FontWeight.w700,
                                                color: titleColor,
                                              ),
                                            ),
                                            Text(
                                              '${arabicNumerals(books.length)} مستند کتبِ ادعیہ، زیارات و مناجات',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontFamily: kUrduFont,
                                                fontSize: 12.5,
                                                height: 1.25,
                                                color: mutedColor,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      _GlassCloseButton(
                                        dark: dark,
                                        onTap: () => Navigator.of(context).pop(),
                                      ),
                                    ],
                                  ),
                                ),
                                Container(
                                  height: 1,
                                  margin: const EdgeInsets.symmetric(horizontal: 18),
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: <Color>[
                                        Colors.transparent,
                                        (dark ? kGold : kForest).withValues(alpha: 0.35),
                                        Colors.transparent,
                                      ],
                                    ),
                                  ),
                                ),
                                Flexible(
                                  child: SingleChildScrollView(
                                    padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment: CrossAxisAlignment.stretch,
                                      children: <Widget>[
                                        _HeroGlassDuaCard(
                                          book: mafatih,
                                          cover: _duaCoverFor(mafatih.key),
                                          installed: widget.library.isInstalled(mafatih),
                                          count: _counts[mafatih.key],
                                          hasResume: _hasLastRead.contains(mafatih.key),
                                          dark: dark,
                                          onTap: () => widget.onSelectBook(mafatih),
                                        ),
                                        const SizedBox(height: 14),
                                        Row(
                                          children: <Widget>[
                                            Expanded(
                                              child: Container(
                                                height: 0.8,
                                                color: (dark ? kGold : kForest)
                                                    .withValues(alpha: 0.30),
                                              ),
                                            ),
                                            Padding(
                                              padding:
                                                  const EdgeInsets.symmetric(horizontal: 10),
                                              child: Text(
                                                'صحائفِ اہلِ بیت علیہم السلام',
                                                style: TextStyle(
                                                  fontFamily: kUrduFont,
                                                  fontSize: 13.5,
                                                  fontWeight: FontWeight.w600,
                                                  color: dark
                                                      ? const Color(0xFFEBD08D)
                                                      : kForestDark,
                                                ),
                                              ),
                                            ),
                                            Expanded(
                                              child: Container(
                                                height: 0.8,
                                                color: (dark ? kGold : kForest)
                                                    .withValues(alpha: 0.30),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 12),
                                        for (var i = 0; i < sahifas.length; i += 2) ...<Widget>[
                                          if (i > 0) const SizedBox(height: 10),
                                          Row(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: <Widget>[
                                              Expanded(
                                                child: _GlassSahifaTile(
                                                  book: sahifas[i],
                                                  cover: _duaCoverFor(sahifas[i].key),
                                                  installed:
                                                      widget.library.isInstalled(sahifas[i]),
                                                  count: _counts[sahifas[i].key],
                                                  hasResume:
                                                      _hasLastRead.contains(sahifas[i].key),
                                                  dark: dark,
                                                  onTap: () =>
                                                      widget.onSelectBook(sahifas[i]),
                                                ),
                                              ),
                                              const SizedBox(width: 10),
                                              Expanded(
                                                child: i + 1 < sahifas.length
                                                    ? _GlassSahifaTile(
                                                        book: sahifas[i + 1],
                                                        cover: _duaCoverFor(
                                                            sahifas[i + 1].key),
                                                        installed: widget.library
                                                            .isInstalled(sahifas[i + 1]),
                                                        count: _counts[sahifas[i + 1].key],
                                                        hasResume: _hasLastRead
                                                            .contains(sahifas[i + 1].key),
                                                        dark: dark,
                                                        onTap: () => widget
                                                            .onSelectBook(sahifas[i + 1]),
                                                      )
                                                    : const SizedBox.shrink(),
                                              ),
                                            ],
                                          ),
                                        ],
                                        if (hasMissing && widget.onOpenData != null) ...<Widget>[
                                          const SizedBox(height: 12),
                                          Center(
                                            child: TextButton.icon(
                                              onPressed: () {
                                                Navigator.of(context).pop();
                                                widget.onOpenData?.call();
                                              },
                                              style: TextButton.styleFrom(
                                                foregroundColor: dark
                                                    ? const Color(0xFFF3D48B)
                                                    : kForestDark,
                                                backgroundColor: (dark ? kGold : kForest)
                                                    .withValues(alpha: 0.14),
                                                padding: const EdgeInsets.symmetric(
                                                  horizontal: 14,
                                                  vertical: 7,
                                                ),
                                                shape: const StadiumBorder(),
                                              ),
                                              icon: const Icon(Icons.download_rounded, size: 16),
                                              label: const Text(
                                                'باقی کتب ڈاؤن لوڈ کریں',
                                                style: TextStyle(
                                                  fontFamily: kUrduFont,
                                                  fontSize: 13.5,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GlassCloseButton extends StatelessWidget {
  const _GlassCloseButton({required this.dark, required this.onTap});

  final bool dark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: (dark ? Colors.white : Colors.black).withValues(alpha: dark ? 0.11 : 0.06),
      shape: CircleBorder(
        side: BorderSide(
          color: (dark ? Colors.white : Colors.black).withValues(alpha: dark ? 0.18 : 0.10),
        ),
      ),
      child: InkWell(
        key: const ValueKey<String>('dua-glass-close'),
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 34,
          height: 34,
          child: Icon(
            Icons.close_rounded,
            size: 18,
            color: dark ? Colors.white.withValues(alpha: 0.88) : const Color(0xFF1A3A30),
          ),
        ),
      ),
    );
  }
}

class _HeroGlassDuaCard extends StatelessWidget {
  const _HeroGlassDuaCard({
    required this.book,
    required this.cover,
    required this.installed,
    required this.dark,
    required this.onTap,
    this.count,
    this.hasResume = false,
  });

  final BookDefinition book;
  final _DuaCover cover;
  final bool installed;
  final bool dark;
  final int? count;
  final bool hasResume;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '${book.titleUrdu} — ${cover.attribution}',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: ValueKey<String>('dua-glass-book-${book.key}'),
          borderRadius: BorderRadius.circular(22),
          onTap: onTap,
          child: Ink(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              gradient: LinearGradient(
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
                colors: <Color>[
                  cover.start.withValues(alpha: dark ? 0.72 : 0.86),
                  cover.end.withValues(alpha: dark ? 0.78 : 0.92),
                ],
              ),
              border: Border.all(
                color: const Color(0xFFE7C576).withValues(alpha: dark ? 0.65 : 0.55),
                width: 1.1,
              ),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: cover.end.withValues(alpha: 0.32),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Stack(
              children: <Widget>[
                Positioned(
                  left: -14,
                  top: -14,
                  child: Icon(
                    cover.icon,
                    size: 92,
                    color: Colors.white.withValues(alpha: 0.08),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
                  child: Row(
                    children: <Widget>[
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: const Color(0xFFF3D792).withValues(alpha: 0.55),
                          ),
                        ),
                        child: Icon(cover.icon, color: const Color(0xFFFFE7AE), size: 25),
                      ),
                      const SizedBox(width: 13),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              cover.arabicTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontFamily: kArabicFont,
                                fontSize: 12.5,
                                height: 1.2,
                                color: Color(0xFFF6DC9B),
                              ),
                            ),
                            Text(
                              book.titleUrdu,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontFamily: kUrduFont,
                                fontSize: 21,
                                height: 1.25,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${cover.attribution} • دعائیں، زیارات و اعمال',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: kUrduFont,
                                fontSize: 12.5,
                                height: 1.25,
                                color: Colors.white.withValues(alpha: 0.84),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: <Widget>[
                          _CountPill(
                            installed: installed,
                            text: !installed
                                ? 'ڈاؤن لوڈ'
                                : count != null
                                    ? '${arabicNumerals(count!)} ${cover.unitLabel}'
                                    : cover.fallbackCount,
                            highlight: hasResume,
                          ),
                          const SizedBox(height: 6),
                          Icon(
                            Icons.chevron_left_rounded,
                            size: 20,
                            color: Colors.white.withValues(alpha: 0.85),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GlassSahifaTile extends StatelessWidget {
  const _GlassSahifaTile({
    required this.book,
    required this.cover,
    required this.installed,
    required this.dark,
    required this.onTap,
    this.count,
    this.hasResume = false,
  });

  final BookDefinition book;
  final _DuaCover cover;
  final bool installed;
  final bool dark;
  final int? count;
  final bool hasResume;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final badgeText = !installed
        ? 'ڈاؤن لوڈ'
        : count != null
            ? '${arabicNumerals(count!)} ${cover.unitLabel}'
            : cover.fallbackCount;
    return Semantics(
      button: true,
      label: '${book.titleUrdu} — ${cover.attribution}',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: ValueKey<String>('dua-glass-book-${book.key}'),
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Ink(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              gradient: LinearGradient(
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
                colors: <Color>[
                  cover.start.withValues(alpha: dark ? 0.60 : 0.82),
                  cover.end.withValues(alpha: dark ? 0.72 : 0.90),
                ],
              ),
              border: Border.all(
                color: Colors.white.withValues(alpha: dark ? 0.22 : 0.34),
                width: 1.0,
              ),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: cover.end.withValues(alpha: dark ? 0.34 : 0.18),
                  blurRadius: 12,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: Stack(
              children: <Widget>[
                // Soft inner glass sheen.
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  height: 36,
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: <Color>[
                            Colors.white.withValues(alpha: 0.18),
                            Colors.white.withValues(alpha: 0),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 11),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(11),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.28),
                              ),
                            ),
                            child: Icon(
                              cover.icon,
                              size: 18,
                              color: const Color(0xFFFFEAB9),
                            ),
                          ),
                          const Spacer(),
                          _CountPill(
                            installed: installed,
                            text: badgeText,
                            highlight: hasResume,
                            compact: true,
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        cover.arabicTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: kArabicFont,
                          fontSize: 11,
                          height: 1.2,
                          color: const Color(0xFFF6DC9B).withValues(alpha: 0.92),
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        book.titleUrdu,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: kUrduFont,
                          fontSize: 18,
                          height: 1.25,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        cover.attribution,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: kUrduFont,
                          fontSize: 11.8,
                          height: 1.25,
                          color: Colors.white.withValues(alpha: 0.80),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CountPill extends StatelessWidget {
  const _CountPill({
    required this.installed,
    required this.text,
    this.highlight = false,
    this.compact = false,
  });

  final bool installed;
  final String text;
  final bool highlight;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 7 : 9,
        vertical: compact ? 2.5 : 3.5,
      ),
      decoration: BoxDecoration(
        color: highlight
            ? kGold.withValues(alpha: 0.28)
            : Colors.black.withValues(alpha: 0.24),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(
          color: (highlight ? const Color(0xFFF6DC9B) : Colors.white)
              .withValues(alpha: highlight ? 0.65 : 0.22),
          width: 0.8,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (!installed) ...<Widget>[
            const Icon(Icons.download_rounded, size: 11, color: Color(0xFFF6DC9B)),
            const SizedBox(width: 3),
          ] else if (highlight) ...<Widget>[
            Container(
              width: 5,
              height: 5,
              margin: const EdgeInsetsDirectional.only(end: 4),
              decoration: const BoxDecoration(
                color: Color(0xFFFFDF8E),
                shape: BoxShape.circle,
              ),
            ),
          ],
          Text(
            text,
            style: TextStyle(
              fontFamily: kUrduFont,
              fontSize: compact ? 10.5 : 11.5,
              height: 1.15,
              color: Colors.white.withValues(alpha: 0.94),
            ),
          ),
        ],
      ),
    );
  }
}

/// Full-page picker used when returning from Last-Seen or deep links: lists
/// **مفاتیح الجنان** and all six Sahifas with matching covers and resume cards.
class DuaCollectionScreen extends StatefulWidget {
  const DuaCollectionScreen({
    super.key,
    required this.library,
    this.onOpenData,
  });

  final LibraryRepository library;
  final VoidCallback? onOpenData;

  @override
  State<DuaCollectionScreen> createState() => _DuaCollectionScreenState();
}

class _DuaCollectionScreenState extends State<DuaCollectionScreen> {
  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final books = duaCollectionBooks;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      appBar: AppBar(title: const JustifiedText(kDuaCollectionTitle)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          for (final book in books)
            ResumeCard(library: widget.library, book: book, onOpened: _refresh),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: JustifiedText(
              kDuaCollectionHint,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(height: 12),
          for (final book in books) ...[
            _DuaBookTile(
              library: widget.library,
              book: book,
              cover: _duaCoverFor(book.key),
              dark: dark,
              onTap: () => _open(book),
            ),
            const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }

  void _open(BookDefinition book) {
    if (!widget.library.isInstalled(book)) {
      widget.onOpenData?.call();
      return;
    }
    unawaited(
      Navigator.of(context)
          .push(MaterialPageRoute<void>(
            builder: (_) => book.key == 'mafatih'
                ? DuasHomeScreen(library: widget.library)
                : ChapterListScreen(library: widget.library, book: book),
          ))
          .then((_) => _refresh()),
    );
  }
}

class _DuaBookTile extends StatelessWidget {
  const _DuaBookTile({
    required this.library,
    required this.book,
    required this.cover,
    required this.dark,
    required this.onTap,
  });

  final LibraryRepository library;
  final BookDefinition book;
  final _DuaCover cover;
  final bool dark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => SkyCardTheme(builder: _buildWithSky);

  Widget _buildWithSky(BuildContext context, Color skyColor) {
    final installed = library.isInstalled(book);
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(
          color: (dark ? kGold : cover.start).withValues(alpha: dark ? 0.35 : 0.25),
        ),
      ),
      child: InkWell(
        onTap: onTap,
        child: Ink(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: <Color>[
                Color.lerp(skyColor, Colors.white, 0.12)!,
                Color.lerp(skyColor, Colors.black, 0.38)!,
              ],
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: <Widget>[
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(15),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
                  ),
                  child: Icon(cover.icon, color: const Color(0xFFFFE8B0), size: 26),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Text(
                        cover.arabicTitle,
                        textDirection: TextDirection.rtl,
                        style: const TextStyle(
                          fontFamily: kArabicFont,
                          fontSize: 12,
                          color: Color(0xFFF6DC9B),
                        ),
                      ),
                      JustifiedText(
                        book.titleUrdu,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 2),
                      JustifiedText(
                        book.description,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: Colors.white.withValues(alpha: 0.84),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: <Widget>[
                    FutureBuilder<int>(
                      future: !installed
                          ? Future<int>.value(0)
                          : book.key == 'sahifa'
                              ? library.getChapters(book).then((rows) => rows.length)
                              : library.countRecords(book),
                      builder: (_, snapshot) {
                        final count = snapshot.data ?? 0;
                        return _CountPill(
                          installed: installed,
                          text: !installed
                              ? 'ڈاؤن لوڈ'
                              : count > 0
                                  ? '${arabicNumerals(count)} ${cover.unitLabel}'
                                  : cover.fallbackCount,
                          compact: true,
                        );
                      },
                    ),
                    const SizedBox(height: 6),
                    Icon(
                      installed ? Icons.chevron_left_rounded : Icons.download_rounded,
                      color: Colors.white.withValues(alpha: 0.88),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DuaCover {
  const _DuaCover({
    required this.start,
    required this.end,
    required this.icon,
    required this.arabicTitle,
    required this.attribution,
    required this.unitLabel,
    required this.fallbackCount,
  });

  final Color start;
  final Color end;
  final IconData icon;
  final String arabicTitle;
  final String attribution;
  final String unitLabel;
  final String fallbackCount;
}

_DuaCover _duaCoverFor(String key) => switch (key) {
      'mafatih' => const _DuaCover(
          start: Color(0xFF8C6216),
          end: Color(0xFF4A3107),
          icon: Icons.menu_book_rounded,
          arabicTitle: 'مفاتيح الجنان',
          attribution: 'شیخ عباس قمیؒ',
          unitLabel: 'عنوان',
          fallbackCount: '۶۷۷ عنوان',
        ),
      'sahifa_alawiyya' => const _DuaCover(
          start: Color(0xFF156480),
          end: Color(0xFF0C2D4D),
          icon: Icons.brightness_7_rounded,
          arabicTitle: 'الصحيفة العلوية',
          attribution: 'امام علی علیہ السلام',
          unitLabel: 'دعائیں',
          fallbackCount: '۱۶۰ دعائیں',
        ),
      'sahifa_fatimiyya' => const _DuaCover(
          start: Color(0xFF8E2B5A),
          end: Color(0xFF47122C),
          icon: Icons.spa_rounded,
          arabicTitle: 'الصحيفة الفاطمية',
          attribution: 'حضرت فاطمہ زہرا (س)',
          unitLabel: 'دعائیں',
          fallbackCount: '۶۵ دعائیں',
        ),
      'sahifa_baqariyya' => const _DuaCover(
          start: Color(0xFF8C5B19),
          end: Color(0xFF472B08),
          icon: Icons.wb_twilight_rounded,
          arabicTitle: 'الصحيفة الباقرية',
          attribution: 'امام محمد باقرؑ',
          unitLabel: 'دعائیں',
          fallbackCount: '۵۲ دعائیں',
        ),
      'sahifa_razaviyya' => const _DuaCover(
          start: Color(0xFF12727B),
          end: Color(0xFF093940),
          icon: Icons.mosque_rounded,
          arabicTitle: 'الصحيفة الرضوية',
          attribution: 'امام علی رضاؑ',
          unitLabel: 'دعائیں',
          fallbackCount: '۱۲۸ دعائیں',
        ),
      'sahifa_mahdiyya' => const _DuaCover(
          start: Color(0xFF4E399C),
          end: Color(0xFF23164F),
          icon: Icons.nights_stay_rounded,
          arabicTitle: 'الصحيفة المهدية',
          attribution: 'امام مہدی عج',
          unitLabel: 'دعائیں',
          fallbackCount: '۶۰ دعائیں',
        ),
      _ => const _DuaCover(
          start: Color(0xFF14664E),
          end: Color(0xFF0A382B),
          icon: Icons.auto_stories_rounded,
          arabicTitle: 'الصحيفة السجادية',
          attribution: 'امام زین العابدینؑ',
          unitLabel: 'دعائیں',
          fallbackCount: '۸۳ دعائیں',
        ),
    };
