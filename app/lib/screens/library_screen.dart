import 'dart:async';

import 'package:flutter/material.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_theme.dart';
import '../library_repository.dart';
import '../models.dart';
import '../reader_navigation.dart';
import '../text_utils.dart' show arabicNumerals, normalizeArabicUrdu;
import '../widgets/home_dashboard.dart';
import '../widgets/reader_display.dart';
import '../widgets/reader_kit.dart';
import '../widgets/reader_chrome.dart';
import '../widgets/chapter_wallpaper.dart';
import '../widgets/resume_card.dart';
import 'quran_screen.dart';
import 'search_screen.dart';

class LibraryHomeScreen extends StatefulWidget {
  const LibraryHomeScreen({
    super.key,
    required this.library,
    this.onOpenData,
  });

  final LibraryRepository library;
  final VoidCallback? onOpenData;

  @override
  State<LibraryHomeScreen> createState() => _LibraryHomeScreenState();
}

class _LibraryHomeScreenState extends State<LibraryHomeScreen> {
  @override
  Widget build(BuildContext context) {
    // The library rebuilds as soon as a download lands (catalogVersion), so a
    // freshly installed book appears in its container without pulling to
    // refresh.
    return ValueListenableBuilder<int>(
      valueListenable: widget.library.catalogVersion,
      builder: (context, _, __) => _buildHome(context),
    );
  }

