import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_theme.dart';
import '../library_repository.dart';
import '../models.dart';
import '../text_utils.dart' show arabicNumerals, normalizeArabicUrdu;
import '../widgets/reader_kit.dart';
import '../widgets/resume_card.dart';
import 'library_screen.dart';

/// **نئی کتابیں** — reachable from **Xplore** and showcasing newly added books:
/// the upgraded 3,894-article Urdu WikiShia **اثنا عشری انسائکلوپیڈیا** plus
/// quick links to the four newly added Sahifa collections.
class NewBooksScreen extends StatefulWidget {
  const NewBooksScreen({
    super.key,
    required this.library,
    this.onOpenData,
  });

  final LibraryRepository library;
  final VoidCallback? onOpenData;

  @override
  State<NewBooksScreen> createState() => _NewBooksScreenState();
}

class _NewBooksScreenState extends State<NewBooksScreen> {
  static const List<String> _newSahifaKeys = <String>[
    'sahifa_fatimiyya',
    'sahifa_baqariyya',
    'sahifa_razaviyya',
    'sahifa_mahdiyya',
  ];

  @override
  void initState() {
    super.initState();
    widget.library.catalogVersion.addListener(_onCatalogChange);
  }

  @override
  void dispose() {
    widget.library.catalogVersion.removeListener(_onCatalogChange);
    super.dispose();
  }

  void _onCatalogChange() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final books = BookDefinition.newBooks;
    final newSahifas = <BookDefinition>[
      for (final key in _newSahifaKeys)
        if (BookDefinition.byKey(key) != null) BookDefinition.byKey(key)!,
    ];
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const JustifiedText('نئی کتابیں')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
        children: <Widget>[
          for (final book in books)
            _EncyclopediaShelfCard(
              library: widget.library,
              book: book,
              onOpen: () => _openEncyclopedia(book),
              onDownload: widget.onOpenData,
            ),
          if (newSahifas.isNotEmpty) ...<Widget>[
            const SizedBox(height: 18),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Row(
                children: <Widget>[
                  Icon(Icons.auto_stories_rounded, size: 18, color: scheme.primary),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: JustifiedText(
                      'چار نئے صحائفِ ادعیہ',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            for (final sahifa in newSahifas) ...<Widget>[
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                  side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.65)),
                ),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: bookAccent(sahifa).withValues(alpha: 0.16),
                    child: Icon(Icons.menu_book_rounded, color: bookAccent(sahifa), size: 20),
                  ),
                  title: JustifiedText(
                    sahifa.titleUrdu,
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                  ),
                  subtitle: JustifiedText(
                    sahifa.description,
                    maxLines: 1,
                    style: TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant),
                  ),
                  trailing: Icon(
                    widget.library.isInstalled(sahifa)
                        ? Icons.chevron_left_rounded
                        : Icons.download_rounded,
                  ),
                  onTap: () {
                    if (!widget.library.isInstalled(sahifa)) {
                      widget.onOpenData?.call();
                      return;
                    }
                    unawaited(Navigator.of(context).push(MaterialPageRoute<void>(
                      builder: (_) => ChapterListScreen(library: widget.library, book: sahifa),
                    )));
                  },
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }

  void _openEncyclopedia(BookDefinition book) {
    unawaited(Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => EncyclopediaBrowseScreen(
        library: widget.library,
        book: book,
        onOpenData: widget.onOpenData,
      ),
    )));
  }
}

class _EncyclopediaShelfCard extends StatelessWidget {
  const _EncyclopediaShelfCard({
    required this.library,
    required this.book,
    required this.onOpen,
    this.onDownload,
  });

  final LibraryRepository library;
  final BookDefinition book;
  final VoidCallback onOpen;
  final VoidCallback? onDownload;

