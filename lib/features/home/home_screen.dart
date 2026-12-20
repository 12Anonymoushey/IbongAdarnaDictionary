import 'dart:async';
import 'dart:math' as math;

import 'package:animations/animations.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../app/themes/app_colors.dart';
import '../../data/database_helper.dart';
import '../../services/app_feedback.dart';
import '../../services/speech_service.dart';
import '../growth/analytics_service.dart';
import '../kabanata/kabanata_data.dart';
import '../kabanata/mga_kabanata_screen.dart' show KabanataWordsScreen;
import '../pilak/pilak_service.dart';
import '../search/search_screen.dart';
import '../search/word_detail_screen.dart';
import '../../services/delta_sync_service.dart';
import '../../widgets/frosted_glass.dart';
import '../../widgets/dictionary_bar.dart';
import '../../widgets/chapter_section_header.dart';
import '../../widgets/kabanata_card_border_painter.dart';
import '../../widgets/kabanata_card_content.dart';
import '../../widgets/press_scale.dart';
import '../../widgets/staggered_card_entrance.dart';

export '../../widgets/kabanata_card_border_painter.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static bool _wordOfDayPopupShown = false;

  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final PageController _recommendationPageController = PageController(
    viewportFraction: 0.9,
  );
  late Future<Map<String, Object?>?> _wordOfDay;
  late List<Kabanata> _allChapters;
  late List<Kabanata> _recommendedChapters;
  late DateTime _recommendationDate;
  Timer? _recommendationAutoAdvance;
  Timer? _dailyRecommendationReset;
  var _recommendationPage = 0;
  var _recommendationDragStartPage = 0;
  var _recommendationDragDistance = 0.0;
  var _isRecommendationDragging = false;

  @override
  void initState() {
    super.initState();
    _recommendationDate = DateTime.now();
    _allChapters = kabanataList;
    _recommendedChapters = _chaptersForDate(_recommendationDate);
    DeltaSyncService.instance.revision.addListener(_handleSyncRevision);
    unawaited(_loadChapters());
    _wordOfDay = DatabaseHelper.instance.getWordOfTheDay();
    _recommendationAutoAdvance = Timer.periodic(const Duration(seconds: 7), (
      _,
    ) {
      if (!_recommendationPageController.hasClients ||
          _isRecommendationDragging) {
        return;
      }
      _recommendationPageController.animateToPage(
        _recommendationPage + 1,
        duration: const Duration(milliseconds: 500),
        curve: Curves.easeInOutCubic,
      );
    });
    _scheduleDailyRecommendationReset();
    unawaited(_showWordOfDayPopup());
    _speakIfEnabled();
  }

  @override
  void dispose() {
    DeltaSyncService.instance.revision.removeListener(_handleSyncRevision);
    _recommendationAutoAdvance?.cancel();
    _dailyRecommendationReset?.cancel();
    _recommendationPageController.dispose();
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _handleSyncRevision() {
    if (mounted) unawaited(_loadChapters());
  }

  Future<void> _loadChapters() async {
    final rows = await DatabaseHelper.instance.getChapters();
    if (!mounted) return;
    final chapters = rows.isEmpty ? kabanataList : _mergeSyncedChapters(rows);
    setState(() {
      _allChapters = chapters;
      _recommendedChapters = _chaptersForDate(_recommendationDate);
    });
  }

  List<Kabanata> _mergeSyncedChapters(List<Map<String, Object?>> rows) {
    final synced = rows.map(Kabanata.fromMap).toList();
    final numbers = synced.map((chapter) => chapter.number).toSet();
    synced.addAll(
      kabanataList.where((chapter) => !numbers.contains(chapter.number)),
    );
    synced.sort((a, b) => a.number.compareTo(b.number));
    return synced;
  }

  void _openSearch(String query) {
    Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (context) => SearchScreen(initialQuery: query.trim()),
      ),
    );
  }

  Future<void> _refresh() async {
    await DeltaSyncService.instance.syncFromPull();
    setState(() {
      _wordOfDay = DatabaseHelper.instance.getWordOfTheDay();
      _recommendationDate = DateTime.now();
      _recommendedChapters = _chaptersForDate(_recommendationDate);
      _recommendationPage = 0;
    });
    await _wordOfDay;
  }

  List<Kabanata> _chaptersForDate(DateTime date) {
    final chapters = List<Kabanata>.of(_allChapters)
      ..shuffle(math.Random(2026));
    final dayNumber = DateTime.utc(
      date.year,
      date.month,
      date.day,
    ).difference(DateTime.utc(2000)).inDays;
    final firstIndex = dayNumber * 3 % chapters.length;
    return List<Kabanata>.generate(
      3,
      (index) => chapters[(firstIndex + index) % chapters.length],
      growable: false,
    );
  }

  void _scheduleDailyRecommendationReset() {
    _dailyRecommendationReset?.cancel();
    final now = DateTime.now();
    final nextDay = DateTime(now.year, now.month, now.day + 1);
    _dailyRecommendationReset = Timer(
      nextDay.difference(now),
      _resetDailyRecommendations,
    );
  }

  void _resetDailyRecommendations() {
    if (!mounted) return;
    final today = DateTime.now();
    final dateChanged =
        today.year != _recommendationDate.year ||
        today.month != _recommendationDate.month ||
        today.day != _recommendationDate.day;
    if (dateChanged) {
      setState(() {
        _recommendationDate = today;
        _recommendedChapters = _chaptersForDate(today);
        _recommendationPage = 0;
      });
      if (_recommendationPageController.hasClients) {
        _recommendationPageController.jumpToPage(0);
      }
    }
    _scheduleDailyRecommendationReset();
  }

  void _startRecommendationSwipe(DragStartDetails details) {
    _recommendationDragDistance = 0;
    _isRecommendationDragging = true;
    if (!_recommendationPageController.hasClients) return;
    _recommendationPage =
        _recommendationPageController.page?.round() ?? _recommendationPage;
    _recommendationDragStartPage = _recommendationPage;
    _recommendationPageController.jumpTo(
      _recommendationPageController.position.pixels,
    );
  }

  void _updateRecommendationSwipe(DragUpdateDetails details) {
    _recommendationDragDistance += details.delta.dx;
    if (!_recommendationPageController.hasClients) return;
    final position = _recommendationPageController.position;
    _recommendationPageController.jumpTo(
      math
          .max(position.minScrollExtent, position.pixels - details.delta.dx)
          .toDouble(),
    );
  }

  void _endRecommendationSwipe(DragEndDetails details) {
    if (!_isRecommendationDragging) return;
    _isRecommendationDragging = false;
    if (!_recommendationPageController.hasClients) return;

    final distance = _recommendationDragDistance;
    final velocity = details.primaryVelocity ?? 0;
    _recommendationDragDistance = 0;
    final didSwipe = distance.abs() >= 40 || velocity.abs() >= 400;
    final direction = distance.abs() >= 40 ? distance : velocity;
    final targetPage = didSwipe
        ? math
              .max(0, _recommendationDragStartPage + (direction < 0 ? 1 : -1))
              .toInt()
        : _recommendationDragStartPage;
    _recommendationPageController.animateToPage(
      targetPage,
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> _showWordOfDayPopup() async {
    try {
      final word = await _wordOfDay;
      if (word == null || !mounted || _wordOfDayPopupShown) return;

      await WidgetsBinding.instance.endOfFrame;
      if (!mounted || _wordOfDayPopupShown) return;
      _wordOfDayPopupShown = true;

      await showGeneralDialog<void>(
        context: context,
        barrierDismissible: true,
        barrierLabel: 'Dismiss word of the day',
        barrierColor: Colors.black54,
        transitionDuration: const Duration(milliseconds: 450),
        pageBuilder: (dialogContext, animation, secondaryAnimation) {
          final screenSize = MediaQuery.sizeOf(dialogContext);
          final popupWidth = math.min(screenSize.width - 48, 420.0);
          final compactLayout =
              screenSize.width < 380 || screenSize.height < 600;
          return SafeArea(
            child: Dialog(
              backgroundColor: Colors.transparent,
              elevation: 0,
              constraints: const BoxConstraints(minWidth: 0, maxWidth: 420),
              insetPadding: EdgeInsets.symmetric(
                horizontal: 12,
                vertical: screenSize.height < 560 ? 12 : 24,
              ),
              child: SizedBox(
                width: popupWidth,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: screenSize.height * 0.84,
                  ),
                  child: SingleChildScrollView(
                    child: CustomPaint(
                      painter: const _ComicBurstPainter(),
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          compactLayout ? 20 : 42,
                          compactLayout ? 24 : 44,
                          compactLayout ? 20 : 42,
                          compactLayout ? 20 : 42,
                        ),
                        child: _WordOfDayPopupContent(
                          word: word,
                          onListen: () => _speak(
                            word['term'] as String? ?? '',
                            localAudioPath: word['local_audio_path'] as String?,
                            audioUrl: word['audio_url'] as String?,
                          ),
                          onOpenWord: () {
                            Navigator.of(dialogContext).pop();
                            unawaited(_openWord(word));
                          },
                          onClose: () => Navigator.of(dialogContext).pop(),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
        transitionBuilder: (context, animation, secondaryAnimation, child) {
          final curve = CurvedAnimation(
            parent: animation,
            curve: Curves.elasticOut,
          );
          return FadeTransition(
            opacity: animation,
            child: ScaleTransition(scale: curve, child: child),
          );
        },
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Hindi maipakita ang salita ng araw: $error')),
      );
    }
  }

  Future<void> _speakIfEnabled() async {
    final speakAutomatically = await DatabaseHelper.instance
        .getSpeakWordOfDaySetting();
    if (!speakAutomatically || !mounted) return;
    final word = await _wordOfDay;
    if (word != null && mounted) {
      await _speak(
        word['term'] as String? ?? '',
        localAudioPath: word['local_audio_path'] as String?,
        audioUrl: word['audio_url'] as String?,
      );
    }
  }

  Future<void> _speak(
    String text, {
    String? localAudioPath,
    String? audioUrl,
  }) async {
    try {
      await SpeechService.instance.speak(
        text,
        localAudioPath: localAudioPath,
        audioUrl: audioUrl,
      );
    } on SpeechException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  Future<void> _openWord(Map<String, Object?> word) async {
    try {
      await PilakService.instance.spendAdarnaHeartForWord();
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
            SnackBar(content: Text('Hindi naitala ang paghahanap: $error')),
          );
        }
      }
    }
    if (!mounted) return;
    await Navigator.push<void>(context, WordDetailScreen.routeFor(word));
    if (mounted) setState(() {});
  }

  void _notifyKabanataOpen(Kabanata kabanata) {
    final pilakService = PilakService.instance;
    if (pilakService.adarnaModeEnabled && pilakService.adarnaHearts > 0) {
      AppFeedback.show(
        'Nakaandar ang Paraan ng Adarna: libre ang paghahanap; isang puso ang gagamitin sa pagbubukas ng salita.',
      );
    }
  }

  Widget _buildRecommendedChapterCard(BuildContext context, Kabanata chapter) {
    return OpenContainer<void>(
      tappable: false,
      transitionDuration: const Duration(milliseconds: 380),
      transitionType: ContainerTransitionType.fade,
      closedColor: Colors.transparent,
      openColor: Colors.transparent,
      closedElevation: 0,
      openElevation: 0,
      closedBuilder: (context, openContainer) => PressScale(
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: CustomPaint(
            foregroundPainter: KabanataCardBorderPainter(),
            child: Card(
              margin: EdgeInsets.zero,
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () {
                  _notifyKabanataOpen(chapter);
                  openContainer();
                },
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      flex: 1,
                      child: Image.asset(
                        chapter.imagePath,
                        fit: BoxFit.cover,
                        alignment: Alignment.topCenter,
                        cacheWidth:
                            ((MediaQuery.sizeOf(context).width - 40) *
                                    MediaQuery.devicePixelRatioOf(context))
                                .round(),
                        errorBuilder: (context, error, stackTrace) =>
                            const ColoredBox(
                              color: Color(0xFFE5E7EB),
                              child: Icon(Icons.menu_book_outlined, size: 64),
                            ),
                      ),
                    ),
                    Expanded(
                      flex: 1,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'KABANATA ${chapter.number} • INIREREKOMENDA NGAYON',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppColors.crimson,
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              chapter.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.headlineSmall
                                  ?.copyWith(
                                    color: AppColors.sapphire,
                                    fontWeight: FontWeight.bold,
                                  ),
                            ),
                            const SizedBox(height: 6),
                            Expanded(
                              child: Align(
                                alignment: AlignmentDirectional.topStart,
                                child: Text(
                                  chapter.description,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: AppColors.mutedText,
                                  ),
                                ),
                              ),
                            ),
                            Align(
                              alignment: AlignmentDirectional.centerEnd,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Text(
                                    'Simulan ang pag-aaral',
                                    style: TextStyle(
                                      color: AppColors.sapphire,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  const Icon(
                                    Icons.arrow_forward,
                                    size: 18,
                                    color: AppColors.gold,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
      openBuilder: (context, closeContainer) =>
          KabanataWordsScreen(kabanata: chapter),
    );
  }

  Widget _buildKabanataCard(Kabanata kabanata) {
    return OpenContainer<void>(
      tappable: false,
      transitionDuration: const Duration(milliseconds: 380),
      transitionType: ContainerTransitionType.fade,
      closedColor: Colors.transparent,
      openColor: Colors.transparent,
      closedElevation: 0,
      openElevation: 0,
      closedBuilder: (context, openContainer) => PressScale(
        child: CustomPaint(
          foregroundPainter: KabanataCardBorderPainter(),
          child: Card(
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () {
                _notifyKabanataOpen(kabanata);
                openContainer();
              },
              child: KabanataCardContent(kabanata: kabanata),
            ),
          ),
        ),
      ),
      openBuilder: (context, closeContainer) =>
          KabanataWordsScreen(kabanata: kabanata),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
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
          Padding(
            padding: EdgeInsets.only(
              top:
                  MediaQuery.viewPaddingOf(context).top +
                  DictionaryBar.preferredHeight,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: MagneticRefreshIndicator(
                  onRefresh: _refresh,
                  child: CustomScrollView(
                    controller: _scrollController,
                    slivers: [
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 80, 16, 16),
                        sliver: SliverToBoxAdapter(
                          child: Hero(
                            tag: 'tala_search_bar',
                            child: Material(
                              type: MaterialType.transparency,
                              child: CustomPaint(
                                foregroundPainter: KabanataCardBorderPainter(),
                                child: FrostedGlassSearchField(
                                  child: TextField(
                                    controller: _searchController,
                                    readOnly: true,
                                    onTap: () =>
                                        _openSearch(_searchController.text),
                                    textInputAction: TextInputAction.search,
                                    onSubmitted: _openSearch,
                                    decoration: InputDecoration(
                                      hint: RotatingSearchHint(
                                        controller: _searchController,
                                      ),
                                      prefixIcon: const Icon(Icons.search),
                                      suffixIcon: AnimatedSearchTrailingIcon(
                                        controller: _searchController,
                                        onSearch: () =>
                                            _openSearch(_searchController.text),
                                        onClear: () =>
                                            _searchController.clear(),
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
                      ),
                      SliverToBoxAdapter(
                        child: FrostedGoldSurface(
                          borderRadius: BorderRadius.zero,
                          child: SizedBox(
                            width: double.infinity,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 8,
                              ),
                              child: Text(
                                'Iminumungkahing pag-aaral',
                                style: Theme.of(context).textTheme.headlineSmall
                                    ?.copyWith(
                                      color: AppColors.sapphire,
                                      fontWeight: FontWeight.bold,
                                    ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                        sliver: SliverToBoxAdapter(
                          child: SizedBox(
                            height: 420,
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onHorizontalDragStart: _startRecommendationSwipe,
                              onHorizontalDragUpdate:
                                  _updateRecommendationSwipe,
                              onHorizontalDragEnd: _endRecommendationSwipe,
                              child: PageView.builder(
                                controller: _recommendationPageController,
                                physics: const NeverScrollableScrollPhysics(),
                                pageSnapping: true,
                                onPageChanged: (page) =>
                                    _recommendationPage = page,
                                itemBuilder: (context, index) {
                                  final chapter =
                                      _recommendedChapters[index %
                                          _recommendedChapters.length];
                                  return _buildRecommendedChapterCard(
                                    context,
                                    chapter,
                                  );
                                },
                              ),
                            ),
                          ),
                        ),
                      ),
                      SliverPersistentHeader(
                        pinned: true,
                        floating: true,
                        delegate: const ChapterSectionHeaderDelegate(
                          title: 'Mga Kabanata',
                          subtitle: 'Pumili ng kabanata upang tuklasin ang mga salita nito.',
                        ),
                      ),
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                        sliver: SliverGrid.builder(
                          itemCount: _allChapters.length,
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 2,
                                crossAxisSpacing: 12,
                                mainAxisSpacing: 12,
                                childAspectRatio:
                                    MediaQuery.sizeOf(context).width < 360
                                    ? 0.62
                                    : 0.66,
                              ),
                          itemBuilder: (context, index) {
                            return StaggeredCardEntrance(
                              key: ValueKey<int>(index),
                              index: index % 6,
                              child: _buildKabanataCard(_allChapters[index]),
                            );
                          },
                        ),
                      ),
                      const SliverToBoxAdapter(child: SizedBox(height: 16)),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WordOfDayPopupContent extends StatelessWidget {
  const _WordOfDayPopupContent({
    required this.word,
    required this.onListen,
    required this.onOpenWord,
    required this.onClose,
  });

  final Map<String, Object?> word;
  final VoidCallback onListen;
  final VoidCallback onOpenWord;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final term = word['term'] as String? ?? '';
    final definition = word['definition'] as String? ?? '';
    final upperTerm = term.toUpperCase();

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Transform.rotate(
                    angle: -0.04,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.midnight,
                        borderRadius: BorderRadius.circular(3),
                        border: Border.all(color: AppColors.midnight, width: 2),
                        boxShadow: const [
                          BoxShadow(
                            color: AppColors.midnight,
                            offset: Offset(3, 3),
                            blurRadius: 0,
                          ),
                        ],
                      ),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.bolt_rounded,
                            color: AppColors.gold,
                            size: 18,
                          ),
                          SizedBox(width: 4),
                          Text(
                            'SALITA NG ARAW',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: AppColors.gold,
                              fontSize: 12,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.8,
                              decoration: TextDecoration.none,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Container(
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.midnight,
                        offset: Offset(3, 3),
                        blurRadius: 0,
                      ),
                    ],
                  ),
                  child: IconButton(
                    tooltip: 'Isara',
                    onPressed: onClose,
                    style: IconButton.styleFrom(
                      backgroundColor: AppColors.gold,
                      foregroundColor: AppColors.midnight,
                      side: const BorderSide(
                        color: AppColors.midnight,
                        width: 2.5,
                      ),
                      shape: const CircleBorder(),
                    ),
                    icon: const Icon(Icons.close_rounded, size: 20),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: SizedBox(
                    height: 58,
                    child: OverflowBox(
                      maxWidth: 500,
                      maxHeight: 80,
                      alignment: Alignment.center,
                      child: Transform.rotate(
                        angle: -0.06,
                        child: _ComicWordStack(term: upperTerm),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.midnight,
                        offset: Offset(3, 3),
                        blurRadius: 0,
                      ),
                    ],
                  ),
                  child: IconButton(
                    tooltip: 'Pakinggan',
                    onPressed: onListen,
                    style: IconButton.styleFrom(
                      backgroundColor: AppColors.parchment,
                      foregroundColor: AppColors.midnight,
                      side: const BorderSide(
                        color: AppColors.midnight,
                        width: 2.5,
                      ),
                      shape: const CircleBorder(),
                    ),
                    icon: const Icon(Icons.volume_up_rounded),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Transform.rotate(
              angle: -0.025,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.parchment,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: AppColors.midnight, width: 2.5),
                  boxShadow: const [
                    BoxShadow(
                      color: AppColors.midnight,
                      offset: Offset(4, 4),
                      blurRadius: 0,
                    ),
                  ],
                ),
                child: Text(
                  definition,
                  textAlign: TextAlign.left,
                  style: const TextStyle(
                    color: AppColors.midnight,
                    fontSize: 15,
                    height: 1.35,
                    fontWeight: FontWeight.w800,
                    decoration: TextDecoration.none,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 18),
            _ComicOpenButton(onPressed: onOpenWord),
          ],
        ),
        const Positioned(top: -18, left: -24, child: _ComicStar(size: 28)),
        const Positioned(top: 30, right: -22, child: _ComicStar(size: 24)),
        const Positioned(bottom: 68, left: -30, child: _ComicCloud(size: 38)),
        const Positioned(bottom: 92, right: -22, child: _ComicStar(size: 20)),
      ],
    );
  }
}

class _ComicWordStack extends StatelessWidget {
  const _ComicWordStack({required this.term});

  final String term;

  @override
  Widget build(BuildContext context) {
    final base = GoogleFonts.bangers(
      fontSize: 48,
      fontWeight: FontWeight.w900,
      height: 1,
      letterSpacing: 1,
      decoration: TextDecoration.none,
    );
    return Stack(
      alignment: Alignment.center,
      clipBehavior: Clip.none,
      children: [
        Transform.translate(
          offset: const Offset(5, 5),
          child: Text(
            term,
            textAlign: TextAlign.center,
            style: base.copyWith(color: AppColors.midnight),
          ),
        ),
        Text(
          term,
          textAlign: TextAlign.center,
          style: base.copyWith(
            foreground: Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 7
              ..color = AppColors.midnight,
          ),
        ),
        Text(
          term,
          textAlign: TextAlign.center,
          style: base.copyWith(color: AppColors.gold),
        ),
      ],
    );
  }
}

class _ComicOpenButton extends StatefulWidget {
  const _ComicOpenButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  State<_ComicOpenButton> createState() => _ComicOpenButtonState();
}

class _ComicOpenButtonState extends State<_ComicOpenButton> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTapDown: (_) => _setPressed(true),
    onTapUp: (_) => _setPressed(false),
    onTapCancel: () => _setPressed(false),
    onTap: widget.onPressed,
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 80),
      transform: Matrix4.translationValues(
        _pressed ? 3 : 0,
        _pressed ? 3 : 0,
        0,
      ),
      decoration: BoxDecoration(
        color: AppColors.gold,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppColors.midnight, width: 2.5),
        boxShadow: _pressed
            ? const []
            : const [
                BoxShadow(
                  color: AppColors.midnight,
                  offset: Offset(3, 3),
                  blurRadius: 0,
                ),
              ],
      ),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
      alignment: Alignment.center,
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.menu_book_outlined, color: AppColors.midnight, size: 21),
          SizedBox(width: 8),
          Text(
            'BUKSAN ANG SALITA',
            style: TextStyle(
              color: AppColors.midnight,
              fontSize: 14,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.5,
              decoration: TextDecoration.none,
            ),
          ),
        ],
      ),
    ),
  );
}

class _ComicStar extends StatelessWidget {
  const _ComicStar({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) => Stack(
    alignment: Alignment.center,
    children: [
      Icon(Icons.star_rounded, size: size, color: AppColors.midnight),
      Icon(Icons.star_rounded, size: size * 0.68, color: AppColors.gold),
    ],
  );
}

class _ComicCloud extends StatelessWidget {
  const _ComicCloud({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) => Stack(
    alignment: Alignment.center,
    children: [
      Icon(Icons.cloud_rounded, size: size, color: AppColors.midnight),
      Icon(Icons.cloud_rounded, size: size * 0.72, color: AppColors.parchment),
    ],
  );
}

class _ComicBurstPainter extends CustomPainter {
  const _ComicBurstPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Rect.fromLTWH(3, 3, size.width - 6, size.height - 6);
    final center = bounds.center;
    const pointCount = 20;
    final burst = Path();
    final points = <Offset>[];

    for (var index = 0; index < pointCount; index++) {
      final angle = -math.pi / 2 + index * 2 * math.pi / pointCount;
      final radiusFactor = index.isEven ? 1.36 : 0.76;
      points.add(
        Offset(
          center.dx + math.cos(angle) * bounds.width * 0.5 * radiusFactor,
          center.dy + math.sin(angle) * bounds.height * 0.5 * radiusFactor,
        ),
      );
    }

    Offset midpoint(Offset first, Offset second) =>
        Offset((first.dx + second.dx) / 2, (first.dy + second.dy) / 2);

    final firstMidpoint = midpoint(points.last, points.first);
    burst.moveTo(firstMidpoint.dx, firstMidpoint.dy);

    for (var i = 0; i < points.length; i++) {
      final current = points[i];
      final next = points[(i + 1) % points.length];
      final nextMid = midpoint(current, next);

      if (i.isEven) {
        // Outer spike tip: draw straight lines directly to the peak
        burst.lineTo(current.dx, current.dy);
        burst.lineTo(nextMid.dx, nextMid.dy);
      } else {
        // Inner valley: keep the smooth curve
        burst.quadraticBezierTo(current.dx, current.dy, nextMid.dx, nextMid.dy);
      }
    }
    burst.close();

    canvas.drawPath(
      burst.shift(const Offset(6, 6)),
      Paint()..color = AppColors.midnight,
    );
    canvas.drawPath(
      burst,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.gold, AppColors.crimson, AppColors.crimson],
        ).createShader(bounds),
    );

    canvas.save();
    canvas.clipPath(burst);
    final speedLines = Paint()
      ..color = AppColors.midnight.withValues(alpha: 0.14)
      ..strokeWidth = 1.5;
    for (var index = 0; index < 20; index++) {
      final angle = -math.pi / 2 + index * math.pi / 10;
      canvas.drawLine(
        Offset(
          center.dx + math.cos(angle) * bounds.width * 0.08,
          center.dy + math.sin(angle) * bounds.height * 0.08,
        ),
        Offset(
          center.dx + math.cos(angle) * bounds.width * 0.48,
          center.dy + math.sin(angle) * bounds.height * 0.48,
        ),
        speedLines,
      );
    }
    final dots = Paint()..color = AppColors.midnight.withValues(alpha: 0.2);
    for (var row = 0; row < 14; row++) {
      for (var column = 0; column < 16; column++) {
        if ((row + column).isEven) {
          canvas.drawCircle(
            Offset(bounds.left + 18 + column * 23, bounds.top + 16 + row * 22),
            2,
            dots,
          );
        }
      }
    }
    canvas.restore();

    canvas.drawPath(
      burst,
      Paint()
        ..color = AppColors.midnight
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant _ComicBurstPainter oldDelegate) => false;
}