  Widget _buildHome(BuildContext context) {
    // No top bar: the dashboard is the fifteen containers of the design — the
    // ShiaVerse rail, the prayer card, the five collections, آیت / حدیثِ وقت,
    // the tasbeeh dial and the search bar. The download notice and the search
    // index progress sit above it as one slim strip, and both disappear on
    // their own once they are done.
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: isDark ? null : Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: <Widget>[
            _HomeNoticeStrip(library: widget.library, onOpenData: widget.onOpenData),
            Expanded(
              child: HomeDashboard(
                library: widget.library,
                onOpenData: widget.onOpenData,
                onSearch: _openSearch,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The search bar on the dashboard opens the working search screen, with the
  /// keyboard already up: the bar is a door, the search screen is the room.
  void _openSearch() {
    unawaited(Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SearchScreen(
          library: widget.library,
          onOpenData: widget.onOpenData,
          autofocus: true,
        ),
      ),
    ));
  }
}

/// The one-line strip above the dashboard: what is not on the phone yet, and
/// how far the background search index has come. Nothing to say, no strip.
class _HomeNoticeStrip extends StatelessWidget {
  const _HomeNoticeStrip({required this.library, this.onOpenData});

  final LibraryRepository library;
  final VoidCallback? onOpenData;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<IndexBuildState>(
      valueListenable: library.indexProgress,
      builder: (context, state, _) {
        // Only published books count: the retired Khamenei definition stays
        // resolvable but is not a download, so it must not keep this strip
        // alive on a fully downloaded phone.
        final total = BookDefinition.installable.length;
        final installed = library.installedBooks
            .where(BookDefinition.isInstallable)
            .length;
        final missing = (total - installed).clamp(0, total);
        if (missing <= 0 && !state.active) return const SizedBox.shrink();
        final scheme = Theme.of(context).colorScheme;
        return Padding(
          padding: const EdgeInsets.fromLTRB(6, 2, 6, 0),
          child: Row(
            children: <Widget>[
              if (missing > 0)
                Expanded(
                  child: _NoticeChip(
                    icon: Icons.download_rounded,
                    label: installed == 0 ? 'ڈیٹا ڈاؤن لوڈ کریں' : missingBooksLabel(missing),
                    onTap: onOpenData,
                    color: kGold,
                    ink: kForest,
                  ),
                ),
              if (missing > 0 && state.active) const SizedBox(width: 8),
              if (state.active)
                Expanded(
                  child: _NoticeChip(
                    icon: Icons.search_rounded,
                    label: 'تلاش کی فہرست بن رہی ہے ${(state.progress * 100).round()}%',
                    color: scheme.primary,
                    ink: scheme.primary,
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// One small pill of the notice strip: an icon and one line of text.
class _NoticeChip extends StatelessWidget {
  const _NoticeChip({
    required this.icon,
    required this.label,
    required this.color,
    required this.ink,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final Color ink;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color.withValues(alpha: 0.16),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          child: Row(
            children: <Widget>[
              Icon(icon, size: 16, color: ink),
              const SizedBox(width: 6),
              Expanded(
                child: JustifiedText(
                  label,
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: ink),
                  maxLines: 1,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _IconBadge extends StatelessWidget {
  const _IconBadge({required this.icon, required this.color});

  final IconData icon;
  final Color color;

  /// The badge the book rows and the hadith grid draw.
  static const double size = 42;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(size * 0.34),
        boxShadow: <BoxShadow>[
          BoxShadow(color: color.withValues(alpha: 0.30), blurRadius: 10, offset: const Offset(0, 3)),
        ],
      ),
      child: Icon(icon, color: Colors.white, size: size * 0.52),
    );
  }
}

/// Bookmarks and settings: the two things the bottom panel does not carry.
class _BookCard extends StatelessWidget {
  const _BookCard({required this.book, required this.onTap, this.installed = true});

  final BookDefinition book;
  final VoidCallback onTap;
  final bool installed;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Opacity(
          opacity: installed ? 1 : 0.55,
          child: Padding(
            padding: const EdgeInsets.all(15),
            // Everything on the card is centred: the badge, the Urdu title,
            // the Latin title and the footer line all share one axis.
            child: Stack(
              children: [
                if (!installed)
                  PositionedDirectional(
                    top: 0,
                    start: 0,
                    child: Icon(Icons.download, size: 16, color: colors.error),
                  ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Center(child: _IconBadge(icon: Icons.menu_book_rounded, color: bookAccent(book))),
                    const Spacer(),
                    Text(
                      book.titleUrdu,
                      textAlign: TextAlign.center,
                      textDirection: TextDirection.rtl,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: kUrduFont,
                        height: 1.55,
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 7),
                    Text(
                      book.titleLatin,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontFamily: 'sans-serif', color: colors.onSurfaceVariant, fontSize: 11),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          installed ? 'ابواب دیکھیں' : 'ڈاؤن لوڈ درکار',
                          style: const TextStyle(fontSize: 12),
                        ),
                        const SizedBox(width: 5),
                        Icon(Icons.arrow_back_ios_new_rounded, color: colors.primary, size: 14),
                      ],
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

/// The احادیث section: every hadith book as a card in a two-column grid.
class HadithBooksScreen extends StatelessWidget {
  const HadithBooksScreen({super.key, required this.library, this.onOpenData});

  final LibraryRepository library;
  final VoidCallback? onOpenData;

  @override
  Widget build(BuildContext context) {
    final books = BookDefinition.hadithBooks;
    return Scaffold(
      appBar: AppBar(title: const JustifiedText('احادیث')),
      body: ValueListenableBuilder<int>(
        valueListenable: library.catalogVersion,
        builder: (context, _, __) => GridView.builder(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
          key: const PageStorageKey('hadith-grid'),
          itemCount: books.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 0.94,
          ),
          itemBuilder: (context, index) {
            final book = books[index];
            final installed = library.isInstalled(book);
            return _BookCard(
              book: book,
              installed: installed,
              onTap: () {
                if (!installed) {
                  onOpenData?.call();
                  return;
                }
                Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => ChapterListScreen(library: library, book: book),
                ));
              },
            );
          },
        ),
      ),
    );
  }
}

class ChapterListScreen extends StatefulWidget {
  const ChapterListScreen({
    super.key,
    required this.library,
    required this.book,
    this.focusChapterId,
  });

  final LibraryRepository library;
  final BookDefinition book;

  /// Scrolls the list to this chapter. Last-seen opens pass the chapter the
  /// passage belongs to, so back from the reader lands on that row.
  final int? focusChapterId;

  @override
  State<ChapterListScreen> createState() => _ChapterListScreenState();
}

class _ChapterListScreenState extends State<ChapterListScreen> {
  Future<List<Map<String, Object?>>>? _chapters;
  int? _focusChapterId;
  final TextEditingController _filter = TextEditingController();
  String _needle = '';
  String? _selectedChapter;

  @override
  void initState() {
    super.initState();
    _chapters = widget.library.getChapters(widget.book);
    _focusChapterId = widget.focusChapterId;
    if (_focusChapterId == null) unawaited(_focusLastRead());
  }

  @override
  void dispose() {
    _filter.dispose();
    super.dispose();
  }

  /// Opening the book itself should also show where the reader left off, not
  /// only a tap on the last-seen card.
  Future<void> _focusLastRead() async {
    final entry = await widget.library.getLastReadFor(widget.book.key);
    final sectionId = entry?.sectionId;
    if (!mounted || sectionId == null || sectionId == 0) return;
    final chapter = await widget.library.chapterIdFor(widget.book, sectionId);
    if (!mounted || chapter == null) return;
    setState(() => _focusChapterId = chapter);
  }

  /// Called after the reader closes so this book's saved position is current.
  void _refresh() {
    if (!mounted) return;
    setState(() {});
  }

  Future<void> _showSourcesSheet() async {
    final sources = await widget.library.getSahifaSources(widget.book);
    if (!mounted || sources.isEmpty) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => Directionality(
        textDirection: TextDirection.rtl,
        child: DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.55,
          maxChildSize: 0.85,
          builder: (_, scrollController) => ListView(
            controller: scrollController,
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
            children: <Widget>[
              JustifiedText(
                '${widget.book.titleUrdu} — مصادر و مآخذ',
                style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 12),
              for (final src in sources)
                Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  elevation: 0,
                  child: ListTile(
                    title: JustifiedText(
                      src.name,
                      style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600),
                    ),
                    subtitle: src.notes.isEmpty
                        ? null
                        : JustifiedText(
                            src.notes,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: Theme.of(sheetContext).colorScheme.onSurfaceVariant,
                            ),
                          ),
                    trailing: src.url.startsWith('http')
                        ? IconButton(
                            tooltip: 'اصل صفحہ کھولیں',
                            onPressed: () => unawaited(_openVerifiedSource(sheetContext, src.url)),
                            icon: const Icon(Icons.open_in_new_rounded, size: 18),
                          )
                        : null,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final book = widget.book;
    final library = widget.library;
    final hasStructuredChapters = const <String>{
      'sahifa_fatimiyya',
      'sahifa_baqariyya',
      'sahifa_razaviyya',
      'sahifa_mahdiyya',
    }.contains(book.key);
    final accent = bookAccent(book);
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: JustifiedText(book.titleUrdu),
        actions: <Widget>[
          if (hasStructuredChapters)
            TextButton.icon(
              onPressed: () => unawaited(_showSourcesSheet()),
              icon: const Icon(Icons.menu_book_outlined, size: 17),
              label: const Text('مصادر', style: TextStyle(fontFamily: kUrduFont, fontSize: 14)),
            ),
        ],
      ),
      body: FutureBuilder<List<Map<String, Object?>>>(
        future: _chapters,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) return ErrorPanel(error: snapshot.error.toString());
          final allChapters = snapshot.data ?? [];
          if (!hasStructuredChapters) {
            final focus = _focusChapterId;
            final focusIndex = focus == null
                ? -1
                : allChapters.indexWhere((row) => (_toInt(row['cid']) ?? 0) == focus);
            // Slot 0 is the "جاری رکھیں" row, so the chapter's list index is one
            // past its place in [allChapters].
            final initial = focusIndex < 0 ? 0 : focusIndex + 1;
            return ScrollablePositionedList.separated(
              padding: const EdgeInsets.all(16),
              initialScrollIndex: initial,
              itemCount: allChapters.length + 1,
              separatorBuilder: (_, index) =>
                  index == 0 ? const SizedBox(height: 12) : const SizedBox(height: 8),
              itemBuilder: (context, index) {
                if (index == 0) {
                  return ResumeCard(library: library, book: book, onOpened: _refresh);
                }
                final row = allChapters[index - 1];
                final cid = _toInt(row['cid']) ?? 0;
                final title = (row['title'] ?? '').toString();
                final highlighted = focus != null && cid == focus;
                return DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    border: highlighted ? Border.all(color: kGold, width: 1.8) : null,
                  ),
                  child: ChapterWallpaperCard(
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: highlighted
                            ? kGold
                            : Theme.of(context).colorScheme.primaryContainer,
                        child: Text('$index'),
                      ),
                      title: JustifiedText(
                        title,
                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
                      ),
                      trailing: const Icon(Icons.chevron_left),
                      onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                        builder: (_) => book.source == CorpusSource.sahifa
                            ? ReaderScreen(
                                library: library,
                                book: book,
                                sectionId: cid,
                                sectionTitle: title,
                              )
                            : SectionListScreen(
                                library: library,
                                book: book,
                                chapterId: cid,
                                chapterTitle: title,
                              ),
                      )),
                    ),
                  ),
                );
              },
            );
          }

          // Structured Sahifa layout (فاطمیہ، باقریہ، رضویہ، مہدیہ):
          // searchable, chapter-filterable, with chapter banners and purpose notes.
          final groups = <String>[];
          for (final row in allChapters) {
            final g = (row['chapter_title'] ?? '').toString().trim();
            if (g.isNotEmpty && !groups.contains(g)) groups.add(g);
          }
          final normNeedle = normalizeArabicUrdu(_needle);
          final chapters = allChapters.where((row) {
            final group = (row['chapter_title'] ?? '').toString().trim();
            if (_selectedChapter != null && group != _selectedChapter) return false;
            if (normNeedle.isEmpty) return true;
            final pool = normalizeArabicUrdu(
              '${row['title'] ?? ''} $group ${row['category'] ?? ''} '
              '${row['purpose'] ?? ''} ${row['locator'] ?? ''}',
            );
            return pool.contains(normNeedle);
          }).toList();
          final focus = _focusChapterId;

          return Directionality(
            textDirection: TextDirection.rtl,
            child: Column(
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
                  child: TextField(
                    controller: _filter,
                    textDirection: TextDirection.rtl,
                    onChanged: (v) => setState(() => _needle = v.trim()),
                    decoration: InputDecoration(
                      hintText:
                          '${arabicNumerals(allChapters.length)} دعاؤں میں عنوان یا موضوع تلاش کریں…',
                      hintStyle: const TextStyle(fontFamily: kUrduFont, fontSize: 14),
                      prefixIcon: Icon(Icons.search_rounded, size: 20, color: accent),
                      suffixIcon: _needle.isEmpty
                          ? null
                          : IconButton(
                              onPressed: () {
                                _filter.clear();
                                setState(() => _needle = '');
                              },
                              icon: const Icon(Icons.close_rounded, size: 18),
                            ),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    ),
                  ),
                ),
                if (groups.length > 1)
                  SizedBox(
                    height: 40,
                    child: ListView.separated(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      scrollDirection: Axis.horizontal,
                      itemCount: groups.length + 1,
                      separatorBuilder: (_, __) => const SizedBox(width: 6),
                      itemBuilder: (_, idx) {
                        final label = idx == 0 ? 'تمام ابواب' : groups[idx - 1];
                        final selected =
                            idx == 0 ? _selectedChapter == null : _selectedChapter == label;
                        return ChoiceChip(
                          label: Text(
                            label,
                            style: const TextStyle(fontFamily: kUrduFont, fontSize: 12.5),
                          ),
                          selected: selected,
                          onSelected: (_) => setState(() {
                            _selectedChapter = idx == 0 ? null : label;
                          }),
                          visualDensity: VisualDensity.compact,
                        );
                      },
                    ),
                  ),
                Expanded(
                  child: chapters.isEmpty
                      ? const CollectionMessage('اس تلاش سے کوئی دعا نہیں ملی۔')
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
                          itemCount: chapters.length + 1,
                          itemBuilder: (context, index) {
                            if (index == 0) {
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: ResumeCard(
                                  library: library,
                                  book: book,
                                  onOpened: _refresh,
                                ),
                              );
                            }
                            final row = chapters[index - 1];
                            final prevGroup = index > 1
                                ? (chapters[index - 2]['chapter_title'] ?? '').toString().trim()
                                : '';
                            final group = (row['chapter_title'] ?? '').toString().trim();
                            final showGroupHeader =
                                _selectedChapter == null && group.isNotEmpty && group != prevGroup;
                            final cid = _toInt(row['cid']) ?? 0;
                            final title = (row['title'] ?? '').toString();
                            final locator = (row['locator'] ?? 'دعا $index').toString();
                            final purpose = (row['purpose'] ?? '').toString().trim();
                            final category = (row['category'] ?? '').toString().trim();
                            final note = purpose.isNotEmpty ? purpose : category;
                            final highlighted = focus != null && cid == focus;

                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: <Widget>[
                                if (showGroupHeader)
                                  Padding(
                                    padding: EdgeInsets.only(top: index == 1 ? 2 : 14, bottom: 8),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 7,
                                      ),
                                      decoration: BoxDecoration(
                                        color: accent.withValues(alpha: dark ? 0.22 : 0.11),
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                          color: accent.withValues(alpha: dark ? 0.45 : 0.25),
                                        ),
                                      ),
                                      child: Text(
                                        group,
                                        style: TextStyle(
                                          fontFamily: kUrduFont,
                                          fontSize: 15,
                                          fontWeight: FontWeight.w700,
                                          color: dark
                                              ? Color.lerp(accent, Colors.white, 0.55)
                                              : accent,
                                        ),
                                      ),
                                    ),
                                  ),
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(18),
                                      border: highlighted
                                          ? Border.all(color: kGold, width: 1.8)
                                          : null,
                                    ),
                                    child: ChapterWallpaperCard(
                                      child: ListTile(
                                        contentPadding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 4,
                                        ),
                                        leading: Container(
                                          constraints: const BoxConstraints(minWidth: 46),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 6,
                                          ),
                                          decoration: BoxDecoration(
                                            color: highlighted
                                                ? kGold.withValues(alpha: 0.28)
                                                : accent.withValues(alpha: dark ? 0.24 : 0.13),
                                            borderRadius: BorderRadius.circular(12),
                                          ),
                                          child: Text(
                                            locator,
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              fontFamily: kUrduFont,
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w700,
                                              color: dark ? Colors.white : accent,
                                            ),
                                          ),
                                        ),
                                        title: JustifiedText(
                                          title,
                                          style: const TextStyle(
                                            fontSize: 17,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        subtitle: note.isEmpty
                                            ? null
                                            : Padding(
                                                padding: const EdgeInsets.only(top: 2),
                                                child: Text(
                                                  note,
                                                  maxLines: 2,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontFamily: kUrduFont,
                                                    fontSize: 12.5,
                                                    height: 1.35,
                                                    color: scheme.onSurfaceVariant,
                                                  ),
                                                ),
                                              ),
                                        trailing: const Icon(Icons.chevron_left),
                                        onTap: () => unawaited(
                                          Navigator.of(context)
                                              .push(MaterialPageRoute<void>(
                                                builder: (_) => ReaderScreen(
                                                  library: library,
                                                  book: book,
                                                  sectionId: cid,
                                                  sectionTitle: title,
                                                ),
                                              ))
                                              .then((_) => _refresh()),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class SectionListScreen extends StatefulWidget {
  const SectionListScreen({
    super.key,
    required this.library,
    required this.book,
    required this.chapterId,
    required this.chapterTitle,
    this.focusSectionId,
  });

  final LibraryRepository library;
  final BookDefinition book;
  final int chapterId;
  final String chapterTitle;

  /// The section the reader was opened from, so back from a last-seen passage
  /// shows that row instead of the top of the list.
  final int? focusSectionId;

  @override
  State<SectionListScreen> createState() => _SectionListScreenState();
}

class _SectionListScreenState extends State<SectionListScreen> {
  late final Future<List<Map<String, Object?>>> _sections =
      widget.library.getSections(widget.book, widget.chapterId);
  final TextEditingController _filter = TextEditingController();
  final ItemScrollController _sectionScroll = ItemScrollController();
  final ItemPositionsListener _sectionPositions = ItemPositionsListener.create();
  String _needle = '';

  int? _sectionNumber(String value) {
    final normalized = value.trim().runes.map((rune) {
      if (rune >= 0x0660 && rune <= 0x0669) return String.fromCharCode(48 + rune - 0x0660);
      if (rune >= 0x06f0 && rune <= 0x06f9) return String.fromCharCode(48 + rune - 0x06f0);
      return String.fromCharCode(rune);
    }).join();
    return int.tryParse(normalized);
  }

  void _jumpToSection(int count) {
    final number = _sectionNumber(_filter.text);
    if (number == null || number < 1 || number > count) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('۱ سے ${arabicNumerals(count)} تک نمبر لکھیں')),
      );
      return;
    }
    FocusScope.of(context).unfocus();
    if (_sectionScroll.isAttached) {
      _sectionScroll.scrollTo(index: number - 1, duration: const Duration(milliseconds: 300));
    }
  }

  @override
  void dispose() {
    _filter.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isEncyclopedia = widget.book.source == CorpusSource.encyclopedia;
    return Scaffold(
      appBar: AppBar(title: JustifiedText(widget.chapterTitle, maxLines: 1)),
      body: FutureBuilder<List<Map<String, Object?>>>(
        future: _sections,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) return ErrorPanel(error: snapshot.error.toString());
          final allSections = snapshot.data ?? [];
          if (allSections.isEmpty) {
            return const CollectionMessage('اس باب میں کوئی فصل موجود نہیں۔');
          }
          final normNeedle = normalizeArabicUrdu(_needle);
          final numericNeedle = _sectionNumber(_needle);
          final sections = (!isEncyclopedia || normNeedle.isEmpty || numericNeedle != null)
              ? allSections
              : allSections.where((row) {
                  final pool = normalizeArabicUrdu(
                    '${row['title'] ?? ''} ${row['excerpt'] ?? ''}',
                  );
                  return pool.contains(normNeedle);
                }).toList();
          final focus = widget.focusSectionId;
          final focusIndex = (focus == null || normNeedle.isNotEmpty)
              ? 0
              : sections.indexWhere((row) => _toInt(row['Secid']) == focus);

          Widget buildList() {
            if (sections.isEmpty) {
              return const CollectionMessage('اس تلاش سے کوئی مضمون نہیں ملا۔');
            }
            return ScrollablePositionedList.separated(
              key: isEncyclopedia ? ValueKey<String>('enc-sec-$normNeedle') : null,
              padding: const EdgeInsets.all(16),
              itemScrollController: _sectionScroll,
              itemPositionsListener: _sectionPositions,
              initialScrollIndex: focusIndex < 0 ? 0 : focusIndex,
              itemCount: sections.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final row = sections[index];
                final secid = _toInt(row['Secid']);
                final title = (row['title'] ?? '').toString();
                final sourceUrl = (row['source_url'] ?? '').toString();
                final excerpt = (row['excerpt'] ?? '').toString().trim();
                final length = _toInt(row['count']) ?? 0;
                final highlighted = focus != null && secid == focus;
                return DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    border: highlighted ? Border.all(color: kGold, width: 1.8) : null,
                  ),
                  child: ChapterWallpaperCard(
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      leading: isEncyclopedia
                          ? CircleAvatar(child: Text(arabicNumerals(allSections.indexOf(row) + 1)))
                          : const Icon(Icons.article_outlined),
                      title: JustifiedText(
                        title,
                        style: TextStyle(
                          fontSize: isEncyclopedia ? 17 : 16,
                          fontWeight: isEncyclopedia ? FontWeight.w700 : FontWeight.w500,
                        ),
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          if (isEncyclopedia && excerpt.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 2, bottom: 3),
                              child: Text(
                                excerpt,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                textDirection: TextDirection.rtl,
                                style: TextStyle(
                                  fontFamily: kUrduFont,
                                  fontSize: 12.5,
                                  height: 1.4,
                                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          JustifiedText(
                            isEncyclopedia
                                ? _articleSubtitle(length, partCount: _toInt(row['part_count']) ?? 0)
                                : 'فصل ${index + 1}',
                            style: TextStyle(
                              fontSize: 12,
                              color: Theme.of(context).colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          if (isEncyclopedia && sourceUrl.startsWith('http'))
                            IconButton(
                              tooltip: 'اصل صفحہ کھولیں',
                              visualDensity: VisualDensity.compact,
                              constraints: const BoxConstraints.tightFor(width: 34, height: 38),
                              padding: EdgeInsets.zero,
                              onPressed: () => _openVerifiedSource(context, sourceUrl),
                              icon: Icon(
                                Icons.open_in_new_rounded,
                                size: 18,
                                color: Theme.of(context).colorScheme.primary,
                              ),
                            ),
                          const Icon(Icons.chevron_left),
                        ],
                      ),
                      onTap: secid == null
                          ? null
                          : () => Navigator.of(context).push(MaterialPageRoute<void>(
                                builder: (_) => ReaderScreen(
                                  library: widget.library,
                                  book: widget.book,
                                  sectionId: secid,
                                  sectionTitle: title,
                                ),
                              )),
                    ),
                  ),
                );
              },
            );
          }

          if (!isEncyclopedia) return buildList();
          return Column(
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                child: TextField(
                  controller: _filter,
                  textDirection: TextDirection.rtl,
                  onChanged: (v) => setState(() => _needle = v.trim()),
                  onSubmitted: (_) {
                    if (_sectionNumber(_filter.text) != null) _jumpToSection(allSections.length);
                  },
                  decoration: InputDecoration(
                    hintText: 'عنوان تلاش کریں یا نمبر لکھ کر جائیں…',
                    hintStyle: const TextStyle(fontFamily: kUrduFont, fontSize: 14),
                    prefixIcon: const Icon(Icons.search_rounded, size: 20),
                    suffixIcon: numericNeedle != null
                        ? IconButton(
                            tooltip: 'نمبر پر جائیں',
                            onPressed: () => _jumpToSection(allSections.length),
                            icon: const Icon(Icons.subdirectory_arrow_left_rounded, size: 22),
                          )
                        : _needle.isEmpty ? null : IconButton(
                            onPressed: () {
                              _filter.clear();
                              setState(() => _needle = '');
                            },
                            icon: const Icon(Icons.close_rounded, size: 18),
                          ),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  ),
                ),
              ),
              Expanded(
                child: Row(
                  children: <Widget>[
                    Expanded(child: buildList()),
                    if (sections.isNotEmpty)
                      SizedBox(
                        width: 48,
                        child: Column(
                          children: <Widget>[
                            IconButton(
                              key: const ValueKey<String>('encyclopedia-start'),
                              tooltip: 'فہرست کے آغاز پر جائیں',
                              icon: const Icon(Icons.keyboard_double_arrow_up_rounded),
                              onPressed: () {
                                if (_sectionScroll.isAttached) {
                                  _sectionScroll.scrollTo(index: 0, duration: const Duration(milliseconds: 300));
                                }
                              },
                            ),
                            Expanded(
                              child: ValueListenableBuilder<Iterable<ItemPosition>>(
                                valueListenable: _sectionPositions.itemPositions,
                                builder: (context, positions, _) {
                                  final visible = positions.where((p) => p.itemTrailingEdge > 0).toList()
                                    ..sort((a, b) => a.index.compareTo(b.index));
                                  final index = visible.isEmpty ? 0 : visible.first.index;
                                  final maxIndex = sections.length - 1;
                                  return RotatedBox(
                                    quarterTurns: 1,
                                    child: Slider(
                                      key: const ValueKey<String>('encyclopedia-scrollbar'),
                                      value: maxIndex == 0 ? 0 : (index / maxIndex).clamp(0.0, 1.0),
                                      onChanged: maxIndex == 0 ? null : (value) {
                                        if (_sectionScroll.isAttached) {
                                          _sectionScroll.jumpTo(index: (value * maxIndex).round());
                                        }
                                      },
                                    ),
                                  );
                                },
                              ),
                            ),
                            IconButton(
                              key: const ValueKey<String>('encyclopedia-end'),
                              tooltip: 'فہرست کے اختتام پر جائیں',
                              icon: const Icon(Icons.keyboard_double_arrow_down_rounded),
                              onPressed: () {
                                if (_sectionScroll.isAttached) {
                                  _sectionScroll.scrollTo(index: sections.length - 1, duration: const Duration(milliseconds: 300));
                                }
                              },
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Opens a permanent source page in the browser; failures are spoken in Urdu
/// instead of silently doing nothing.
Future<void> _openVerifiedSource(BuildContext context, String url) async {
  final uri = Uri.tryParse(url);
  if (uri == null) return;
  final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
  if (opened || !context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
    const SnackBar(content: Text('لنک نہیں کھل سکا — انٹرنیٹ چیک کریں۔')),
  );
}

/// «مضمون • ۱۲ حصے • تقریباً ۳ منٹ» for an encyclopaedia article.
String _articleSubtitle(int characters, {int partCount = 0}) {
  if (characters <= 0) return 'مضمون';
  final minutes = (characters / 900).ceil().clamp(1, 90).toInt();
  final parts = partCount > 0 ? ' • ${arabicNumerals(partCount)} حصے' : '';
  return 'مضمون$parts • تقریباً ${arabicNumerals(minutes)} منٹ';
}

class ReaderScreen extends StatefulWidget {
  const ReaderScreen({
    super.key,
    required this.library,
    required this.book,
    this.recordId,
    this.sectionId,
    this.sectionTitle,
    this.searchQuery = '',
    this.studyFirstSectionId,
    this.studyLastSectionId,
  });

  final LibraryRepository library;
  final BookDefinition book;
  final int? recordId;
  final int? sectionId;
  final String? sectionTitle;
  final String searchQuery;

  /// Optional bounds used by Daily Study so next/previous stays in today's
  /// assigned section run. Ordinary library readers leave both null.
  final int? studyFirstSectionId;
  final int? studyLastSectionId;

  @override
  State<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends State<ReaderScreen> with ReaderDisplayMode<ReaderScreen> {
  final ItemScrollController _itemScrollController = ItemScrollController();

  List<Passage> _passages = [];
  int _initialIndex = 0;

  /// Every section (متن) of this book in reading order: (sectionId, title).
  List<(int, String)> _navSections = const [];
  bool _navBusy = false;

  int? get _currentSectionId =>
      widget.sectionId ?? (_passages.isNotEmpty ? _passages.first.sectionId : null);

  Future<void> _loadNavSections() async {
    try {
      final ordered = <(int, String)>[];
      final seen = <int>{};
      final chapters = await widget.library.getChapters(widget.book);
      for (final chapter in chapters) {
        final cid = _toInt(chapter['cid']) ?? _toInt(chapter['ID']) ?? 0;
        final sections = await widget.library.getSections(widget.book, cid);
        for (final section in sections) {
          final secId = _toInt(section['Secid']) ?? _toInt(section['ID']);
          if (secId != null && seen.add(secId)) {
            ordered.add((secId, (section['title'] ?? '').toString()));
          }
        }
      }
      if (mounted) setState(() => _navSections = ordered);
    } catch (_) {
      // Navigation is a convenience; reading must never fail because of it.
    }
  }

  int get _navIndex {
    final current = _currentSectionId;
    if (current == null) return -1;
    return _navSections.indexWhere((s) => s.$1 == current);
  }

  int get _studyFirstIndex {
    final id = widget.studyFirstSectionId;
    if (id == null) return 0;
    final index = _navSections.indexWhere((section) => section.$1 == id);
    return index < 0 ? 0 : index;
  }

  int get _studyLastIndex {
    final id = widget.studyLastSectionId;
    if (id == null) return _navSections.length - 1;
    final index = _navSections.indexWhere((section) => section.$1 == id);
    return index < 0 ? _navSections.length - 1 : index;
  }

  /// Opens the next/previous متن (section) — crossing chapter boundaries —
  /// replacing this reader so the back button still returns to the lists.
  void _openAdjacentSection(int delta) {
    final index = _navIndex;
    if (_navBusy || index < 0) return;
    final targetIndex = index + delta;
    if (targetIndex < _studyFirstIndex || targetIndex > _studyLastIndex) return;
    if (targetIndex < 0 || targetIndex >= _navSections.length) return;
    _navBusy = true;
    final (secId, title) = _navSections[targetIndex];
    Navigator.of(context).pushReplacement(MaterialPageRoute<void>(
      builder: (_) => ReaderScreen(
        library: widget.library,
        book: widget.book,
        sectionId: secId,
        sectionTitle: title.isEmpty ? widget.book.titleUrdu : title,
        studyFirstSectionId: widget.studyFirstSectionId,
        studyLastSectionId: widget.studyLastSectionId,
      ),
    ));
  }

  bool _loading = true;
  String? _error;
  ReaderPreferences _preferences = const ReaderPreferences();

  @override
  void initState() {
    super.initState();
    unawaited(_load());
    unawaited(_loadNavSections());
  }


  Future<void> _load() async {
    try {
      final preferences = await ReaderPreferences.load(bookKey: widget.book.key);
      List<Passage> passages;
      if (widget.recordId != null) {
        final passage = await widget.library.getPassageById(widget.book, widget.recordId!);
        if (passage == null) {
          passages = [];
        } else if (passage.sectionId != null) {
          passages = await widget.library.getSectionPassages(widget.book, passage.sectionId!);
          if (!passages.any((item) => item.recordId == passage.recordId)) passages.add(passage);
        } else {
          passages = [passage];
        }
      } else if (widget.sectionId != null) {
        passages = await widget.library.getSectionPassages(widget.book, widget.sectionId!);
      } else {
        passages = [];
      }
      var index = passages.indexWhere((passage) => passage.recordId == widget.recordId);
      if (index < 0) index = 0;
      if (mounted) {
        setState(() {
          _preferences = preferences;
          _passages = passages;
          _initialIndex = index;
          _loading = false;
        });
        if (passages.isNotEmpty) {
          final current = passages[index.clamp(0, passages.length - 1)];
          unawaited(widget.library.saveLastRead(
            bookKey: widget.book.key,
            recordId: current.recordId,
            sectionId: current.sectionId,
            title: current.sectionTitle,
            reference: readingReference(widget.book, current),
          ));
        }
        if (widget.recordId != null && passages.isNotEmpty) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (_itemScrollController.isAttached) {
              _itemScrollController.jumpTo(index: index, alignment: 0.04);
            }
          });
        }
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = error.toString();
          _loading = false;
        });
      }
    }
  }

  @override
  void dispose() {
    disposeReaderDisplay();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = _preferences.palette;
    return ReaderScaffold(
      book: widget.book,
      title: widget.sectionTitle ?? widget.book.titleUrdu,
      preferences: _preferences,
      onPreferencesChanged: (value) => setState(() => _preferences = value),
      fullScreen: readerFullScreen,
      overlay: readerDisplayOverlay(context),
      actions: <Widget>[
        // Encyclopaedia articles are Urdu prose, so the matn switch would
        // blank the page; every Arabic-bearing book gets it.
        if (widget.book.source != CorpusSource.encyclopedia)
          ReaderScriptToggle(
            preferences: _preferences,
            onChanged: (value) => setState(() => _preferences = value),
          ),
        readerDisplayActions(context, color: palette.accent),
      ],
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? ErrorPanel(error: _error!)
              : _passages.isEmpty
                  ? const CollectionMessage('اس حصے میں متن موجود نہیں۔')
                  : SelectionArea(
                      child: ScrollablePositionedList.builder(
                      key: PageStorageKey('reader-${widget.book.key}-${widget.sectionId ?? widget.recordId}'),
                      itemScrollController: _itemScrollController,
                      scrollOffsetController: scrollOffsetController,
                      initialScrollIndex: _initialIndex,
                      itemCount: _passages.length + 1,
                      // Long chapters kept every card alive, which grew the
                      // element tree until the GC ran mid-scroll.
                      addAutomaticKeepAlives: false,
                      minCacheExtent: 350,
                      padding: const EdgeInsets.fromLTRB(14, 8, 14, 112),
                      itemBuilder: (context, index) {
                        if (index >= _passages.length) {
                          final navIndex = _navIndex;
                          final hasSectionNav = navIndex >= 0 && _navSections.length > 1;
                          final articleId = _currentSectionId;
                          final related = widget.book.source == CorpusSource.encyclopedia &&
                              articleId != null;
                          if (!hasSectionNav && !related) {
                            return const SizedBox.shrink();
                          }
                          // Passage-by-passage buttons were removed from the
                          // end of the reader. Keep only the useful jump to a
                          // different text/chapter when one exists, preceded by
                          // the collection's own closing block.
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              // Every reference opens its own page: the
                              // direct source links readers asked for.
                              if (related)
                                EncyclopediaSourceLinks(
                                  library: widget.library,
                                  book: widget.book,
                                  articleId: articleId,
                                ),
                              if (related)
                                EncyclopediaRelatedStrip(
                                  library: widget.library,
                                  book: widget.book,
                                  articleId: articleId,
                                ),
                              if (related)
                                EncyclopediaLicenseNote(
                                  library: widget.library,
                                  book: widget.book,
                                  articleId: articleId,
                                ),
                              if (hasSectionNav)
                                ReaderPrevNextBar(
                                  key: const ValueKey<String>('reader-section-prev-next'),
                                  hasPrevious: navIndex > _studyFirstIndex,
                                  hasNext: navIndex < _studyLastIndex,
                                  onPrevious: () => _openAdjacentSection(-1),
                                  onNext: () => _openAdjacentSection(1),
                                  previousLabel: 'پچھلا متن',
                                  nextLabel: 'اگلا متن',
                                  label: 'متن ${navIndex - _studyFirstIndex + 1} از ${_studyLastIndex - _studyFirstIndex + 1}',
                                ),
                            ],
                          );
                        }
                        return PassageCard(
                        key: ValueKey('${widget.book.key}-${_passages[index].recordId}'),
                        library: widget.library,
                        book: widget.book,
                        passage: _passages[index],
                        palette: palette,
                        fontScale: _preferences.fontScale,
                        // Encyclopaedia articles are Urdu prose; the
                        // Arabic-only reader option would leave them blank.
                        script: widget.book.source == CorpusSource.encyclopedia
                            ? 'urdu'
                            : (widget.searchQuery.isEmpty ? _preferences.script : 'both'),
                        searchQuery: widget.searchQuery,
                        focusMatch: _passages[index].recordId == widget.recordId,
                        // Numbered within this section (۱، ۲، ۳…) — not the
                        // database row id, which reached 562276 and was
                        // mistaken for a hadith count that does not exist.
                        indexLabel: widget.book.source == CorpusSource.hadith
                            ? 'حدیث ${arabicNumerals(index + 1)}'
                            : null,
                        );
                      },
                      ),
                    ),
    );
  }
}

/// The licence card under an encyclopaedia article.
///
/// CC BY-SA 4.0 asks for three things a bare «source» link does not give: the
/// authors, the licence itself, and a statement that the text was changed.
/// The card names all three, links the licence deed and the article's own
/// revision history, and repeats the edition's attribution string from the
/// database instead of hard-coding it here.
class EncyclopediaLicenseNote extends StatelessWidget {
  const EncyclopediaLicenseNote({
    super.key,
    required this.library,
    required this.book,
    this.articleId,
  });

  final LibraryRepository library;
  final BookDefinition book;
  final int? articleId;

  Future<void> _open(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return FutureBuilder<EncyclopediaLicence>(
      future: library.encyclopediaLicense(articleId),
      builder: (context, snapshot) {
        final licence = snapshot.data ??
            const EncyclopediaLicence(
              license: 'CC BY-SA 4.0',
              licenseUrl: 'https://creativecommons.org/licenses/by-sa/4.0/',
              attribution: 'Urdu WikiShia contributors',
            );
        return Container(
          key: const ValueKey<String>('encyclopedia-license'),
          margin: const EdgeInsets.only(top: 6, bottom: 14),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHighest.withValues(alpha: 0.42),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.55)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Icon(Icons.copyright_rounded, size: 16, color: scheme.secondary),
                  const SizedBox(width: 6),
                  const Expanded(
                    child: JustifiedText(
                      'ماخذ و لائسنس',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                    ),
                  ),
                  Text(
                    licence.license,
                    textDirection: TextDirection.ltr,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: scheme.secondary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                licence.attribution,
                style: TextStyle(fontSize: 10.5, height: 1.5, color: scheme.onSurfaceVariant),
              ),
              if (licence.revisionId != null) ...<Widget>[
                const SizedBox(height: 4),
                Text(
                  'نقل کردہ نسخہ: ${licence.revisionId}',
                  style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
                ),
              ],
              const SizedBox(height: 6),
              JustifiedText(
                'اس ایپ میں متن کو حصوں میں ترتیب دیا گیا، ویکی کے رموز، سانچے اور '
                'ترمیمی کوڈ ہٹائے گئے؛ الفاظ کا مفہوم تبدیل نہیں کیا گیا۔ '
                'تبدیلیوں کے ساتھ یہ حصہ بھی ${licence.license} کے تحت ہی پیش کیا جاتا ہے۔',
                style: TextStyle(fontSize: 11.5, height: 1.6, color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: <Widget>[
                  OutlinedButton.icon(
                    key: const ValueKey<String>('encyclopedia-license-link'),
                    onPressed: () => unawaited(_open(licence.licenseUrl)),
                    style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact),
                    icon: const Icon(Icons.gavel_rounded, size: 15),
                    label: const Text('لائسنس', style: TextStyle(fontSize: 12)),
                  ),
                  if (licence.sourceUrl != null)
                    OutlinedButton.icon(
                      key: const ValueKey<String>('encyclopedia-source-link'),
                      onPressed: () => unawaited(_open(licence.sourceUrl!)),
                      style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact),
                      icon: const Icon(Icons.open_in_new_rounded, size: 15),
                      label: const Text('اصل مضمون', style: TextStyle(fontSize: 12)),
                    ),
                  if (licence.historyUrl != null)
                    OutlinedButton.icon(
                      key: const ValueKey<String>('encyclopedia-history-link'),
                      onPressed: () => unawaited(_open(licence.historyUrl!)),
                      style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact),
                      icon: const Icon(Icons.history_rounded, size: 15),
                      label: const Text('ترمیم کی تاریخ', style: TextStyle(fontSize: 12)),
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

/// The «مزید پڑھیں» row at the end of an encyclopaedia article.
///
/// Only links that resolve to an article inside this edition are shown, so a
/// tap never hits a dead end. The next article replaces the open one, keeping
/// the back button pointed at the list the reader came from.
class EncyclopediaRelatedStrip extends StatelessWidget {
  const EncyclopediaRelatedStrip({
    super.key,
    required this.library,
    required this.book,
    required this.articleId,
  });

  final LibraryRepository library;
  final BookDefinition book;
  final int articleId;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return FutureBuilder<List<({int id, String title})>>(
      future: library.getEncyclopediaRelated(book, articleId),
      builder: (context, snapshot) {
        final related = snapshot.data ?? const <({int id, String title})>[];
        if (related.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Icon(Icons.link_rounded, size: 17, color: scheme.secondary),
                  const SizedBox(width: 6),
                  const JustifiedText(
                    'مزید پڑھیں',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              const SizedBox(height: 7),
              Wrap(
                spacing: 7,
                runSpacing: 7,
                children: <Widget>[
                  for (final item in related)
                    ActionChip(
                      label: JustifiedText(item.title, style: const TextStyle(fontSize: 12.5)),
                      onPressed: () => Navigator.of(context).pushReplacement(
                        MaterialPageRoute<void>(
                          builder: (_) => ReaderScreen(
                            library: library,
                            book: book,
                            sectionId: item.id,
                            sectionTitle: item.title,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

/// «ماخذ — براہِ راست کھولیں»: every reference of an encyclopaedia article as
/// a tappable row.
///
/// The numbered ماخذ card above it keeps the bibliography readable in print;
/// this card is the one a reader uses to *check* a sentence. Each row opens its
/// own URL in the browser, so a Wikishia revision, a Wikipedia page and an
/// external article all lead to the exact page they came from.
class EncyclopediaSourceLinks extends StatelessWidget {
  const EncyclopediaSourceLinks({
    super.key,
    required this.library,
    required this.book,
    required this.articleId,
  });

  final LibraryRepository library;
  final BookDefinition book;
  final int articleId;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return FutureBuilder<List<({String text, String url})>>(
      future: library.getEncyclopediaReferences(book, articleId),
      builder: (context, snapshot) {
        final links = snapshot.data ?? const <({String text, String url})>[];
        if (links.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(top: 4, bottom: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Icon(Icons.library_books_outlined, size: 17, color: scheme.secondary),
                  const SizedBox(width: 6),
                  const Expanded(
                    child: JustifiedText(
                      'ماخذ — براہِ راست کھولیں',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                    ),
                  ),
                  Text(
                    '${links.length}',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: scheme.secondary),
                  ),
                ],
              ),
              const SizedBox(height: 7),
              for (final link in links)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Material(
                    color: scheme.surfaceContainerHighest.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => _openSource(context, link.url),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        child: Row(
                          children: <Widget>[
                            Icon(Icons.open_in_new_rounded, size: 15, color: scheme.secondary),
                            const SizedBox(width: 7),
                            Expanded(
                              child: Text(
                                _sourceLabel(link.text, link.url),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                textDirection: TextDirection.ltr,
                                style: TextStyle(fontSize: 12, height: 1.35, color: scheme.onSurfaceVariant),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 2),
              Text(
                'ہر لنک اصل صفحے پر لے جاتا ہے — انٹرنیٹ درکار ہے۔',
                style: TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant),
              ),
            ],
          ),
        );
      },
    );
  }

  /// A readable label: a descriptive reference keeps its Urdu text; a bare URL
  /// is shortened to «host/…/last-segment» so the row is not a wall of %-codes.
  static String _sourceLabel(String text, String url) {
    if (text.trim().isNotEmpty && text.trim() != url && !text.trim().startsWith('http')) {
      return text.trim();
    }
    final uri = Uri.tryParse(url);
    if (uri == null) return url;
    final decoded = Uri.decodeFull(uri.path.isEmpty ? '/' : uri.path);
    final tail = decoded.length > 58 ? '…${decoded.substring(decoded.length - 58)}' : decoded;
    return '${uri.host.isEmpty ? url : uri.host}$tail';
  }

  static Future<void> _openSource(BuildContext context, String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (opened || !context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('لنک نہیں کھل سکا — انٹرنیٹ چیک کریں۔')),
    );
  }
}

/// Bookmarks and notes for every collection, behind one tabbed screen.
class SavedItemsScreen extends StatelessWidget {
  const SavedItemsScreen({super.key, required this.library});

  final LibraryRepository library;

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const JustifiedText('محفوظات'),
          bottom: const TabBar(tabs: [Tab(text: 'محفوظ عنوانات'), Tab(text: 'نوٹس')]),
        ),
        body: TabBarView(
          children: [
            BookmarksScreen(library: library),
            NotesScreen(library: library),
          ],
        ),
      ),
    );
  }
}

class NotesScreen extends StatelessWidget {
  const NotesScreen({super.key, required this.library});

  final LibraryRepository library;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<(BookDefinition, Passage, String)>>(
      future: library.getNotes(),
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        final items = snapshot.data ?? [];
        if (items.isEmpty) return const CollectionMessage('ابھی کوئی نوٹ محفوظ نہیں۔', icon: Icons.edit_note);
        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: items.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final (book, passage, note) = items[index];
            return Card(
              child: ListTile(
                title: JustifiedText(
                  passage.sectionTitle.isNotEmpty ? passage.sectionTitle : book.titleUrdu,
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                  maxLines: 1,
                ),
                subtitle: JustifiedText(note, maxLines: 3),
                trailing: const Icon(Icons.chevron_left),
                onTap: () => pushReaderFor(
                  context,
                  library: library,
                  book: book,
                  passage: passage,
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class BookmarksScreen extends StatelessWidget {
  const BookmarksScreen({super.key, required this.library});

  final LibraryRepository library;

  Future<List<(BookDefinition, Passage)>> _load() async {
    final targets = await library.getBookmarks();
    final output = <(BookDefinition, Passage)>[];
    for (final target in targets) {
      final book = BookDefinition.byKey(target.book);
      if (book == null || !library.isInstalled(book)) continue;
      try {
        final passage = await library.getPassageById(book, target.recordId);
        if (passage != null) output.add((book, passage));
      } catch (_) {
        continue;
      }
    }
    return output;
  }

  @override
  Widget build(BuildContext context) {
    // Surahs are saved whole («مکمل سورة محفوظ کریں» on the Quran list), so
    // they live above the verse bookmarks instead of inside one book's grid.
    return Column(
      children: <Widget>[
        _SavedSurahsStrip(library: library),
        Expanded(child: _verseBookmarks(context)),
      ],
    );
  }

  Widget _verseBookmarks(BuildContext context) {
    return FutureBuilder<List<(BookDefinition, Passage)>>(
      future: _load(),
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        final items = snapshot.data ?? [];
        if (items.isEmpty) {
          return const CollectionMessage('ابھی کچھ محفوظ نہیں کیا گیا۔', icon: Icons.bookmark_border);
        }
        // Step 1: a GRID of just those books that actually have bookmarks.
        final grouped = <String, List<(BookDefinition, Passage)>>{};
        for (final item in items) {
          grouped.putIfAbsent(item.$1.key, () => []).add(item);
        }
        final books = grouped.values.map((list) => list.first.$1).toList();
        return GridView.builder(
          key: const ValueKey<String>('bookmarks-book-grid'),
          padding: const EdgeInsets.all(16),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 0.92,
          ),
          itemCount: books.length,
          itemBuilder: (context, index) {
            final book = books[index];
            final bookItems = grouped[book.key]!;
            final accent = bookAccent(book);
            return Card(
              key: ValueKey<String>('bookmarks-grid-${book.key}'),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => _BookBookmarksScreen(library: library, book: book, items: bookItems),
                )),
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topRight,
                      end: Alignment.bottomLeft,
                      colors: [accent.withValues(alpha: 0.24), accent.withValues(alpha: 0.07)],
                    ),
                  ),
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: Container(
                          width: 46, height: 46,
                          decoration: BoxDecoration(color: accent, borderRadius: BorderRadius.circular(14)),
                          child: const Icon(Icons.menu_book_rounded, color: Colors.white, size: 24),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Expanded(
                        child: JustifiedText(book.titleUrdu,
                            style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.bold), maxLines: 3),
                      ),
                      Row(children: [
                        Icon(Icons.bookmark_rounded, size: 16, color: accent),
                        const SizedBox(width: 4),
                        Text('${bookItems.length} محفوظ', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: accent)),
                        const Spacer(),
                        const Icon(Icons.chevron_left, size: 18),
                      ]),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

/// The whole surahs the reader saved, as a horizontal shelf above the verse
/// bookmarks. Tapping one opens it at the first ayah; the small × removes it.
class _SavedSurahsStrip extends StatefulWidget {
  const _SavedSurahsStrip({required this.library});

  final LibraryRepository library;

  @override
  State<_SavedSurahsStrip> createState() => _SavedSurahsStripState();
}

class _SavedSurahsStripState extends State<_SavedSurahsStrip> {
  late Future<(List<int>, List<QuranSurah>)> _load = _loadBoth();

  Future<(List<int>, List<QuranSurah>)> _loadBoth() async {
    final saved = await widget.library.getSurahBookmarks();
    if (saved.isEmpty) return (saved, const <QuranSurah>[]);
    final surahs = await widget.library.getSurahs();
    return (saved, surahs.where((surah) => saved.contains(surah.number)).toList());
  }

  Future<void> _remove(int number) async {
    await widget.library.toggleSurahBookmark(number);
    if (!mounted) return;
    setState(() {
      // Re-read the shelf: the removed chip must disappear immediately.
      _load = _loadBoth();
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<(List<int>, List<QuranSurah>)>(
      future: _load,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const SizedBox.shrink();
        }
        final surahs = snapshot.data?.$2 ?? const <QuranSurah>[];
        if (surahs.isEmpty) return const SizedBox.shrink();
        final scheme = Theme.of(context).colorScheme;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 6),
              child: Row(
                children: <Widget>[
                  Icon(Icons.auto_stories_rounded, size: 18, color: kGold),
                  const SizedBox(width: 6),
                  const JustifiedText('محفوظ سورتیں',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                  const Spacer(),
                  Text('${surahs.length}', style: TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant)),
                ],
              ),
            ),
            SizedBox(
              height: 78,
              child: ListView.separated(
                key: const ValueKey<String>('saved-surah-strip'),
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: surahs.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final surah = surahs[index];
                  return Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                        builder: (_) => SurahReaderScreen(library: widget.library, surah: surah),
                      )),
                      child: Ink(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          gradient: LinearGradient(
                            begin: Alignment.topRight,
                            end: Alignment.bottomLeft,
                            colors: <Color>[
                              kGold.withValues(alpha: 0.22),
                              kForest.withValues(alpha: 0.18),
                            ],
                          ),
                          border: Border.all(color: kGold.withValues(alpha: 0.45)),
                        ),
                        padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
                        child: Row(
                          children: <Widget>[
                            IconButton(
                              key: ValueKey<String>('saved-surah-remove-${surah.number}'),
                              visualDensity: VisualDensity.compact,
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
                              icon: const Icon(Icons.close_rounded, size: 15),
                              onPressed: () => unawaited(_remove(surah.number)),
                            ),
                            const SizedBox(width: 4),
                            Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                JustifiedText(
                                  surah.nameUrdu.isEmpty ? surah.nameArabic : surah.nameUrdu,
                                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                                  maxLines: 1,
                                ),
                                Text(
                                  'سورة ${arabicNumerals(surah.number)} • ${arabicNumerals(surah.verseCount)} آیات',
                                  style: TextStyle(fontSize: 10.5, color: scheme.onSurfaceVariant),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Step 2: ONE book's bookmarks, as a simple list. Reached by tapping that
/// book's card in the bookmarks grid.
class _BookBookmarksScreen extends StatelessWidget {
  const _BookBookmarksScreen({required this.library, required this.book, required this.items});

  final LibraryRepository library;
  final BookDefinition book;
  final List<(BookDefinition, Passage)> items;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: JustifiedText(book.titleUrdu, maxLines: 1)),
      body: ListView.separated(
        key: ValueKey<String>('bookmarks-list-${book.key}'),
        padding: const EdgeInsets.all(16),
        itemCount: items.length,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          final (itemBook, passage) = items[index];
          final preview = passage.urdu.isNotEmpty
              ? passage.urdu
              : (passage.arabic.isNotEmpty ? passage.arabic : passage.commentary);
          return Card(
            child: ListTile(
              title: JustifiedText(
                passage.sectionTitle.isNotEmpty ? passage.sectionTitle : itemBook.titleUrdu,
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                maxLines: 1,
              ),
              subtitle: JustifiedText(preview, maxLines: 2),
              trailing: const Icon(Icons.chevron_left),
              onTap: () => pushReaderFor(context, library: library, book: itemBook, passage: passage),
            ),
          );
        },
      ),
    );
  }
}

int? _toInt(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '');
}