  @override
  Widget build(BuildContext context) {
    final installed = library.isInstalled(book);
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: kGold.withValues(alpha: 0.50), width: 1.1),
      ),
      child: InkWell(
        onTap: installed ? onOpen : onDownload ?? onOpen,
        child: Ink(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: <Color>[Color(0xFF1F3E5B), Color(0xFF3A205C), Color(0xFF1C0E34)],
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Container(
                      padding: const EdgeInsets.all(11),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(15),
                        border: Border.all(color: kGold.withValues(alpha: 0.55)),
                      ),
                      child: const Icon(
                        Icons.travel_explore_rounded,
                        color: Color(0xFFF6DC9B),
                        size: 26,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          JustifiedText(
                            book.titleUrdu,
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                          const Text(
                            '4000 کے قریب مضامین پر مشتمل',
                            textDirection: TextDirection.rtl,
                            style: TextStyle(
                              fontFamily: kUrduFont,
                              fontSize: 13.5,
                              color: Color(0xFFF6DC9B),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  'اردو ویکی شیعہ سے ماخوذ ۳,۸۹۴ جامع مضامین، ۲۷,۷۵۱ حصے، ۸۷,۵۱۵ حوالہ جات، '
                  '۱۴,۶۱۷ متبادل نام اور ۲۹ منتخب موضوعاتی فہرستیں — مکمل آف لائن مطالعہ۔',
                  textDirection: TextDirection.rtl,
                  style: TextStyle(
                    fontFamily: kUrduFont,
                    fontSize: 14,
                    height: 1.55,
                    color: Colors.white.withValues(alpha: 0.88),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: <Widget>[
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFFF4D58D),
                        foregroundColor: const Color(0xFF1A1030),
                      ),
                      onPressed: installed ? onOpen : onDownload ?? onOpen,
                      icon: Icon(installed ? Icons.menu_book_rounded : Icons.download_rounded),
                      label: Text(
                        installed ? 'انسائکلوپیڈیا کھولیں' : 'ڈاؤن لوڈ کریں (~18 MB)',
                        style: const TextStyle(fontFamily: kUrduFont, fontWeight: FontWeight.w700),
                      ),
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
                      ),
                      child: const Text(
                        'CC BY-SA 4.0',
                        textDirection: TextDirection.ltr,
                        style: TextStyle(fontSize: 11, color: Colors.white),
                      ),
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

/// The front page of **اثنا عشری انسائکلوپیڈیا (ویکی شیعہ)**:
/// hero stats, instant title & alias search (plus full-text section search),
/// 12 Imams horizontal shelf, 29 curated topic hubs (via `topic_articles`),
/// 10 thematic chapters grid, and CC BY-SA 4.0 attribution.
class EncyclopediaBrowseScreen extends StatefulWidget {
  const EncyclopediaBrowseScreen({
    super.key,
    required this.library,
    required this.book,
    this.onOpenData,
  });

  final LibraryRepository library;
  final BookDefinition book;
  final VoidCallback? onOpenData;

  @override
  State<EncyclopediaBrowseScreen> createState() => _EncyclopediaBrowseScreenState();
}

class _EncyclopediaBrowseScreenState extends State<EncyclopediaBrowseScreen> {
  final TextEditingController _search = TextEditingController();
  Timer? _debounce;

  late Future<
      ({
        ({int articles, int sections, int references}) stats,
        List<Map<String, Object?>> imams,
        List<Map<String, Object?>> topics,
        List<Map<String, Object?>> chapters,
      })> _data;

  String _query = '';
  bool _searching = false;
  bool _searchingFullText = false;
  bool _fullTextLoaded = false;
  bool _showAllTopics = false;
  List<Map<String, Object?>> _titleHits = const [];
  List<SearchHit> _sectionHits = const [];
  int _sectionTotal = 0;

  @override
  void initState() {
    super.initState();
    _data = _load();
    widget.library.catalogVersion.addListener(_onCatalogChange);
  }

  @override
  void dispose() {
    widget.library.catalogVersion.removeListener(_onCatalogChange);
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _onCatalogChange() {
    if (!mounted) return;
    setState(() => _data = _load());
  }

  Future<
      ({
        ({int articles, int sections, int references}) stats,
        List<Map<String, Object?>> imams,
        List<Map<String, Object?>> topics,
        List<Map<String, Object?>> chapters,
      })> _load() async {
    if (!widget.library.isInstalled(widget.book)) {
      return (
        stats: (articles: 0, sections: 0, references: 0),
        imams: const <Map<String, Object?>>[],
        topics: const <Map<String, Object?>>[],
        chapters: const <Map<String, Object?>>[],
      );
    }
    final results = await Future.wait<Object>(<Future<Object>>[
      widget.library.encyclopediaStats(),
      widget.library.getEncyclopediaImams(),
      widget.library.getEncyclopediaTopics(),
      widget.library.getChapters(widget.book),
    ]);
    return (
      stats: results[0] as ({int articles, int sections, int references}),
      imams: results[1] as List<Map<String, Object?>>,
      topics: results[2] as List<Map<String, Object?>>,
      chapters: results[3] as List<Map<String, Object?>>,
    );
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      setState(() {
        _query = '';
        _titleHits = const [];
        _sectionHits = const [];
        _sectionTotal = 0;
        _searching = false;
        _searchingFullText = false;
        _fullTextLoaded = false;
      });
      return;
    }
    setState(() {
      _query = trimmed;
      _searching = true;
      _fullTextLoaded = false;
      _sectionHits = const [];
      _sectionTotal = 0;
    });
    _debounce = Timer(const Duration(milliseconds: 180), () => unawaited(_runTitleSearch(trimmed)));
  }

  Future<void> _runTitleSearch(String query) async {
    final rows = await widget.library.searchEncyclopediaArticles(query, limit: 60);
    if (!mounted || _query != query) return;
    setState(() {
      _titleHits = rows;
      _searching = false;
    });
  }

  Future<void> _runFullTextSearch(String query) async {
    if (query.isEmpty) return;
    setState(() => _searchingFullText = true);
    try {
      final page = await widget.library.searchPage(
        query,
        bookKey: widget.book.key,
        limit: 30,
      );
      if (!mounted || _query != query) return;
      setState(() {
        _sectionHits = page.hits;
        _sectionTotal = page.total;
        _searchingFullText = false;
        _fullTextLoaded = true;
      });
    } catch (_) {
      if (!mounted || _query != query) return;
      setState(() {
        _searchingFullText = false;
        _fullTextLoaded = true;
      });
    }
  }

  void _openArticle(int articleId, String title, {int? recordId, String query = ''}) {
    unawaited(
      Navigator.of(context)
          .push(MaterialPageRoute<void>(
            builder: (_) => ReaderScreen(
              library: widget.library,
              book: widget.book,
              sectionId: articleId,
              recordId: recordId,
              sectionTitle: title,
              searchQuery: query,
            ),
          ))
          .then((_) => _refresh()),
    );
  }

  void _openTopic(int topicId, String title, int count) {
    unawaited(
      Navigator.of(context)
          .push(MaterialPageRoute<void>(
            builder: (_) => EncyclopediaTopicArticlesScreen(
              library: widget.library,
              book: widget.book,
              topicId: topicId,
              topicTitle: title,
              articleCount: count,
            ),
          ))
          .then((_) => _refresh()),
    );
  }

  void _openChapter(int cid, String title) {
    unawaited(
      Navigator.of(context)
          .push(MaterialPageRoute<void>(
            builder: (_) => SectionListScreen(
              library: widget.library,
              book: widget.book,
              chapterId: cid,
              chapterTitle: title,
            ),
          ))
          .then((_) => _refresh()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final installed = widget.library.isInstalled(widget.book);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final scheme = Theme.of(context).colorScheme;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: JustifiedText(widget.book.titleUrdu),
          centerTitle: false,
        ),
        body: !installed
            ? _NotInstalledView(onDownload: widget.onOpenData)
            : FutureBuilder(
                future: _data,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snapshot.hasError) {
                    return ErrorPanel(error: snapshot.error.toString());
                  }
                  final data = snapshot.data!;
                  final topics = data.topics;
                  final visibleTopics = _showAllTopics ? topics : topics.take(12).toList();
                  final chapters = data.chapters;

                  return ListView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
                    children: <Widget>[
                      _HeroBanner(
                        articles: data.stats.articles,
                        sections: data.stats.sections,
                        references: data.stats.references,
                        topics: topics.length,
                      ),
                      const SizedBox(height: 12),
                      ResumeCard(
                        library: widget.library,
                        book: widget.book,
                        onOpened: _refresh,
                      ),
                      const SizedBox(height: 6),
                      _SearchBox(
                        controller: _search,
                        dark: dark,
                        scheme: scheme,
                        articleCount: data.stats.articles,
                        onChanged: _onQueryChanged,
                        onSubmitted: (value) {
                          final trimmed = value.trim();
                          if (trimmed.isEmpty) return;
                          _debounce?.cancel();
                          unawaited(_runTitleSearch(trimmed));
                          unawaited(_runFullTextSearch(trimmed));
                        },
                        onClear: () {
                          _search.clear();
                          _onQueryChanged('');
                        },
                      ),
                      if (_query.isNotEmpty) ...<Widget>[
                        const SizedBox(height: 14),
                        _SearchResultsView(
                          query: _query,
                          searching: _searching,
                          titleHits: _titleHits,
                          searchingFullText: _searchingFullText,
                          fullTextLoaded: _fullTextLoaded,
                          sectionHits: _sectionHits,
                          sectionTotal: _sectionTotal,
                          onSearchFullText: () => unawaited(_runFullTextSearch(_query)),
                          onOpenArticle: _openArticle,
                        ),
                      ] else ...<Widget>[
                        if (data.imams.isNotEmpty) ...<Widget>[
                          const SizedBox(height: 20),
                          _SectionHeader(
                            icon: Icons.auto_awesome_rounded,
                            title: 'ائمہ اثنا عشریہ علیہم السلام',
                            badge: '${arabicNumerals(data.imams.length)} سوانح',
                          ),
                          const SizedBox(height: 10),
                          SizedBox(
                            height: 112,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: data.imams.length,
                              separatorBuilder: (_, __) => const SizedBox(width: 10),
                              itemBuilder: (_, index) {
                                final row = data.imams[index];
                                final number = _asInt(row['number']) ?? (index + 1);
                                final id = _asInt(row['article_id']);
                                final title = (row['title'] ?? '').toString();
                                final chars = _asInt(row['count']) ?? 0;
                                return _ImamCard(
                                  number: number,
                                  title: title,
                                  characters: chars,
                                  dark: dark,
                                  onTap: id == null ? null : () => _openArticle(id, title),
                                );
                              },
                            ),
                          ),
                        ],
                        if (topics.isNotEmpty) ...<Widget>[
                          const SizedBox(height: 22),
                          _SectionHeader(
                            icon: Icons.local_offer_rounded,
                            title: 'منتخب موضوعات',
                            badge: '${arabicNumerals(topics.length)} موضوع',
                            actionLabel: topics.length > 12
                                ? (_showAllTopics ? 'مختصر کریں' : 'تمام دیکھیں')
                                : null,
                            onAction: topics.length > 12
                                ? () => setState(() => _showAllTopics = !_showAllTopics)
                                : null,
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: <Widget>[
                              for (final row in visibleTopics)
                                _TopicChip(
                                  title: (row['title'] ?? '').toString(),
                                  count: _asInt(row['related']) ?? 0,
                                  dark: dark,
                                  onTap: () {
                                    final id = _asInt(row['id']);
                                    if (id == null) return;
                                    _openTopic(
                                      id,
                                      (row['title'] ?? '').toString(),
                                      _asInt(row['related']) ?? 0,
                                    );
                                  },
                                ),
                            ],
                          ),
                        ],
                        if (chapters.isNotEmpty) ...<Widget>[
                          const SizedBox(height: 22),
                          _SectionHeader(
                            icon: Icons.grid_view_rounded,
                            title: 'موضوعاتی ابواب',
                            badge: '${arabicNumerals(chapters.length)} ابواب',
                          ),
                          const SizedBox(height: 10),
                          for (var i = 0; i < chapters.length; i += 2) ...<Widget>[
                            if (i > 0) const SizedBox(height: 10),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Expanded(
                                  child: _ChapterTile(
                                    row: chapters[i],
                                    dark: dark,
                                    onTap: () {
                                      final cid = _asInt(chapters[i]['cid']) ?? 0;
                                      _openChapter(cid, (chapters[i]['title'] ?? '').toString());
                                    },
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: i + 1 < chapters.length
                                      ? _ChapterTile(
                                          row: chapters[i + 1],
                                          dark: dark,
                                          onTap: () {
                                            final cid = _asInt(chapters[i + 1]['cid']) ?? 0;
                                            _openChapter(
                                              cid,
                                              (chapters[i + 1]['title'] ?? '').toString(),
                                            );
                                          },
                                        )
                                      : const SizedBox.shrink(),
                                ),
                              ],
                            ),
                          ],
                        ],
                        const SizedBox(height: 22),
                        EncyclopediaLicenseNote(
                          library: widget.library,
                          book: widget.book,
                        ),
                      ],
                    ],
                  );
                },
              ),
      ),
    );
  }
}

