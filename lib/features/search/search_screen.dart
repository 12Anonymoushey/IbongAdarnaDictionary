import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/themes/app_colors.dart';
import '../../data/database_helper.dart';
import '../growth/analytics_service.dart';
import '../pilak/pilak_service.dart';
import '../../services/app_feedback.dart';
import '../../widgets/adarna_image_background.dart';
import '../../widgets/frosted_glass.dart';
import '../../widgets/frosted_dropdown_menu.dart';
import '../../widgets/kabanata_card_border_painter.dart';
import '../../widgets/staggered_card_entrance.dart';
import 'word_card.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key, this.initialQuery = ''});

  final String initialQuery;

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TextEditingController _searchController = TextEditingController();
  Timer? _searchDebounce;
  late Future<List<Map<String, Object?>>> _words;
  bool _advancedFiltersUnlocked = false;
  bool _filtersVisible = false;
  bool _loadingFilters = false;
  bool _searching = false;
  String? _filterError;
  List<Object> _kabanataOptions = [];
  List<Object> _partOfSpeechOptions = [];
  int? _selectedKabanata;
  String? _selectedPartOfSpeech;
  bool _adarnaWarningShown = false;
  int _resultGeneration = 0;

  PilakService get _pilakService => PilakService.instance;

  @override
  void initState() {
    super.initState();
    _searchController.text = widget.initialQuery;
    _words = DatabaseHelper.instance.getWords();
    _pilakService.addListener(_onPilakChanged);
    _loadAdvancedFilters();
    if (widget.initialQuery.trim().isNotEmpty) {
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
      _resultGeneration++;
      _words = DatabaseHelper.instance.getFilteredWords(
        query: query,
        kabanata: _selectedKabanata,
        partOfSpeech: _selectedPartOfSpeech,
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
            SnackBar(content: Text('Hindi mahanap ang mga salita: $error')),
          );
        }
        return;
      } finally {
        if (mounted) setState(() => _searching = false);
      }
    }
    if (mounted) _search(query);
  }

  Future<void> _loadAdvancedFilters() async {
    setState(() => _loadingFilters = true);
    try {
      await PilakService.instance.initialize();
      if (!mounted) return;
      _showAdarnaSearchWarning();
      if (!PilakService.instance.owns('advanced_sql_filters')) return;
      final options = await DatabaseHelper.instance.getWordFilterOptions();
      if (!mounted) return;
      setState(() {
        _advancedFiltersUnlocked = true;
        _loadingFilters = false;
        _kabanataOptions = options['kabanata']!;
        _partOfSpeechOptions = options['part_of_speech']!;
        _resultGeneration++;
        _words = DatabaseHelper.instance.getFilteredWords(
          query: _searchController.text,
        );
      });
      await Future<void>.delayed(const Duration(milliseconds: 320));
      if (mounted) setState(() => _filtersVisible = true);
    } catch (error) {
      if (mounted) setState(() => _filterError = '$error');
    } finally {
      if (mounted) setState(() => _loadingFilters = false);
    }
  }

  void _showAdarnaSearchWarning() {
    if (_adarnaWarningShown ||
        !_pilakService.adarnaModeEnabled ||
        _pilakService.adarnaHearts == 0) {
      return;
    }
    _adarnaWarningShown = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        AppFeedback.show(
          'Nakaandar ang Paraan ng Adarna: isang puso ang gagamitin sa pagbubukas ng salita. Libre ang paghahanap.',
        );
      }
    });
  }

  void _applyFilters() => _search(_searchController.text);

  Widget _buildFilterDropdownField({
    required String label,
    required String value,
  }) {
    final theme = Theme.of(context);
    return FrostedGoldSurface(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        height: 52,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      label,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: AppColors.sapphire.withValues(alpha: 0.8),
                      ),
                    ),
                    Text(
                      value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: AppColors.sapphire,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.arrow_drop_down, color: AppColors.sapphire),
            ],
          ),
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
            SnackBar(content: Text('Hindi naitala ang paghahanap: $error')),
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
        appBar: AppBar(title: const Text('Maghanap ng mga salita')),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Hero(
                tag: 'tala_search_bar',
                child: Material(
                  type: MaterialType.transparency,
                  child: CustomPaint(
                    foregroundPainter: KabanataCardBorderPainter(),
                    child: FrostedGlassSearchField(
                      child: TextField(
                        controller: _searchController,
                        onSubmitted: _submitSearch,
                        onChanged: _scheduleSearch,
                        enabled: !_searching,
                        autofocus: true,
                        textInputAction: TextInputAction.search,
                        decoration: InputDecoration(
                          hint: RotatingSearchHint(
                            controller: _searchController,
                          ),
                          prefixIcon: const Icon(Icons.search),
                          suffixIcon: AnimatedSearchTrailingIcon(
                            controller: _searchController,
                            isLoading: _searching,
                            enabled: true,
                            onSearch: () =>
                                _submitSearch(_searchController.text),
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
            if (_loadingFilters)
              const LinearProgressIndicator(minHeight: 2)
            else if (_filterError != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: FrostedGoldSurface(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(
                      'Hindi mabuksan ang mga pansala ng salita: $_filterError',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                ),
              )
            else if (_advancedFiltersUnlocked)
              IgnorePointer(
                ignoring: !_filtersVisible,
                child: AnimatedSlide(
                  offset: _filtersVisible ? Offset.zero : const Offset(0, 0.08),
                  duration: const Duration(milliseconds: 420),
                  curve: Curves.easeOutCubic,
                  child: AnimatedOpacity(
                    opacity: _filtersVisible ? 1 : 0,
                    duration: const Duration(milliseconds: 420),
                    curve: Curves.easeOutCubic,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                      child: Column(
                        children: [
                          FrostedDropdownMenu<int?>(
                            options: [
                              const FrostedDropdownOption<int?>(
                                value: null,
                                label: 'Lahat ng kabanata',
                              ),
                              for (final option in _kabanataOptions)
                                FrostedDropdownOption<int?>(
                                  value: option as int,
                                  label: 'Kabanata $option',
                                ),
                            ],
                            onSelected: (value) {
                              _selectedKabanata = value;
                              _applyFilters();
                            },
                            minWidth: 280,
                            child: _buildFilterDropdownField(
                              label: 'Kabanata',
                              value: _selectedKabanata == null
                                  ? 'Lahat ng kabanata'
                                  : 'Kabanata $_selectedKabanata',
                            ),
                          ),
                          const SizedBox(height: 8),
                          FrostedDropdownMenu<String?>(
                            options: [
                              const FrostedDropdownOption<String?>(
                                value: null,
                                label: 'Lahat ng bahagi ng pananalita',
                              ),
                              for (final option in _partOfSpeechOptions)
                                FrostedDropdownOption<String?>(
                                  value: option as String,
                                  label: option,
                                ),
                            ],
                            onSelected: (value) {
                              _selectedPartOfSpeech = value;
                              _applyFilters();
                            },
                            minWidth: 280,
                            child: _buildFilterDropdownField(
                              label: 'Bahagi ng pananalita',
                              value:
                                  _selectedPartOfSpeech ??
                                  'Lahat ng bahagi ng pananalita',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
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
                  key: ValueKey<int>(_resultGeneration),
                  future: _words,
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return Center(
                        child: FrostedGoldSurface(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Text(
                              'Hindi mabuksan ang mga salita: ${snapshot.error}',
                            ),
                          ),
                        ),
                      );
                    }
                    if (!snapshot.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final words = snapshot.data!;
                    if (words.isEmpty) {
                      return const Center(
                        child: FrostedGoldSurface(
                          child: Padding(
                            padding: EdgeInsets.all(16),
                            child: Text('Walang nahanap na katugmang salita.'),
                          ),
                        ),
                      );
                    }
                    return ListView.builder(
                      key: ValueKey<int>(_resultGeneration),
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                      itemCount: words.length,
                      itemBuilder: (context, index) {
                        final word = words[index];
                        final card = WordCard(
                          word: word,
                          onTap: (openContainer) =>
                              _openWord(word, openContainer),
                          onClosed: () => _search(_searchController.text),
                        );
                        if (index >= 6) return card;
                        return StaggeredCardEntrance(
                          key: ValueKey<Object?>(
                            '$_resultGeneration-${word['id']}',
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
