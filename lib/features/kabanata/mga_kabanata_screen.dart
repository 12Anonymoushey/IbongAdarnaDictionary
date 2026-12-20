import 'dart:async';

import 'package:animations/animations.dart';
import 'package:flutter/material.dart';

import '../../app/themes/app_colors.dart';
import '../../data/database_helper.dart';
import '../growth/analytics_service.dart';
import '../pilak/pilak_service.dart';
import '../search/word_card.dart';
import '../../services/app_feedback.dart';
import '../../services/delta_sync_service.dart';
import '../../widgets/adarna_image_background.dart';
import '../../widgets/chapter_section_header.dart';
import '../../widgets/frosted_glass.dart';
import '../../widgets/kabanata_card_border_painter.dart';
import '../../widgets/kabanata_card_content.dart';
import '../../widgets/magnetic_sort_button.dart';
import '../../widgets/press_scale.dart';
import '../../widgets/staggered_card_entrance.dart';
import 'kabanata_data.dart';

class MgaKabanataScreen extends StatefulWidget {
  const MgaKabanataScreen({super.key});

  @override
  State<MgaKabanataScreen> createState() => _MgaKabanataScreenState();
}

class _MgaKabanataScreenState extends State<MgaKabanataScreen> {
  final ScrollController _scrollController = ScrollController();
  late Future<List<Kabanata>> _chapters;

  @override
  void initState() {
    super.initState();
    DeltaSyncService.instance.revision.addListener(_handleSyncRevision);
    _chapters = _loadChapters();
    _warnAboutAdarnaHearts();
  }

  Future<List<Kabanata>> _loadChapters() async {
    final rows = await DatabaseHelper.instance.getChapters();
    if (rows.isEmpty) return kabanataList;
    final synced = rows.map(Kabanata.fromMap).toList();
    if (synced.length < kabanataList.length) {
      final numbers = synced.map((chapter) => chapter.number).toSet();
      synced.addAll(
        kabanataList.where((chapter) => !numbers.contains(chapter.number)),
      );
      synced.sort((a, b) => a.number.compareTo(b.number));
    }
    return synced;
  }

  @override
  void dispose() {
    DeltaSyncService.instance.revision.removeListener(_handleSyncRevision);
    _scrollController.dispose();
    super.dispose();
  }

  void _handleSyncRevision() {
    if (!mounted) return;
    setState(() => _chapters = _loadChapters());
  }