class _NotInstalledView extends StatelessWidget {
  const _NotInstalledView({this.onDownload});

  final VoidCallback? onDownload;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 24, 18, 36),
      children: <Widget>[
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            gradient: const LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: <Color>[Color(0xFF1F3E5B), Color(0xFF3A205C), Color(0xFF1A0D30)],
            ),
            border: Border.all(color: kGold.withValues(alpha: 0.55), width: 1.2),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Center(
                child: Container(
                  width: 62,
                  height: 62,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: kGold.withValues(alpha: 0.6)),
                  ),
                  child: const Icon(
                    Icons.travel_explore_rounded,
                    size: 32,
                    color: Color(0xFFF6DC9B),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'اثنا عشری انسائکلوپیڈیا',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: kUrduFont,
                  fontSize: 25,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                '4000 کے قریب مضامین پر مشتمل',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: kUrduFont,
                  fontSize: 15,
                  color: Color(0xFFF6DC9B),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'نیا اردو ویکی شیعہ ایڈیشن اب دستیاب ہے — ۳,۸۹۴ مکمل مضامین، ۲۹ موضوعاتی فہرستیں، '
                '۱۲ ائمہؑ کی سوانح اور ۸۷,۵۱۵ اصل حوالہ جات۔ ڈاؤن لوڈ حجم تقریباً ۱۸ MB ہے۔',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: kUrduFont,
                  fontSize: 14.5,
                  height: 1.6,
                  color: Colors.white.withValues(alpha: 0.88),
                ),
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFF4D58D),
                  foregroundColor: const Color(0xFF1A1030),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                onPressed: onDownload,
                icon: const Icon(Icons.download_rounded),
                label: const Text(
                  'انسائکلوپیڈیا ڈاؤن لوڈ کریں (~18 MB)',
                  style: TextStyle(
                    fontFamily: kUrduFont,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _HeroBanner extends StatelessWidget {
  const _HeroBanner({
    required this.articles,
    required this.sections,
    required this.references,
    required this.topics,
  });

  final int articles;
  final int sections;
  final int references;
  final int topics;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey<String>('encyclopedia-hero'),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: <Color>[Color(0xFF1D405C), Color(0xFF3A1E5A), Color(0xFF190C2E)],
        ),
        border: Border.all(color: kGold.withValues(alpha: 0.55), width: 1.15),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: const Color(0xFF200E3A).withValues(alpha: 0.35),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Stack(
        children: <Widget>[
          Positioned(
            left: -18,
            top: -18,
            child: Icon(
              Icons.travel_explore_rounded,
              size: 132,
              color: Colors.white.withValues(alpha: 0.06),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3.5),
                      decoration: BoxDecoration(
                        color: kGold.withValues(alpha: 0.22),
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(color: const Color(0xFFF6DC9B).withValues(alpha: 0.5)),
                      ),
                      child: const Text(
                        'اردو ویکی شیعہ • CC BY-SA 4.0',
                        style: TextStyle(
                          fontFamily: kUrduFont,
                          fontSize: 11.5,
                          color: Color(0xFFFFEAB5),
                        ),
                      ),
                    ),
                    const Spacer(),
                    Icon(Icons.verified_rounded, size: 18, color: kGold.withValues(alpha: 0.85)),
                  ],
                ),
                const SizedBox(height: 10),
                const Text(
                  'اثنا عشری انسائکلوپیڈیا',
                  style: TextStyle(
                    fontFamily: kUrduFont,
                    fontSize: 25,
                    height: 1.2,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '4000 کے قریب مضامین پر مشتمل — مکمل آف لائن اور اصل حوالہ جات کے ساتھ',
                  style: TextStyle(
                    fontFamily: kUrduFont,
                    fontSize: 13.5,
                    height: 1.35,
                    color: Colors.white.withValues(alpha: 0.84),
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.24),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
                  ),
                  child: Row(
                    children: <Widget>[
                      _StatCell(value: _formatCount(articles), label: 'مضامین'),
                      _StatDivider(),
                      _StatCell(value: _formatCount(sections), label: 'حصے'),
                      _StatDivider(),
                      _StatCell(value: _formatCount(references), label: 'حوالے'),
                      _StatDivider(),
                      _StatCell(value: _formatCount(topics), label: 'موضوعات'),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatCell extends StatelessWidget {
  const _StatCell({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              textDirection: TextDirection.ltr,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: Color(0xFFFFE4A3),
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: kUrduFont,
              fontSize: 11.5,
              height: 1.2,
              color: Colors.white.withValues(alpha: 0.82),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatDivider extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Container(
        width: 1,
        height: 26,
        color: Colors.white.withValues(alpha: 0.16),
      );
}

class _SearchBox extends StatelessWidget {
  const _SearchBox({
    required this.controller,
    required this.dark,
    required this.scheme,
    required this.articleCount,
    required this.onChanged,
    required this.onSubmitted,
    required this.onClear,
  });

  final TextEditingController controller;
  final bool dark;
  final ColorScheme scheme;
  final int articleCount;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onSubmitted;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: (dark ? kGold : scheme.primary).withValues(alpha: dark ? 0.35 : 0.22),
        ),
        color: dark ? scheme.surfaceContainerHigh : Colors.white,
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Colors.black.withValues(alpha: dark ? 0.22 : 0.05),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: TextField(
        key: const ValueKey<String>('encyclopedia-search'),
        controller: controller,
        textDirection: TextDirection.rtl,
        textInputAction: TextInputAction.search,
        onChanged: onChanged,
        onSubmitted: onSubmitted,
        style: const TextStyle(fontFamily: kUrduFont, fontSize: 16),
        decoration: InputDecoration(
          filled: false,
          border: InputBorder.none,
          hintText: articleCount > 0
              ? '${_formatCount(articleCount)} مضامین اور متبادل ناموں میں تلاش کریں…'
              : 'مضامین میں تلاش کریں…',
          hintStyle: TextStyle(
            fontFamily: kUrduFont,
            fontSize: 14.5,
            color: scheme.onSurfaceVariant.withValues(alpha: 0.78),
          ),
          prefixIcon: Icon(Icons.search_rounded, color: dark ? kGold : scheme.primary),
          suffixIcon: controller.text.isEmpty
              ? null
              : IconButton(
                  tooltip: 'صاف کریں',
                  onPressed: onClear,
                  icon: const Icon(Icons.close_rounded, size: 19),
                ),
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        ),
      ),
    );
  }
}

class _SearchResultsView extends StatelessWidget {
  const _SearchResultsView({
    required this.query,
    required this.searching,
    required this.titleHits,
    required this.searchingFullText,
    required this.fullTextLoaded,
    required this.sectionHits,
    required this.sectionTotal,
    required this.onSearchFullText,
    required this.onOpenArticle,
  });

  final String query;
  final bool searching;
  final List<Map<String, Object?>> titleHits;
  final bool searchingFullText;
  final bool fullTextLoaded;
  final List<SearchHit> sectionHits;
  final int sectionTotal;
  final VoidCallback onSearchFullText;
  final void Function(int articleId, String title, {int? recordId, String query}) onOpenArticle;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    if (searching) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 32),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                titleHits.isEmpty
                    ? 'عنوان یا متبادل نام میں کوئی مضمون نہیں ملا'
                    : '${arabicNumerals(titleHits.length)} متعلقہ مضامین',
                style: TextStyle(
                  fontFamily: kUrduFont,
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
            if (!fullTextLoaded && !searchingFullText)
              TextButton.icon(
                onPressed: onSearchFullText,
                icon: const Icon(Icons.manage_search_rounded, size: 18),
                label: const Text(
                  'مکمل متن میں تلاش',
                  style: TextStyle(fontFamily: kUrduFont, fontSize: 13.5),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        for (final row in titleHits) ...<Widget>[
          _ArticleResultCard(
            title: (row['title'] ?? '').toString(),
            excerpt: (row['excerpt'] ?? '').toString(),
            groupTitle: (row['group_title'] ?? '').toString(),
            matchedAlias: (row['matched_alias'] ?? '').toString(),
            characters: _asInt(row['count']) ?? 0,
            partCount: _asInt(row['part_count']) ?? 0,
            dark: dark,
            onTap: () {
              final id = _asInt(row['id']);
              if (id != null) {
                onOpenArticle(id, (row['title'] ?? '').toString(), query: query);
              }
            },
          ),
          const SizedBox(height: 8),
        ],
        if (searchingFullText)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: Center(child: CircularProgressIndicator(strokeWidth: 2.5)),
          )
        else if (fullTextLoaded) ...<Widget>[
          const SizedBox(height: 12),
          Text(
            sectionHits.isEmpty
                ? 'مکمل متن میں مزید نتائج نہیں ملے۔'
                : 'مکمل متن میں ${arabicNumerals(sectionTotal)} حصے ملے:',
            style: TextStyle(
              fontFamily: kUrduFont,
              fontSize: 14.5,
              fontWeight: FontWeight.w700,
              color: scheme.primary,
            ),
          ),
          const SizedBox(height: 8),
          for (final hit in sectionHits) ...<Widget>[
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.6)),
              ),
              child: ListTile(
                title: JustifiedText(
                  hit.passage.sectionTitle,
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    if (hit.passage.locator.isNotEmpty)
                      Text(
                        hit.passage.locator,
                        style: TextStyle(
                          fontFamily: kUrduFont,
                          fontSize: 12,
                          color: dark ? kGold : scheme.primary,
                        ),
                      ),
                    Text(
                      hit.passage.urdu,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: kUrduFont,
                        fontSize: 13,
                        height: 1.45,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
                trailing: const Icon(Icons.chevron_left_rounded),
                onTap: () {
                  final secId = hit.passage.sectionId;
                  if (secId != null) {
                    onOpenArticle(
                      secId,
                      hit.passage.sectionTitle,
                      recordId: hit.passage.recordId,
                      query: query,
                    );
                  }
                },
              ),
            ),
          ],
        ],
      ],
    );
  }
}

