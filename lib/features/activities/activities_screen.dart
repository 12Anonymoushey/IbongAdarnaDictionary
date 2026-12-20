import 'dart:convert';

import 'package:flutter/material.dart';

import '../../app/themes/app_colors.dart';
import '../../data/database_helper.dart';
import '../pilak/pilak_service.dart';
import '../../services/app_feedback.dart';
import '../../services/delta_sync_service.dart';
import '../../widgets/adarna_image_background.dart';
import '../../widgets/frosted_dropdown_menu.dart';
import '../../widgets/frosted_glass.dart';
import '../../widgets/magnetic_sort_button.dart';
import 'activity_form_screen.dart';
import 'quiz_builder.dart';
import 'quiz_screens.dart';

enum _QuizSourceFilter { admin, user }

class ActivitiesScreen extends StatefulWidget {
  const ActivitiesScreen({
    super.key,
    this.openWithSearch = false,
    this.initialQuery = '',
    this.initialCategory = 'All',
    this.initialSortBy = 'date',
    this.initialSortAscending = false,
  });

  final bool openWithSearch;
  final String initialQuery;
  final String initialCategory;
  final String initialSortBy;
  final bool initialSortAscending;

  @override
  State<ActivitiesScreen> createState() => _ActivitiesScreenState();
}