  Future<void> _warnAboutAdarnaHearts() async {
    final service = PilakService.instance;
    try {
      await service.initialize();
    } catch (error) {
      if (mounted) {
        AppFeedback.show(
          'Hindi masuri ang mga puso ng Paraan ng Adarna: $error',
        );
      }
      return;
    }
    if (!mounted || !service.adarnaModeEnabled || service.adarnaHearts == 0) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        AppFeedback.show(
          'Nakaandar ang Paraan ng Adarna: isang puso ang gagamitin sa pagbubukas ng salita. Libre ang paghahanap sa kabanatang ito.',
        );
      }
    });
  }

  Widget _buildChapterCard(Kabanata kabanata) {
    return PressScale(
      child: CustomPaint(
        foregroundPainter: KabanataCardBorderPainter(),
        child: Card(
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => _openChapter(kabanata),
            child: KabanataCardContent(kabanata: kabanata),
          ),
        ),
      ),
    );
  }

  void _openChapter(Kabanata kabanata) {
    Navigator.push<void>(
      context,
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 380),
        pageBuilder: (context, animation, secondaryAnimation) =>
            KabanataWordsScreen(kabanata: kabanata),
        transitionsBuilder: (context, animation, secondaryAnimation, child) =>
            FadeThroughTransition(
              animation: animation,
              secondaryAnimation: secondaryAnimation,
              fillColor: Colors.transparent,
              child: child,
            ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: ClipRect(
            child: const RepaintBoundary(
              child: Image(
                image: AssetImage('assets/images/adarna_bg.webp'),
                fit: BoxFit.cover,
                width: double.infinity,
                height: double.infinity,
                filterQuality: FilterQuality.low,
              ),
            ),
          ),
        ),
        FutureBuilder<List<Kabanata>>(
          future: _chapters,
          builder: (context, snapshot) {
            final chapters = snapshot.data ?? kabanataList;
            return CustomScrollView(
              controller: _scrollController,
              slivers: [
                const SliverPersistentHeader(
                  pinned: true,
                  delegate: ChapterSectionHeaderDelegate(
                    title: 'Mga Kabanata',
                    subtitle:
                        'Piliin ang kabanata upang makita ang mga salita nito.',
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.all(12),
                  sliver: SliverGrid.builder(
                    itemCount: chapters.length,
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                      childAspectRatio: MediaQuery.sizeOf(context).width < 360
                          ? 0.62
                          : 0.66,
                    ),
                    itemBuilder: (context, index) {
                      final card = _buildChapterCard(chapters[index]);
                      return index < 6
                          ? StaggeredCardEntrance(
                              key: ValueKey<int>(index),
                              index: index,
                              child: card,
                            )
                          : card;
                    },
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class KabanataWordsScreen extends StatefulWidget {
  const KabanataWordsScreen({
    super.key,
    required this.kabanata,
    this.fullScreenSearch = false,
    this.initialQuery = '',
  });

  final Kabanata kabanata;
  final bool fullScreenSearch;
  final String initialQuery;

  @override
  State<KabanataWordsScreen> createState() => _KabanataWordsScreenState();
}

class _KabanataWordsScreenState extends State<KabanataWordsScreen> {
  final _searchController = TextEditingController();
  Timer? _searchDebounce;
  late Future<List<Map<String, Object?>>> _words;
  bool _searching = false;
  String _wordSortBy = 'term';
  bool _wordSortAscending = true;
  var _wordResultsGeneration = 0;

  PilakService get _pilakService => PilakService.instance;
  String get _searchHeroTag => 'kabanata_search_${widget.kabanata.number}';

  @override
  void initState() {
    super.initState();
    _searchController.text = widget.initialQuery;
    _pilakService.addListener(_onPilakChanged);
    _words = DatabaseHelper.instance.getWordsByKabanata(
      widget.kabanata.number,
      widget.initialQuery,
    );
    if (widget.fullScreenSearch && widget.initialQuery.trim().isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _submitSearch(widget.initialQuery);
      });
    }
  }

  void _onPilakChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _pilakService.removeListener(_onPilakChanged);
    _searchController.dispose();
    super.dispose();
  }

  void _search(String query) {
    _searchDebounce?.cancel();
    _searchDebounce = null;
    setState(() {
      _wordResultsGeneration++;
      _words = DatabaseHelper.instance.getWordsByKabanata(
        widget.kabanata.number,
        query,
      );
    });
  }

  void _scheduleSearch(String query) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 250), () {
      _searchDebounce = null;
      if (mounted) _search(query);
    });
  }

  Future<void> _submitSearch(String query) async {
    _searchDebounce?.cancel();
    _searchDebounce = null;
    if (_searching) return;
    if (query.trim().isNotEmpty) {
      setState(() => _searching = true);
      try {
        final service = _pilakService;
        await service.initialize();
        try {
          await AnalyticsService.instance.recordVocabularyInteraction(query);
        } catch (error) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Hindi naitala ang paghahanap: $error')),
            );
          }
        }
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Hindi mahanap ang salita: $error')),
          );
        }
        return;
      } finally {
        if (mounted) setState(() => _searching = false);
      }
    }
    if (mounted) _search(query);
  }

  void _openFullScreenSearch() {
    Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (context) => KabanataWordsScreen(
          kabanata: widget.kabanata,
          fullScreenSearch: true,
          initialQuery: _searchController.text,
        ),
      ),
    );
  }

  Future<void> _openWord(
    Map<String, Object?> word,
    VoidCallback openContainer,
  ) async {
    try {
      final service = _pilakService;
      await service.initialize();
      await service.spendAdarnaHeartForWord();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Hindi mabuksan ang salita: $error')),
        );
      }
      return;
    }

    final term = word['term'] as String?;
    if (term != null) {
      try {
        await AnalyticsService.instance.recordVocabularyInteraction(term);
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Hindi maitala ang datos ng paghahanap: $error'),
            ),
          );
        }
      }
    }
    if (!mounted) return;
    openContainer();
  }

  @override
  Widget build(BuildContext context) {
    return AdarnaImageBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          toolbarHeight: 140,
          titleSpacing: 8,
          centerTitle: false,
          leading: FrostedGoldBackButton(
            onPressed: () {
              Navigator.maybePop(context);
            },
          ),
          title: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Kabanata ${widget.kabanata.number}',
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: AppColors.sapphire,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                widget.kabanata.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: AppColors.sapphire,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                widget.kabanata.description,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: AppColors.sapphire, height: 1.35),
              ),
            ],
          ),
          backgroundColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          surfaceTintColor: Colors.transparent,
          flexibleSpace: const FrostedAppBarBackground(wavyBottomBorder: true),
        ),
        body: Column(
          children: [
            Padding(
              padding: widget.fullScreenSearch
                  ? const EdgeInsets.fromLTRB(16, 36, 16, 12)
                  : const EdgeInsets.fromLTRB(16, 36, 16, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Hero(
                          tag: _searchHeroTag,
                          child: Material(
                            type: MaterialType.transparency,
                            child: CustomPaint(
                              foregroundPainter: KabanataCardBorderPainter(),
                              child: FrostedGlassSearchField(
                                child: TextField(
                                  controller: _searchController,
                                  autofocus: widget.fullScreenSearch,
                                  readOnly: !widget.fullScreenSearch,
                                  onTap: widget.fullScreenSearch
                                      ? null
                                      : _openFullScreenSearch,
                                  onSubmitted: widget.fullScreenSearch
                                      ? _submitSearch
                                      : (_) => _openFullScreenSearch(),
                                  onChanged: _scheduleSearch,
                                  enabled: !_searching,
                                  textInputAction: TextInputAction.search,
                                  decoration: InputDecoration(
                                    hintText: 'Hanap ng salita sa kabanata',
                                    prefixIcon: const Icon(Icons.search),
                                    suffixIcon: AnimatedSearchTrailingIcon(
                                      controller: _searchController,
                                      isLoading: _searching,
                                      enabled: true,
                                      onSearch: widget.fullScreenSearch
                                          ? () => _submitSearch(
                                              _searchController.text,
                                            )
                                          : _openFullScreenSearch,
                                      onClear: () => _search(''),
                                    ),
                                    border: InputBorder.none,
                                    focusedBorder: InputBorder.none,
                                    filled: false,
                                    fillColor: Colors.transparent,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (!widget.fullScreenSearch) ...[
                        const SizedBox(width: 8),
                        MagneticSortButton<String>(
                          value: _wordSortBy,
                          options: const [
                            MagneticSortOption(
                              value: 'term',
                              label: 'Pangalan',
                            ),
                            MagneticSortOption(
                              value: 'classification',
                              label: 'Pangkat',
                            ),
                          ],
                          onChanged: (value) =>
                              setState(() => _wordSortBy = value),
                          ascending: _wordSortAscending,
                          onAscendingChanged: (value) =>
                              setState(() => _wordSortAscending = value),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 550),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                transitionBuilder: (child, animation) {
                  final curvedAnimation = CurvedAnimation(
                    parent: animation,
                    curve: Curves.easeOutCubic,
                    reverseCurve: Curves.easeInCubic,
                  );
                  return FadeTransition(
                    opacity: curvedAnimation,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0, 0.16),
                        end: Offset.zero,
                      ).animate(curvedAnimation),
                      child: ScaleTransition(
                        scale: Tween<double>(
                          begin: 0.96,
                          end: 1,
                        ).animate(curvedAnimation),
                        child: child,
                      ),
                    ),
                  );
                },
                child: FutureBuilder<List<Map<String, Object?>>>(
                  key: ValueKey<int>(_wordResultsGeneration),
                  future: _words,
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return Center(
                        child: Text(
                          'Hindi mabuksan ang mga salita: ${snapshot.error}',
                        ),
                      );
                    }
                    if (!snapshot.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final words = List<Map<String, Object?>>.of(snapshot.data!)
                      ..sort((left, right) {
                        final key = _wordSortBy == 'term'
                            ? 'term'
                            : 'part_of_speech';
                        final comparison = (left[key] as String? ?? '')
                            .toLowerCase()
                            .compareTo(
                              (right[key] as String? ?? '').toLowerCase(),
                            );
                        return _wordSortAscending ? comparison : -comparison;
                      });
                    if (words.isEmpty) {
                      return const Center(
                        child: FrostedGoldSurface(
                          child: Padding(
                            padding: EdgeInsets.all(16),
                            child: Text(
                              'Wala pang salitang nakatala sa kabanatang ito.',
                            ),
                          ),
                        ),
                      );
                    }
                    return ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                      itemCount: words.length,
                      itemBuilder: (context, index) {
                        final card = WordCard(
                          word: words[index],
                          onTap: (openContainer) =>
                              _openWord(words[index], openContainer),
                          onClosed: () => _search(_searchController.text),
                        );
                        if (index >= 6) return card;
                        return StaggeredCardEntrance(
                          key: ValueKey<Object?>(
                            '$_wordResultsGeneration-${words[index]['id']}',
                          ),
                          index: index,
                          child: card,
                        );
                      },
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