class _ArticleResultCard extends StatelessWidget {
  const _ArticleResultCard({
    required this.title,
    required this.excerpt,
    required this.groupTitle,
    required this.characters,
    required this.partCount,
    required this.dark,
    required this.onTap,
    this.matchedAlias = '',
    this.sourceUrl = '',
    this.onOpenSource,
  });

  final String title;
  final String excerpt;
  final String groupTitle;
  final String matchedAlias;
  final int characters;
  final int partCount;
  final bool dark;
  final String sourceUrl;
  final VoidCallback onTap;
  final VoidCallback? onOpenSource;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final minutes = (characters / 900).ceil().clamp(1, 90);
    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: scheme.outlineVariant.withValues(alpha: dark ? 0.5 : 0.7)),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Text(
                      title,
                      style: const TextStyle(
                        fontFamily: kUrduFont,
                        fontSize: 18,
                        height: 1.25,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (matchedAlias.isNotEmpty && matchedAlias != title) ...<Widget>[
                      const SizedBox(height: 4),
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: kGold.withValues(alpha: dark ? 0.22 : 0.14),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            'معروف بہ: $matchedAlias',
                            style: TextStyle(
                              fontFamily: kUrduFont,
                              fontSize: 11.5,
                              color: dark ? const Color(0xFFF6DC9B) : const Color(0xFF7B5610),
                            ),
                          ),
                        ),
                      ),
                    ],
                    if (excerpt.trim().isNotEmpty) ...<Widget>[
                      const SizedBox(height: 5),
                      Text(
                        excerpt.trim(),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: kUrduFont,
                          fontSize: 13.5,
                          height: 1.45,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: <Widget>[
                        if (groupTitle.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: scheme.primary.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(99),
                            ),
                            child: Text(
                              groupTitle,
                              style: TextStyle(
                                fontFamily: kUrduFont,
                                fontSize: 11.5,
                                color: dark ? const Color(0xFF9ED8C5) : scheme.primary,
                              ),
                            ),
                          ),
                        Text(
                          '${partCount > 0 ? '${arabicNumerals(partCount)} حصے • ' : ''}تقریباً ${arabicNumerals(minutes)} منٹ',
                          style: TextStyle(
                            fontFamily: kUrduFont,
                            fontSize: 11.5,
                            color: scheme.onSurfaceVariant.withValues(alpha: 0.82),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (onOpenSource != null && sourceUrl.startsWith('http'))
                IconButton(
                  tooltip: 'اصل صفحہ کھولیں',
                  visualDensity: VisualDensity.compact,
                  onPressed: onOpenSource,
                  icon: Icon(Icons.open_in_new_rounded, size: 18, color: scheme.primary),
                ),
              const Padding(
                padding: EdgeInsets.only(top: 4),
                child: Icon(Icons.chevron_left_rounded),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.icon,
    required this.title,
    required this.badge,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String badge;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Row(
      children: <Widget>[
        Icon(icon, size: 19, color: dark ? kGold : scheme.primary),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontFamily: kUrduFont,
              fontSize: 19,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2.5),
          decoration: BoxDecoration(
            color: (dark ? kGold : scheme.primary).withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(99),
          ),
          child: Text(
            badge,
            style: TextStyle(
              fontFamily: kUrduFont,
              fontSize: 11.5,
              color: dark ? const Color(0xFFF6DC9B) : scheme.primary,
            ),
          ),
        ),
        if (actionLabel != null && onAction != null) ...<Widget>[
          const SizedBox(width: 4),
          TextButton(
            onPressed: onAction,
            style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 8),
            ),
            child: Text(
              actionLabel!,
              style: const TextStyle(fontFamily: kUrduFont, fontSize: 13),
            ),
          ),
        ],
      ],
    );
  }
}