class _ActivitiesScreenState extends State<ActivitiesScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  late Future<List<Map<String, Object?>>> _activities;
  late Future<List<Map<String, Object?>>> _quizDrafts;
  final TextEditingController _searchController = TextEditingController();
  late String _category;
  late String _sortBy;
  late bool _sortAscending;
  late String _query;
  late _QuizSourceFilter _quizSource;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: widget.openWithSearch ? 1 : 0,
    );
    _category = widget.initialCategory;
    _sortBy = widget.initialSortBy;
    _sortAscending = widget.initialSortAscending;
    _query = widget.initialQuery;
    _quizSource = _QuizSourceFilter.user;
    _searchController.text = widget.initialQuery;
    _reload();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _reload() {
    _activities = DatabaseHelper.instance.getActivities();
    _quizDrafts = DatabaseHelper.instance.getQuizDrafts();
  }

  Future<void> _refresh() async {
    await DeltaSyncService.instance.syncFromPull();
    setState(_reload);
    await Future.wait<void>([
      _activities.then<void>((_) {}),
      _quizDrafts.then<void>((_) {}),
    ]);
  }

  bool _matchesQuizSource(Map<String, Object?> item) =>
      (item['quiz_origin'] as String? ?? 'user') ==
      (_quizSource == _QuizSourceFilter.admin ? 'admin' : 'user');

  List<QuizQuestion> _decodeQuizDraftQuestions(Map<String, Object?> draft) {
    final decodedQuestions = jsonDecode(draft['questions'] as String);
    if (decodedQuestions is! List) {
      throw const FormatException(
        'Di-wasto ang mga nakaimbak na tanong sa pagsusulit.',
      );
    }

    return decodedQuestions.map((question) {
      if (question is! Map) {
        throw const FormatException(
          'Di-wasto ang nakaimbak na tanong sa pagsusulit.',
        );
      }
      return QuizQuestion.fromJson(Map<String, Object?>.from(question));
    }).toList();
  }

  Future<void> _resumeQuizDraft(Map<String, Object?> draft) async {
    try {
      final questions = _decodeQuizDraftQuestions(draft);
      final mode = QuizMode.values.byName(draft['mode'] as String);
      final source = QuizWordSource.values.byName(draft['source'] as String);
      final result = await Navigator.push<bool>(
        context,
        MaterialPageRoute<bool>(
          builder: (context) => QuizPlayScreen(
            name: draft['name'] as String,
            mode: mode,
            source: source,
            questions: questions,
            kabanataNumber: draft['kabanata_number'] as int?,
          ),
        ),
      );
      if (result == true && mounted) {
        await DatabaseHelper.instance.deleteQuizDraft(draft['id'] as int);
        setState(_reload);
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Hindi mabuksan ang pagsusulit na ito: $error'),
          ),
        );
      }
    }
  }

  Future<void> _editQuizDraft(Map<String, Object?> draft) async {
    try {
      final changed = await Navigator.push<bool>(
        context,
        MaterialPageRoute<bool>(
          builder: (context) => QuizDraftEditorScreen(
            draftId: draft['id'] as int,
            initialName: draft['name'] as String,
            mode: QuizMode.values.byName(draft['mode'] as String),
            questions: _decodeQuizDraftQuestions(draft),
          ),
        ),
      );
      if (changed == true && mounted) {
        setState(_reload);
        AppFeedback.show(
          'Nabago ang nakaimbak na pagsusulit na "${draft['name']}".',
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Hindi mabago ang pagsusulit: $error')),
        );
      }
    }
  }

  Future<void> _editQuizActivity(Map<String, Object?> activity) async {
    try {
      final decodedDetails = jsonDecode(activity['details'] as String);
      if (decodedDetails is! Map) {
        throw const FormatException('Di-wasto ang detalye ng pagsusulit.');
      }
      final details = Map<String, Object?>.from(decodedDetails);
      final modeName = details['quizMode'];
      final rawQuestions = details['questions'];
      if (modeName is! String || rawQuestions is! List) {
        throw const FormatException('Di-wasto ang detalye ng pagsusulit.');
      }
      final questions = rawQuestions.map((rawQuestion) {
        if (rawQuestion is! Map) {
          throw const FormatException('Di-wasto ang tanong sa pagsusulit.');
        }
        final question = Map<String, Object?>.from(rawQuestion);
        final options = question['options'];
        return QuizQuestion.fromJson({
          ...question,
          'options': options is List ? options : const <String>[],
        });
      }).toList();
      if (questions.isEmpty) {
        throw const FormatException('Walang tanong sa pagsusulit na ito.');
      }

      if (!mounted) return;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => Dialog(
          backgroundColor: Colors.transparent,
          child: FrostedGoldSurface(
            borderRadius: BorderRadius.circular(22),
            child: Container(
              color: AppColors.parchment.withValues(alpha: 0.96),
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'I-edit ang pagsusulit?',
                    style: Theme.of(dialogContext).textTheme.titleLarge
                        ?.copyWith(
                          color: AppColors.midnight,
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Kapag naitala ang mga pagbabago, hindi ka na makakakuha '
                    'ng Pilak sa pagsusulit na ito sa mga susunod na ulit. '
                    'Maaari mo pa rin itong laruin.',
                    style: TextStyle(
                      color: AppColors.sapphire,
                      fontSize: 14,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: TextButton(
                          onPressed: () => Navigator.pop(dialogContext, false),
                          style: TextButton.styleFrom(
                            foregroundColor: AppColors.sapphire,
                            backgroundColor: AppColors.baconBeige,
                          ),
                          child: const Text('Kanselahin'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton(
                          onPressed: () => Navigator.pop(dialogContext, true),
                          child: const Text('I-edit'),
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
      if (confirmed != true || !mounted) return;

      final quizName = activity['type'] as String? ?? 'Pagsusulit';
      final changed = await Navigator.push<bool>(
        context,
        MaterialPageRoute<bool>(
          builder: (context) => QuizDraftEditorScreen(
            activityId: activity['id'] as int,
            activityType: quizName,
            initialDetails: details,
            initialName: quizName,
            mode: QuizMode.values.byName(modeName),
            questions: questions,
          ),
        ),
      );
      if (changed == true && mounted) {
        setState(_reload);
        AppFeedback.show(
          'Nabago ang "$quizName". Wala nang Pilak na makukuha sa pagsusulit na ito.',
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Hindi mabago ang pagsusulit: $error')),
        );
      }
    }
  }

  Future<void> _repeatQuizActivity(Map<String, Object?> activity) async {
    try {
      final decodedDetails = jsonDecode(activity['details'] as String);
      if (decodedDetails is! Map) {
        throw const FormatException('Di-wasto ang detalye ng pagsusulit.');
      }
      final details = Map<String, Object?>.from(decodedDetails);
      final modeName = details['quizMode'];
      final sourceName = details['wordSource'];
      final rawQuestions = details['questions'];
      if (modeName is! String ||
          sourceName is! String ||
          rawQuestions is! List) {
        throw const FormatException('Di-wasto ang detalye ng pagsusulit.');
      }
      final mode = QuizMode.values.byName(modeName);
      final source = QuizWordSource.values.byName(sourceName);
      final parsedQuestions = rawQuestions.map((rawQuestion) {
        if (rawQuestion is! Map) {
          throw const FormatException('Di-wasto ang tanong sa pagsusulit.');
        }
        final question = Map<String, Object?>.from(rawQuestion);
        final options = question['options'];
        return QuizQuestion.fromJson({
          ...question,
          'options': options is List ? options : const <String>[],
        });
      }).toList();
      if (parsedQuestions.isEmpty) {
        throw const FormatException('Walang tanong sa pagsusulit na ito.');
      }

      var questions = parsedQuestions;
      if (mode == QuizMode.multipleChoice &&
          parsedQuestions.any(
            (question) =>
                question.options.length < 2 ||
                !question.options.any(
                  (option) =>
                      QuizBuilder.answerMatches(option, question.answer),
                ),
          )) {
        final quizWords = [
          for (final question in parsedQuestions)
            {'term': question.answer, 'definition': question.prompt},
        ];
        questions = QuizBuilder.build(
          mode: mode,
          words: quizWords,
          dictionaryWords: await DatabaseHelper.instance.getWords(),
        );
        if (questions.length != parsedQuestions.length) {
          throw const FormatException(
            'Hindi maitugma ang lahat ng tanong sa mga pagpipilian.',
          );
        }
      }

      if (!mounted) return;
      final quizName = activity['type'] as String? ?? 'Pagsusulit';
      final pilakService = PilakService.instance;
      await pilakService.initialize();
      final priorAttempts = await DatabaseHelper.instance.countActivityAttempts(
        quizName,
      );
      final pilakLocked = await DatabaseHelper.instance.isQuizPilakLocked(
        quizName,
      );
      final completedRepeats = priorAttempts > 0 ? priorAttempts - 1 : 0;
      final hasDecayReset =
          !pilakLocked && pilakService.quizDecayResetCredits > 0;
      final maximumPilak = pilakLocked
          ? 0
          : calculateAdarnaQuizPilak(
              questions.length,
              hasDecayReset ? 0 : priorAttempts,
              adarnaModeEnabled: pilakService.adarnaModeEnabled,
            );
      if (!mounted) return;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 24,
            vertical: 24,
          ),
          child: FrostedGoldSurface(
            borderRadius: BorderRadius.circular(22),
            child: Container(
              color: AppColors.parchment.withValues(alpha: 0.94),
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Ulitin ang pagsusulit?',
                    style: Theme.of(dialogContext).textTheme.titleLarge
                        ?.copyWith(
                          color: AppColors.midnight,
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '"$quizName" ay natapos na nang $priorAttempts beses '
                    'at naulit nang $completedRepeats beses. Ito ang '
                    'ika-${completedRepeats + 1} ulit.',
                    style: const TextStyle(
                      color: AppColors.sapphire,
                      fontSize: 14,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.baconBeige.withValues(alpha: 0.8),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: AppColors.gold.withValues(alpha: 0.7),
                      ),
                    ),
                    child: Text(
                      pilakLocked
                          ? 'Na-edit na ang pagsusulit na ito. Wala nang '
                                'Pilak na makukuha sa mga susunod na ulit.'
                          : maximumPilak > 0
                          ? 'Hanggang $maximumPilak Pilak ang maaari mong '
                                'makuha sa ulit na ito, depende sa iyong iskor.'
                          : 'Wala nang Pilak na makukuha sa ulit na ito, '
                                'pero maaari mo pa rin itong laruin.',
                      style: const TextStyle(
                        color: AppColors.midnight,
                        fontSize: 14,
                        height: 1.4,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (hasDecayReset) ...[
                    const SizedBox(height: 8),
                    const Text(
                      'Gagamitin ang iyong isang Pagbawi sa Bawas-Gantimpala '
                      'para ibalik ang buong gantimpala.',
                      style: TextStyle(
                        color: AppColors.sapphire,
                        fontSize: 12,
                        height: 1.35,
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: TextButton(
                          onPressed: () => Navigator.pop(dialogContext, false),
                          style: TextButton.styleFrom(
                            foregroundColor: AppColors.sapphire,
                            backgroundColor: AppColors.baconBeige,
                          ),
                          child: const Text('Kanselahin'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () => Navigator.pop(dialogContext, true),
                          icon: const Icon(Icons.play_arrow_rounded),
                          label: const Text('Ulitin'),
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
      if (confirmed != true || !mounted) return;
      final result = await Navigator.push<bool>(
        context,
        MaterialPageRoute<bool>(
          builder: (context) => QuizPlayScreen(
            name: quizName,
            mode: mode,
            source: source,
            questions: questions,
            kabanataNumber: details['kabanata'] as int?,
          ),
        ),
      );
      if (result == true && mounted) setState(_reload);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Hindi maulit ang pagsusulit: $error')),
        );
      }
    }
  }

  Future<void> _deleteQuizDraft(Map<String, Object?> draft) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Burahin ang nakaimbak na pagsusulit?'),
        content: Text('Burahin ang "${draft['name']}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Kanselahin'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Burahin'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      final deleted = await DatabaseHelper.instance.deleteQuizDraft(
        draft['id'] as int,
      );
      if (!mounted) return;
      setState(_reload);
      if (deleted == 0) {
        throw StateError('Hindi na makita ang nakaimbak na pagsusulit.');
      }
      AppFeedback.show(
        'Nabura ang pagsusulit na "${quizModeLabelFromValue(draft['name'] as String)}".',
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Hindi mabura ang pagsusulit: $error')),
        );
      }
    }
  }

  Widget _buildQuizDraftCard(Map<String, Object?> draft) => Card(
    color: AppColors.parchment.withValues(alpha: 0.94),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: BorderSide(color: AppColors.gold.withValues(alpha: 0.95), width: 2),
    ),
    margin: const EdgeInsets.only(bottom: 8),
    child: ListTile(
      leading: IconButton(
        tooltip: 'Ituloy ang pagsusulit',
        onPressed: () => _resumeQuizDraft(draft),
        style: IconButton.styleFrom(
          foregroundColor: AppColors.sapphire,
          backgroundColor: AppColors.baconBeige,
          side: BorderSide(color: AppColors.gold.withValues(alpha: 0.9)),
          shape: const CircleBorder(),
        ),
        icon: const Icon(Icons.play_arrow_rounded),
      ),
      title: Text(
        draft['name'] as String,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          color: AppColors.midnight,
          fontSize: 17,
          fontWeight: FontWeight.w800,
        ),
      ),
      subtitle: Text(
        _quizModeLabel(draft['mode'] as String),
        style: const TextStyle(
          color: AppColors.sapphire,
          fontWeight: FontWeight.w600,
        ),
      ),
      trailing: (draft['quiz_origin'] as String? ?? 'user') == 'admin'
          ? null
          : PopupMenuButton<String>(
              onSelected: (action) {
                if (action == 'edit') _editQuizDraft(draft);
                if (action == 'delete') _deleteQuizDraft(draft);
              },
              itemBuilder: (context) => const [
                PopupMenuItem(
                  value: 'edit',
                  child: Text('I-edit ang pagsusulit'),
                ),
                PopupMenuItem(value: 'delete', child: Text('Burahin')),
              ],
            ),
      onTap: () => _resumeQuizDraft(draft),
    ),
  );

  Widget _buildActivityCard(Map<String, Object?> activity) {
    final score = activity['score'] as int? ?? 0;
    final maxScore = activity['max_score'] as int? ?? 100;
    final isQuiz =
        activity['is_quiz'] == 1 || _quizClassification(activity) != null;
    final isAdminQuiz =
        isQuiz && (activity['quiz_origin'] as String? ?? 'user') == 'admin';
    return Card(
      color: AppColors.parchment.withValues(alpha: 0.94),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: AppColors.gold.withValues(alpha: 0.9),
          width: 1.5,
        ),
      ),
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        leading: IconButton(
          tooltip: isQuiz ? 'Ulitin ang pagsusulit' : 'Baguhin ang gawain',
          onPressed: isQuiz
              ? () => _repeatQuizActivity(activity)
              : () => _openForm(activity: activity),
          style: IconButton.styleFrom(
            foregroundColor: AppColors.sapphire,
            backgroundColor: AppColors.baconBeige,
            side: BorderSide(color: AppColors.gold.withValues(alpha: 0.9)),
            shape: const CircleBorder(),
          ),
          icon: Icon(
            isQuiz ? Icons.play_arrow_rounded : Icons.edit_note_outlined,
          ),
        ),
        title: Text(
          activity['type'] as String? ?? 'Gawain',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: AppColors.midnight,
            fontSize: 17,
            fontWeight: FontWeight.w800,
          ),
        ),
        subtitle: Text(
          isQuiz
              ? '${_quizModeLabel(_quizClassification(activity) ?? '')} · '
                    '$score / $maxScore puntos'
              : '$score / $maxScore puntos · '
                    '${_formatDate(activity['date'] as String?)}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: isAdminQuiz
            ? null
            : PopupMenuButton<String>(
                onSelected: (action) {
                  if (action == 'edit') {
                    if (isQuiz) {
                      _editQuizActivity(activity);
                    } else {
                      _openForm(activity: activity);
                    }
                  } else if (action == 'delete') {
                    _deleteActivity(activity);
                  }
                },
                itemBuilder: (context) => [
                  PopupMenuItem(
                    value: 'edit',
                    child: Text(isQuiz ? 'I-edit ang pagsusulit' : 'Baguhin'),
                  ),
                  const PopupMenuItem(value: 'delete', child: Text('Burahin')),
                ],
              ),
        onTap: isQuiz ? null : () => _openForm(activity: activity),
      ),
    );
  }

  String _quizModeLabel(String mode) => quizModeLabelFromValue(mode);

  String _quizSourceLabel(String source) =>
      quizWordSourceLabelFromValue(source);

  String? _quizClassification(Map<String, Object?> activity) {
    final details = activity['details'] as String?;
    if (details == null || details.isEmpty) return null;
    try {
      final decoded = jsonDecode(details);
      final mode = decoded is Map<String, dynamic> ? decoded['quizMode'] : null;
      return mode is String ? mode : null;
    } on FormatException {
      return null;
    }
  }

  int _itemCount(Map<String, Object?> activity) {
    final details = activity['details'] as String?;
    if (details != null && details.isNotEmpty) {
      try {
        final decoded = jsonDecode(details);
        final questions = decoded is Map<String, dynamic>
            ? decoded['questions']
            : null;
        if (questions is List) return questions.length;
      } on FormatException {
        // Older activity records may not store structured quiz details.
      }
    }
    return activity['max_score'] as int? ?? 0;
  }

  int _draftItemCount(Map<String, Object?> draft) {
    try {
      final decoded = jsonDecode(draft['questions'] as String);
      return decoded is List ? decoded.length : 0;
    } on FormatException {
      return 0;
    }
  }

  int _compareActivities(
    Map<String, Object?> left,
    Map<String, Object?> right,
  ) {
    int comparison;
    switch (_sortBy) {
      case 'name':
        comparison = quizModeLabelFromValue(left['type'] as String? ?? '')
            .toLowerCase()
            .compareTo(
              quizModeLabelFromValue(right['type'] as String? ?? '')
                  .toLowerCase(),
            );
      case 'classification':
        comparison = quizModeLabelFromValue(_quizClassification(left) ?? '')
            .toLowerCase()
            .compareTo(
              quizModeLabelFromValue(_quizClassification(right) ?? '')
                  .toLowerCase(),
            );
      case 'items':
        comparison = _itemCount(left).compareTo(_itemCount(right));
      default:
        comparison =
            (DateTime.tryParse(left['date'] as String? ?? '') ??
                    DateTime.fromMillisecondsSinceEpoch(0))
                .compareTo(
                  DateTime.tryParse(right['date'] as String? ?? '') ??
                      DateTime.fromMillisecondsSinceEpoch(0),
                );
    }
    return _sortAscending ? comparison : -comparison;
  }

  int _compareDrafts(Map<String, Object?> left, Map<String, Object?> right) {
    int comparison;
    switch (_sortBy) {
      case 'name':
        comparison = (left['name'] as String? ?? '').toLowerCase().compareTo(
          (right['name'] as String? ?? '').toLowerCase(),
        );
      case 'classification':
        comparison = quizModeLabelFromValue(left['mode'] as String? ?? '')
            .toLowerCase()
            .compareTo(
              quizModeLabelFromValue(right['mode'] as String? ?? '')
                  .toLowerCase(),
            );
      case 'items':
        comparison = _draftItemCount(left).compareTo(_draftItemCount(right));
      default:
        comparison =
            (DateTime.tryParse(left['created_at'] as String? ?? '') ??
                    DateTime.fromMillisecondsSinceEpoch(0))
                .compareTo(
                  DateTime.tryParse(right['created_at'] as String? ?? '') ??
                      DateTime.fromMillisecondsSinceEpoch(0),
                );
    }
    return _sortAscending ? comparison : -comparison;
  }

  Future<void> _openForm({Map<String, Object?>? activity}) async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute<bool>(
        builder: (context) => ActivityInputsScreen(
          selectedMode: activity?['type'] as String? ?? 'Multiple Choice',
          activity: activity,
        ),
      ),
    );
    if (changed == true && mounted) setState(_reload);
  }

  Future<void> _deleteActivity(Map<String, Object?> activity) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Burahin ang gawain?'),
        content: Text(
          'Burahin ang "${quizModeLabelFromValue(activity['type'] as String? ?? 'Gawain')}" sa kasaysayan?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Kanselahin'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Burahin'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await DatabaseHelper.instance.deleteActivity(activity['id'] as int);
      final details = activity['details'] as String? ?? '';
      AppFeedback.show(
        details.contains('"quizMode"')
            ? 'Nabura ang pagsusulit na "${quizModeLabelFromValue(activity['type'] as String? ?? 'Gawain')}" sa kasaysayan.'
            : 'Nabura ang gawaing "${quizModeLabelFromValue(activity['type'] as String? ?? 'Gawain')}".',
      );
      AppFeedback.showBadges(
        DatabaseHelper.instance.takeNewlyUnlockedRewards(),
      );
      if (mounted) setState(_reload);
    }
  }

  Widget _buildHistoryFilters() {
    final categoryLabel = _category == 'All'
        ? 'Lahat ng pangkat'
        : quizModeLabelFromValue(_category);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: FrostedDropdownMenu<String>(
              options: const [
                FrostedDropdownOption(value: 'All', label: 'Lahat ng pangkat'),
                FrostedDropdownOption(
                  value: 'multipleChoice',
                  label: 'Maraming Pagpipilian',
                ),
                FrostedDropdownOption(
                  value: 'identification',
                  label: 'Pagtukoy',
                ),
                FrostedDropdownOption(
                  value: 'flashcards',
                  label: 'Mga Kard ng Salita',
                ),
              ],
              onSelected: (value) => setState(() => _category = value),
              minWidth: 240,
              child: FrostedGoldSurface(
                child: SizedBox(
                  height: 56,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                'Uri ng pagsusulit',
                                style: Theme.of(context).textTheme.labelSmall
                                    ?.copyWith(color: AppColors.sapphire),
                              ),
                              Text(
                                categoryLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: AppColors.midnight,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Icon(
                          Icons.arrow_drop_down,
                          color: AppColors.sapphire,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          MagneticSortButton<String>(
            value: _sortBy,
            options: const [
              MagneticSortOption(value: 'date', label: 'Petsa'),
              MagneticSortOption(value: 'name', label: 'Pangalan'),
              MagneticSortOption(value: 'classification', label: 'Pangkat'),
              MagneticSortOption(value: 'items', label: 'Bilang'),
            ],
            onChanged: (value) => setState(() => _sortBy = value),
            ascending: _sortAscending,
            onAscendingChanged: (value) =>
                setState(() => _sortAscending = value),
          ),
        ],
      ),
    );
  }

  Widget _buildQuizSourceSwitcher() {
    Widget sourceChip({
      required _QuizSourceFilter source,
      required String label,
      required IconData icon,
    }) {
      final isActive = _quizSource == source;
      return Expanded(
        child: Semantics(
          button: true,
          selected: isActive,
          child: InkWell(
            onTap: () => setState(() => _quizSource = source),
            borderRadius: BorderRadius.circular(17),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              height: 34,
              decoration: BoxDecoration(
                color: isActive
                    ? AppColors.midnight
                    : AppColors.midnight.withValues(alpha: 0.32),
                borderRadius: BorderRadius.circular(17),
                border: Border.all(
                  color: isActive
                      ? AppColors.gold
                      : AppColors.gold.withValues(alpha: 0.42),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    icon,
                    size: 16,
                    color: isActive
                        ? AppColors.gold
                        : AppColors.parchment.withValues(alpha: 0.78),
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: isActive
                            ? AppColors.gold
                            : AppColors.parchment.withValues(alpha: 0.78),
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      child: Row(
        children: [
          sourceChip(
            source: _QuizSourceFilter.admin,
            label: 'Para sa Iyo',
            icon: Icons.workspace_premium_rounded,
          ),
          const SizedBox(width: 8),
          sourceChip(
            source: _QuizSourceFilter.user,
            label: 'Sariling Gawain',
            icon: Icons.person_rounded,
          ),
        ],
      ),
    );
  }

  Widget _buildDraftsTab(List<Map<String, Object?>> drafts) {
    final visibleDrafts = drafts.where((draft) {
      final mode = draft['mode'] as String? ?? '';
      final name = draft['name'] as String? ?? '';
      final source = draft['source'] as String? ?? '';
      final query = _query.toLowerCase();
      return _matchesQuizSource(draft) &&
          (_category == 'All' || mode == _category) &&
          (query.isEmpty ||
              name.toLowerCase().contains(query) ||
              quizModeLabelFromValue(mode).toLowerCase().contains(query) ||
              _quizSourceLabel(source).toLowerCase().contains(query));
    }).toList()..sort(_compareDrafts);
    return Column(
      children: [
        _buildQuizSourceSwitcher(),
        _buildHistoryFilters(),
        Expanded(
          child: visibleDrafts.isEmpty
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: FrostedGoldSurface(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Text(
                          'Walang nakaimbak na pagsusulit na tumutugma sa mga filter.',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 90),
                  itemCount: visibleDrafts.length,
                  itemBuilder: (context, index) =>
                      _buildQuizDraftCard(visibleDrafts[index]),
                ),
        ),
      ],
    );
  }

  Widget _buildHistoryTab(List<Map<String, Object?>> activities) {
    return Column(
      children: [
        _buildQuizSourceSwitcher(),
        _buildHistoryFilters(),
        Expanded(
          child: activities.isEmpty
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: FrostedGoldSurface(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Text(
                          'Wala pang mga gawain. Kumpletuhin ang pagsusulit upang makita rito ang kasaysayan.',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
                  itemCount: activities.length,
                  itemBuilder: (context, index) =>
                      _buildActivityCard(activities[index]),
                ),
        ),
      ],
    );
  }

  void _showQuizTabsInfo() {
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        Widget infoSection({
          required IconData icon,
          required String title,
          required Widget content,
        }) {
          return Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.baconBeige.withValues(alpha: 0.78),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.gold.withValues(alpha: 0.58)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, color: AppColors.sapphire, size: 22),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          color: AppColors.midnight,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      content,
                    ],
                  ),
                ),
              ],
            ),
          );
        }

        const bodyStyle = TextStyle(
          color: AppColors.sapphire,
          fontSize: 13,
          height: 1.4,
        );

        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 20,
            vertical: 24,
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: FrostedGoldSurface(
              borderRadius: BorderRadius.circular(24),
              child: Container(
                color: AppColors.parchment.withValues(alpha: 0.92),
                padding: const EdgeInsets.all(20),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: AppColors.sapphire,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: AppColors.gold,
                                width: 1.5,
                              ),
                            ),
                            child: const Icon(
                              Icons.quiz_outlined,
                              color: Color(0xFFFFF8E7),
                              size: 21,
                            ),
                          ),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Text(
                              'Mga pagsusulit',
                              style: TextStyle(
                                color: AppColors.midnight,
                                fontSize: 21,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Isara',
                            onPressed: () => Navigator.pop(dialogContext),
                            icon: const Icon(Icons.close),
                            style: IconButton.styleFrom(
                              foregroundColor: AppColors.sapphire,
                              backgroundColor: AppColors.baconBeige,
                              shape: const CircleBorder(),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      infoSection(
                        icon: Icons.bookmark_outline,
                        title: 'Nakaimbak',
                        content: const Text(
                          'Mga pagsusulit na maaari mong ituloy o i-edit. '
                          'Kapag natapos, aalis ito rito at mapupunta sa Kasaysayan.',
                          style: bodyStyle,
                        ),
                      ),
                      const SizedBox(height: 10),
                      infoSection(
                        icon: Icons.history,
                        title: 'Kasaysayan',
                        content: const Text(
                          'Dito makikita ang mga natapos na pagsusulit. '
                          'Maaari mong ulitin ang alinman sa mga ito.',
                          style: bodyStyle,
                        ),
                      ),
                      const SizedBox(height: 10),
                      infoSection(
                        icon: Icons.replay_outlined,
                        title: 'Pilak sa mga pag-uulit',
                        content: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Bawat ulit ay nagbabawas ng 33% ng orihinal '
                              'na iskor sa Pilak. May gantimpala ang unang '
                              '3 ulit; mula ika-4 na ulit, wala nang Pilak. '
                              'Maaari ka pa ring maglaro.',
                              style: bodyStyle,
                            ),
                            const SizedBox(height: 10),
                            Text(
                              'Halimbawa sa iskor na 100',
                              style: Theme.of(dialogContext)
                                  .textTheme
                                  .labelMedium
                                  ?.copyWith(
                                    color: AppColors.sapphire,
                                    fontWeight: FontWeight.w700,
                                  ),
                            ),
                            const SizedBox(height: 5),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 9,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.parchment,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: AppColors.gold.withValues(alpha: 0.7),
                                ),
                              ),
                              child: const FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  '100 → 67 → 34 → 1 → 0 Pilak',
                                  style: TextStyle(
                                    color: AppColors.midnight,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'Ang unang 3 ulit ay may minimum na 1 Pilak '
                              'kung may puntos. Doble ang halaga sa Adarna Mode. '
                              'Maaaring gamitin ang “Pagbawi sa Bawas-Gantimpala” '
                              'para ibalik ang buong gantimpala nang isang beses.',
                              style: bodyStyle,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: TextButton(
                          onPressed: () => Navigator.pop(dialogContext),
                          style: TextButton.styleFrom(
                            foregroundColor: AppColors.sapphire,
                            backgroundColor: AppColors.baconBeige,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 10,
                            ),
                          ),
                          child: const Text(
                            'Isara',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: const Text('Mga Gawain'),
        centerTitle: true,
        leading: IconButton(
          tooltip: 'Tungkol sa mga pagsusulit',
          style: IconButton.styleFrom(
            foregroundColor: const Color(0xFFFFF8E7),
            backgroundColor: AppColors.sapphire.withValues(alpha: 0.72),
            side: BorderSide(color: AppColors.gold.withValues(alpha: 0.8)),
            shape: const CircleBorder(),
          ),
          onPressed: _showQuizTabsInfo,
          icon: const Icon(Icons.info_outline),
        ),
        actions: [
          if (!widget.openWithSearch)
            IconButton(
              tooltip: 'Maghanap ng mga gawain',
              icon: const Hero(
                tag: 'tala_search_bar',
                child: Icon(Icons.search),
              ),
              onPressed: () {
                Navigator.push<void>(
                  context,
                  MaterialPageRoute<void>(
                    builder: (context) => AdarnaImageBackground(
                      child: ActivitiesScreen(
                        openWithSearch: true,
                        initialQuery: _query,
                        initialCategory: _category,
                        initialSortBy: _sortBy,
                        initialSortAscending: _sortAscending,
                      ),
                    ),
                  ),
                );
              },
            ),
        ],
      ),
      body: Column(
        children: [
          if (widget.openWithSearch)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Hero(
                tag: 'tala_search_bar',
                child: Material(
                  type: MaterialType.transparency,
                  child: FrostedGlassSearchField(
                    child: TextField(
                      controller: _searchController,
                      autofocus: true,
                      textInputAction: TextInputAction.search,
                      decoration: InputDecoration(
                        hintText: 'Maghanap ng mga gawain',
                        prefixIcon: const Icon(Icons.search),
                        suffixIcon: AnimatedSearchTrailingIcon(
                          controller: _searchController,
                          onSearch: () => FocusScope.of(context).unfocus(),
                          onClear: () {
                            _searchController.clear();
                            setState(() => _query = '');
                          },
                          hideWhenEmpty: true,
                        ),
                        border: InputBorder.none,
                        filled: false,
                        fillColor: Colors.transparent,
                      ),
                      onChanged: (value) => setState(() => _query = value),
                      onSubmitted: (_) => FocusScope.of(context).unfocus(),
                    ),
                  ),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
            child: Container(
              decoration: BoxDecoration(
                color: AppColors.midnight.withValues(alpha: 0.7),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: AppColors.gold.withValues(alpha: 0.76),
                ),
              ),
              child: TabBar(
                controller: _tabController,
                labelColor: Color(0xFFFFF8E7),
                unselectedLabelColor: Color(0xFFFFD978),
                labelStyle: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
                unselectedLabelStyle: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
                indicatorColor: AppColors.gold,
                tabs: [
                  Tab(text: 'Mga Nakaimbak'),
                  Tab(text: 'Kasaysayan'),
                ],
              ),
            ),
          ),
          Expanded(
            child: FutureBuilder<List<Map<String, Object?>>>(
              future: _activities,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(
                    child: FrostedGoldSurface(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(
                          'Hindi mabuksan ang mga gawain: ${snapshot.error}',
                        ),
                      ),
                    ),
                  );
                }
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final activities = snapshot.data!.where((activity) {
                  final type = activity['type'] as String? ?? '';
                  final details = activity['details'] as String? ?? '';
                  final matchesType =
                      _category == 'All' ||
                      _quizClassification(activity) == _category;
                  final matchesQuery =
                      _query.isEmpty ||
                      type.toLowerCase().contains(_query.toLowerCase()) ||
                      details.toLowerCase().contains(_query.toLowerCase());
                  return _matchesQuizSource(activity) &&
                      matchesType &&
                      matchesQuery;
                }).toList()..sort(_compareActivities);
                return FutureBuilder<List<Map<String, Object?>>>(
                  future: _quizDrafts,
                  builder: (context, draftsSnapshot) {
                    if (draftsSnapshot.hasError) {
                      return Center(
                        child: FrostedGoldSurface(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Text(
                              'Hindi mabuksan ang mga nakaimbak na pagsusulit: ${draftsSnapshot.error}',
                            ),
                          ),
                        ),
                      );
                    }
                    if (!draftsSnapshot.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    return TabBarView(
                      controller: _tabController,
                      children: [
                        MagneticRefreshIndicator(
                          onRefresh: _refresh,
                          child: _buildDraftsTab(draftsSnapshot.data!),
                        ),
                        MagneticRefreshIndicator(
                          onRefresh: _refresh,
                          child: _buildHistoryTab(activities),
                        ),
                      ],
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: AnimatedOpacity(
        opacity: _quizSource == _QuizSourceFilter.user ? 1 : 0,
        duration: const Duration(milliseconds: 180),
        child: IgnorePointer(
          ignoring: _quizSource != _QuizSourceFilter.user,
          child: Tooltip(
            message: 'Magdagdag ng gawain',
            child: FrostedGoldSurface(
              borderRadius: BorderRadius.circular(16),
              child: SizedBox(
                width: 56,
                height: 56,
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => _showChooseModeDialog(context),
                    child: Icon(
                      Icons.add,
                      color: Theme.of(context).colorScheme.onSecondary,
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

  String _formatDate(String? value) {
    final date = DateTime.tryParse(value ?? '');
    if (date == null) return 'Walang petsang nakatala';
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
  }

  void _showChooseModeDialog(BuildContext context) {
    showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Bagong gawain',
      barrierColor: Colors.black54,
      transitionDuration: const Duration(milliseconds: 260),
      pageBuilder: (context, animation, secondaryAnimation) {
        return ScaleTransition(
          scale: CurvedAnimation(parent: animation, curve: Curves.easeOutBack),
          child: FadeTransition(
            opacity: animation,
            child: Center(
              child: ChooseModeDialog(
                onCompleted: (quizCompleted) {
                  if (!mounted) return;
                  setState(_reload);
                  if (quizCompleted) _tabController.animateTo(1);
                },
              ),
            ),
          ),
        );
      },
    );
  }
}