class _ImamCard extends StatelessWidget {
  const _ImamCard({
    required this.number,
    required this.title,
    required this.characters,
    required this.dark,
    this.onTap,
  });

  final int number;
  final String title;
  final int characters;
  final bool dark;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final minutes = (characters / 900).ceil().clamp(1, 90);
    return SizedBox(
      width: 148,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Ink(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              gradient: LinearGradient(
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
                colors: dark
                    ? const <Color>[Color(0xFF173D35), Color(0xFF0C221E)]
                    : const <Color>[Color(0xFF1E5B49), Color(0xFF11382C)],
              ),
              border: Border.all(color: kGold.withValues(alpha: 0.48), width: 1),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Container(
                        width: 28,
                        height: 28,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: kGold.withValues(alpha: 0.25),
                          border: Border.all(color: const Color(0xFFF6DC9B).withValues(alpha: 0.7)),
                        ),
                        child: Text(
                          arabicNumerals(number),
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFFFFEAB5),
                          ),
                        ),
                      ),
                      const Spacer(),
                      Icon(
                        Icons.chevron_left_rounded,
                        size: 16,
                        color: Colors.white.withValues(alpha: 0.65),
                      ),
                    ],
                  ),
                  const Spacer(),
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: kUrduFont,
                      fontSize: 15.5,
                      height: 1.2,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'تقریباً ${arabicNumerals(minutes)} منٹ',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: kUrduFont,
                      fontSize: 11,
                      color: const Color(0xFFF6DC9B).withValues(alpha: 0.85),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TopicChip extends StatelessWidget {
  const _TopicChip({
    required this.title,
    required this.count,
    required this.dark,
    required this.onTap,
  });

  final String title;
  final int count;
  final bool dark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: dark
          ? scheme.surfaceContainerHigh
          : scheme.primary.withValues(alpha: 0.06),
      shape: StadiumBorder(
        side: BorderSide(
          color: (dark ? kGold : scheme.primary).withValues(alpha: dark ? 0.34 : 0.24),
        ),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 6, 12, 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                title,
                style: TextStyle(
                  fontFamily: kUrduFont,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: scheme.onSurface,
                ),
              ),
              if (count > 0) ...<Widget>[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6.5, vertical: 1.5),
                  decoration: BoxDecoration(
                    color: (dark ? kGold : scheme.primary).withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    arabicNumerals(count),
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: dark ? const Color(0xFFF6DC9B) : scheme.primary,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ChapterTile extends StatelessWidget {
  const _ChapterTile({
    required this.row,
    required this.dark,
    required this.onTap,
  });

  final Map<String, Object?> row;
  final bool dark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final slug = (row['slug'] ?? '').toString();
    final title = (row['title'] ?? '').toString();
    final count = _asInt(row['count']) ?? 0;
    final style = _chapterStyle(slug);
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            color: dark
                ? Color.lerp(scheme.surfaceContainerHigh, style.color, 0.18)
                : Color.lerp(Colors.white, style.color, 0.08),
            border: Border.all(
              color: style.color.withValues(alpha: dark ? 0.45 : 0.28),
              width: 1,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: style.color.withValues(alpha: dark ? 0.30 : 0.16),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Icon(
                        style.icon,
                        size: 18,
                        color: dark ? Color.lerp(style.color, Colors.white, 0.45) : style.color,
                      ),
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: style.color.withValues(alpha: dark ? 0.25 : 0.14),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        _formatCount(count),
                        textDirection: TextDirection.ltr,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: dark ? Colors.white.withValues(alpha: 0.92) : style.color,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: kUrduFont,
                    fontSize: 16,
                    height: 1.25,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${arabicNumerals(count)} مضامین',
                  style: TextStyle(
                    fontFamily: kUrduFont,
                    fontSize: 11.5,
                    color: scheme.onSurfaceVariant,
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

/// Lists every article linked to one of the 29 curated encyclopedia topics
/// (`topic_articles`), with an instant in-topic search box and excerpts.
class EncyclopediaTopicArticlesScreen extends StatefulWidget {
  const EncyclopediaTopicArticlesScreen({
    super.key,
    required this.library,
    required this.book,
    required this.topicId,
    required this.topicTitle,
    required this.articleCount,
  });

  final LibraryRepository library;
  final BookDefinition book;
  final int topicId;
  final String topicTitle;
  final int articleCount;

  @override
  State<EncyclopediaTopicArticlesScreen> createState() =>
      _EncyclopediaTopicArticlesScreenState();
}

class _EncyclopediaTopicArticlesScreenState extends State<EncyclopediaTopicArticlesScreen> {
  late final Future<List<Map<String, Object?>>> _articles =
      widget.library.getEncyclopediaTopicArticles(widget.topicId);
  final TextEditingController _filter = TextEditingController();
  String _needle = '';

  @override
  void dispose() {
    _filter.dispose();
    super.dispose();
  }

  Future<void> _openUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (opened || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('لنک نہیں کھل سکا — انٹرنیٹ چیک کریں۔')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final scheme = Theme.of(context).colorScheme;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                widget.topicTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontFamily: kUrduFont, fontSize: 19),
              ),
              Text(
                '${arabicNumerals(widget.articleCount)} متعلقہ مضامین',
                style: TextStyle(
                  fontFamily: kUrduFont,
                  fontSize: 12,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        body: FutureBuilder<List<Map<String, Object?>>>(
          future: _articles,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return ErrorPanel(error: snapshot.error.toString());
            }
            final all = snapshot.data ?? const [];
            final normNeedle = normalizeArabicUrdu(_needle);
            final filtered = normNeedle.isEmpty
                ? all
                : all.where((row) {
                    final haystack = normalizeArabicUrdu(
                      '${row['title'] ?? ''} ${row['excerpt'] ?? ''} ${row['group_title'] ?? ''}',
                    );
                    return haystack.contains(normNeedle);
                  }).toList();
            return Column(
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: TextField(
                    controller: _filter,
                    textDirection: TextDirection.rtl,
                    onChanged: (v) => setState(() => _needle = v.trim()),
                    decoration: InputDecoration(
                      hintText: 'اس موضوع میں فلٹر کریں…',
                      hintStyle: const TextStyle(fontFamily: kUrduFont, fontSize: 14),
                      prefixIcon: const Icon(Icons.filter_list_rounded, size: 20),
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
                Expanded(
                  child: filtered.isEmpty
                      ? const CollectionMessage('اس تلاش سے کوئی مضمون نہیں ملا۔')
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                          itemCount: filtered.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 8),
                          itemBuilder: (_, index) {
                            final row = filtered[index];
                            final id = _asInt(row['id']);
                            final title = (row['title'] ?? '').toString();
                            final sourceUrl = (row['source_url'] ?? '').toString();
                            return _ArticleResultCard(
                              title: title,
                              excerpt: (row['excerpt'] ?? '').toString(),
                              groupTitle: (row['group_title'] ?? '').toString(),
                              characters: _asInt(row['count']) ?? 0,
                              partCount: _asInt(row['part_count']) ?? 0,
                              dark: dark,
                              sourceUrl: sourceUrl,
                              onOpenSource: sourceUrl.startsWith('http')
                                  ? () => unawaited(_openUrl(sourceUrl))
                                  : null,
                              onTap: () {
                                if (id == null) return;
                                unawaited(Navigator.of(context).push(MaterialPageRoute<void>(
                                  builder: (_) => ReaderScreen(
                                    library: widget.library,
                                    book: widget.book,
                                    sectionId: id,
                                    sectionTitle: title,
                                  ),
                                )));
                              },
                            );
                          },
                        ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

({IconData icon, Color color}) _chapterStyle(String slug) => switch (slug) {
      'imams' => (icon: Icons.auto_awesome_rounded, color: const Color(0xFFB8860B)),
      'ahl_al_bayt' => (icon: Icons.favorite_rounded, color: const Color(0xFF9C3566)),
      'beliefs' => (icon: Icons.lightbulb_outline_rounded, color: const Color(0xFF5641A6)),
      'practices' => (icon: Icons.mosque_rounded, color: const Color(0xFF14664E)),
      'quran' => (icon: Icons.menu_book_rounded, color: const Color(0xFF1B7F5B)),
      'texts' => (icon: Icons.auto_stories_rounded, color: const Color(0xFF156480)),
      'history' => (icon: Icons.history_edu_rounded, color: const Color(0xFF9D6A24)),
      'places' => (icon: Icons.place_rounded, color: const Color(0xFF12727B)),
      'scholars' => (icon: Icons.school_rounded, color: const Color(0xFF6B4E9B)),
      _ => (icon: Icons.category_rounded, color: const Color(0xFF546E7A)),
    };

String _formatCount(int n) {
  final s = n.toString();
  final buffer = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) buffer.write(',');
    buffer.write(s[i]);
  }
  return buffer.toString();
}

int? _asInt(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse((value ?? '').toString());
}
