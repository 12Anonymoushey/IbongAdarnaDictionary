import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:animations/animations.dart';
import 'package:flutter/material.dart';

import '../../app/themes/app_colors.dart';
import '../../data/database_helper.dart';
import '../../services/app_feedback.dart';
import '../../widgets/adarna_image_background.dart';
import '../../widgets/frosted_dropdown_menu.dart';
import '../../widgets/frosted_glass.dart';
import '../../widgets/local_or_asset_image.dart';
import '../../widgets/pilak_icon.dart';
import '../kabanata/kabanata_data.dart';
import '../pilak/pilak_service.dart';
import 'quiz_builder.dart';

class QuizSetupScreen extends StatefulWidget {
  const QuizSetupScreen({super.key, required this.selectedMode});

  final String selectedMode;

  @override
  State<QuizSetupScreen> createState() => _QuizSetupScreenState();
}

enum QuizSetupOutcome { savedForLater, completed }

class _QuizSetupScreenState extends State<QuizSetupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _countController = TextEditingController(text: '5');
  final _searchController = TextEditingController();
  final List<_FreestyleEntry> _freestyleEntries = [_FreestyleEntry()];
  Timer? _countRepeatTimer;
  late final QuizMode _mode;
  late final Future<List<Map<String, Object?>>> _dictionaryWords;
  QuizWordSource _source = QuizWordSource.freestyle;
  final Set<int> _selectedWordIds = {};
  int _selectedKabanata = 1;
  String _searchQuery = '';
  int? _wordCountWhenPickerOpened;
  String? _nameError;
  int? _reviewQuestionCount;
  bool _isStarting = false;
  int _wizardStep = 0;

  @override
  void initState() {
    super.initState();
    _mode = _parseMode(widget.selectedMode);
    _nameController.text = quizModeLabelFromValue(widget.selectedMode);
    _dictionaryWords = _loadDictionaryWords();
  }

  Future<List<Map<String, Object?>>> _loadDictionaryWords() async {
    await PilakService.instance.initialize();
    return DatabaseHelper.instance.getWords();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _countController.dispose();
    _searchController.dispose();
    _countRepeatTimer?.cancel();
    for (final entry in _freestyleEntries) {
      entry.dispose();
    }
    super.dispose();
  }

  List<QuizQuestion>? _createQuestions(
    List<Map<String, Object?>> dictionaryWords,
  ) {
    if (!_formKey.currentState!.validate()) return null;
    List<Map<String, Object?>> quizWords;
    switch (_source) {
      case QuizWordSource.freestyle:
        quizWords = [
          for (final entry in _freestyleEntries)
            {
              'term': entry.termController.text.trim(),
              'definition': entry.definitionController.text.trim(),
            },
        ];
        final terms = quizWords
            .map(
              (word) => (word['term'] as String)
                  .trim()
                  .replaceAll(RegExp(r'\s+'), ' ')
                  .toLowerCase(),
            )
            .toList();
        if (terms.toSet().length != terms.length) {
          _showMessage('Dapat magkakaiba ang mga salitang inilagay.');
          return null;
        }
      case QuizWordSource.chooseWords:
        final count = int.parse(_countController.text.trim());
        if (_selectedWordIds.length != count) {
          _showMessage('Pumili ng eksaktong $count salita upang magpatuloy.');
          return null;
        }
        quizWords = dictionaryWords
            .where((word) => _selectedWordIds.contains(word['id'] as int))
            .toList();
      case QuizWordSource.randomWords:
        final count = int.parse(_countController.text.trim());
        try {
          quizWords = QuizBuilder.randomWords(dictionaryWords, count);
        } on RangeError {
          _showMessage(
            'Pumili ng bilang mula 1 hanggang sa dami ng mga salitang mayroon.',
          );
          return null;
        }
      case QuizWordSource.kabanataQuiz:
        quizWords = _chapterQuizWords(dictionaryWords);
        if (quizWords.isEmpty) {
          _showMessage(
            'Wala pang salitang nakatala sa Kabanata $_selectedKabanata.',
          );
          return null;
        }
    }

    try {
      return QuizBuilder.build(
        mode: _mode,
        words: quizWords,
        dictionaryWords: dictionaryWords,
      );
    } on ArgumentError catch (error) {
      _showMessage(
        error.message?.toString() ?? 'Hindi malikha ang pagsusulit.',
      );
      return null;
    }
  }

  String get _quizName => _source == QuizWordSource.kabanataQuiz
      ? '${_nameController.text.trim()} - Kabanata $_selectedKabanata'
      : _nameController.text.trim();

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _goToStep(int step) {
    _stopWordCountRepeat();
    var selectionWasReset = false;
    setState(() {
      if (_source == QuizWordSource.chooseWords) {
        final count = int.tryParse(_countController.text.trim());
        if (_wizardStep == 2 && step == 3) {
          if (_wordCountWhenPickerOpened != null &&
              count != _wordCountWhenPickerOpened &&
              _selectedWordIds.isNotEmpty) {
            _selectedWordIds.clear();
            selectionWasReset = true;
          }
          _wordCountWhenPickerOpened = count;
        }
      }
      _wizardStep = step;
    });
    if (selectionWasReset) {
      _showMessage(
        'Binago ang bilang ng salita. Pumili muli mula sa talahuluganan.',
      );
    }
  }

  void _setWordCount(int value, int availableCount) {
    if (availableCount < 1) return;
    final boundedValue = value.clamp(1, availableCount).toInt();
    if (_countController.text == '$boundedValue') return;
    setState(() => _countController.text = boundedValue.toString());
  }

  void _startWordCountRepeat(int change, int availableCount) {
    _countRepeatTimer?.cancel();
    _adjustWordCount(change * 5, availableCount);
    _countRepeatTimer = Timer.periodic(
      const Duration(milliseconds: 180),
      (_) => _adjustWordCount(change * 5, availableCount),
    );
  }

  void _stopWordCountRepeat() {
    _countRepeatTimer?.cancel();
    _countRepeatTimer = null;
  }

  void _adjustWordCount(int change, int availableCount) {
    final current = int.tryParse(_countController.text) ?? 1;
    _setWordCount(current + change, availableCount);
  }

  Future<void> _editWordCount(int availableCount) async {
    final controller = TextEditingController(text: _countController.text);
    String? errorText;
    final value = await showDialog<int>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('Bilang ng mga salita'),
          content: TextField(
            controller: controller,
            autofocus: true,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.done,
            decoration: InputDecoration(
              labelText: 'Bilang (1-$availableCount)',
              errorText: errorText,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Kanselahin'),
            ),
            FilledButton(
              onPressed: () {
                final parsed = int.tryParse(controller.text.trim());
                if (parsed == null || parsed < 1 || parsed > availableCount) {
                  setDialogState(
                    () => errorText =
                        'Maglagay ng bilang mula 1 hanggang '
                        '$availableCount.',
                  );
                  return;
                }
                Navigator.pop(dialogContext, parsed);
              },
              child: const Text('Ilapat'),
            ),
          ],
        ),
      ),
    );
    controller.dispose();
    if (value != null && mounted) _setWordCount(value, availableCount);
  }

  Widget _buildWordCountAdjustButton({
    required int change,
    required int availableCount,
    required IconData icon,
    required String label,
  }) {
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _adjustWordCount(change, availableCount),
        onLongPressStart: (_) => _startWordCountRepeat(change, availableCount),
        onLongPressEnd: (_) => _stopWordCountRepeat(),
        onLongPressCancel: _stopWordCountRepeat,
        child: Container(
          width: 56,
          height: 56,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0xFFEFE4CE),
            border: Border.all(color: AppColors.gold, width: 2),
          ),
          child: Icon(icon, color: const Color(0xFF101B2F), size: 28),
        ),
      ),
    );
  }

  Widget _buildCountPreset({
    required String label,
    required int value,
    required int count,
    required int availableCount,
  }) {
    final selected = count == value;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      onSelected: (_) => _setWordCount(value, availableCount),
      backgroundColor: const Color(0xFFEFE4CE),
      selectedColor: const Color(0xFF101B2F),
      side: BorderSide(color: AppColors.gold.withValues(alpha: 0.8)),
      labelStyle: TextStyle(
        color: selected ? const Color(0xFFFFF8E7) : const Color(0xFF101B2F),
        fontWeight: FontWeight.w600,
      ),
      visualDensity: VisualDensity.compact,
      padding: const EdgeInsets.symmetric(horizontal: 6),
    );
  }

  Widget _buildItemCountStep(
    int availableCount, {
    required VoidCallback onContinue,
  }) {
    final parsedCount = int.tryParse(_countController.text) ?? 1;
    final count = availableCount > 0
        ? parsedCount.clamp(1, availableCount).toInt()
        : 0;
    final estimatedMinutes = ((count * 12) / 60).ceil().clamp(1, 999);

    return SafeArea(
      top: false,
      child: Column(
        children: [
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: (constraints.maxHeight - 32).clamp(
                      0,
                      double.infinity,
                    ),
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 480),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8F2E4),
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: AppColors.gold, width: 1.5),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.12),
                              blurRadius: 16,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: availableCount < 1
                            ? const Text(
                                'Walang salitang maaaring piliin sa talahuluganan.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: Color(0xFF101B2F),
                                  fontWeight: FontWeight.w600,
                                ),
                              )
                            : Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      _buildWordCountAdjustButton(
                                        change: -1,
                                        availableCount: availableCount,
                                        icon: Icons.remove,
                                        label: 'Bawasan ng isa',
                                      ),
                                      const SizedBox(width: 20),
                                      InkWell(
                                        onTap: () =>
                                            _editWordCount(availableCount),
                                        borderRadius: BorderRadius.circular(12),
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 2,
                                          ),
                                          child: Text(
                                            '$count',
                                            style: const TextStyle(
                                              color: Color(0xFF101B2F),
                                              fontSize: 48,
                                              height: 1,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 20),
                                      _buildWordCountAdjustButton(
                                        change: 1,
                                        availableCount: availableCount,
                                        icon: Icons.add,
                                        label: 'Dagdagan ng isa',
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'sa $availableCount na salita',
                                    style: TextStyle(
                                      color: AppColors.sapphire.withValues(
                                        alpha: 0.72,
                                      ),
                                      fontSize: 12,
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  Wrap(
                                    alignment: WrapAlignment.center,
                                    spacing: 6,
                                    runSpacing: 4,
                                    children: [
                                      for (final preset in [5, 10, 15, 20])
                                        if (preset < availableCount)
                                          _buildCountPreset(
                                            label: '$preset',
                                            value: preset,
                                            count: count,
                                            availableCount: availableCount,
                                          ),
                                      _buildCountPreset(
                                        label: 'Lahat ($availableCount)',
                                        value: availableCount,
                                        count: count,
                                        availableCount: availableCount,
                                      ),
                                    ],
                                  ),
                                  if (availableCount > 1) ...[
                                    const SizedBox(height: 8),
                                    SliderTheme(
                                      data: SliderTheme.of(context).copyWith(
                                        trackHeight: 4,
                                        activeTrackColor: AppColors.gold,
                                        inactiveTrackColor: const Color(
                                          0xFFD8CBB2,
                                        ),
                                        thumbColor: const Color(0xFF101B2F),
                                        overlayColor: AppColors.gold.withValues(
                                          alpha: 0.18,
                                        ),
                                      ),
                                      child: Slider(
                                        value: count.toDouble(),
                                        min: 1,
                                        max: availableCount.toDouble(),
                                        divisions: availableCount - 1,
                                        onChanged: (value) => _setWordCount(
                                          value.round(),
                                          availableCount,
                                        ),
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 8),
                                  Text(
                                    'Tinatayang oras: ~$estimatedMinutes minuto',
                                    style: TextStyle(
                                      color: AppColors.sapphire.withValues(
                                        alpha: 0.72,
                                      ),
                                      fontSize: 12,
                                      fontStyle: FontStyle.italic,
                                    ),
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
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => _goToStep(1),
                      style: _secondaryWizardButtonStyle(),
                      child: const Text('Bumalik'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: availableCount < 1
                          ? null
                          : () {
                              if (_canChooseWordCount(availableCount)) {
                                onContinue();
                              }
                            },
                      child: const Text('Magpatuloy'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  bool _canContinue(List<Map<String, Object?>> words) {
    if (_wizardStep == 0) {
      final nameIsValid = _nameController.text.trim().isNotEmpty;
      setState(() {
        _nameError = nameIsValid
            ? null
            : 'Maglagay ng pangalan para sa pagsusulit.';
      });
      final canContinue = nameIsValid;
      if (canContinue) {
        setState(() => _nameError = null);
      }
      return canContinue;
    }
    if (_wizardStep == 1) {
      final canContinue = _formKey.currentState?.validate() ?? false;
      if (canContinue &&
          (_source == QuizWordSource.chooseWords ||
              _source == QuizWordSource.randomWords) &&
          words.isNotEmpty) {
        final count = int.tryParse(_countController.text.trim());
        if (count == null || count < 1 || count > words.length) {
          _countController.text = words.length < 5 ? '${words.length}' : '5';
        }
      }
      return canContinue;
    }
    if (_source == QuizWordSource.chooseWords && _wizardStep == 2) {
      return _canChooseWordCount(words.length);
    }
    if ((_source == QuizWordSource.chooseWords && _wizardStep == 3) ||
        (_source != QuizWordSource.chooseWords && _wizardStep == 2)) {
      final questions = _createQuestions(words);
      if (questions == null) return false;
      _reviewQuestionCount = questions.length;
      return true;
    }
    return false;
  }

  bool _canChooseWordCount(int availableCount) {
    final selectedCount = int.tryParse(_countController.text.trim());
    if (selectedCount == null ||
        selectedCount < 1 ||
        selectedCount > availableCount) {
      _showMessage(
        availableCount == 0
            ? 'Walang salitang maaaring piliin sa talahuluganan.'
            : 'Pumili ng bilang mula 1 hanggang $availableCount.',
      );
      return false;
    }
    return true;
  }

  Widget _buildCenteredStepContent(List<Widget> children) {
    return CustomScrollView(
      slivers: [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: children,
              ),
            ),
          ),
        ),
      ],
    );
  }

  ButtonStyle _secondaryWizardButtonStyle() => OutlinedButton.styleFrom(
    foregroundColor: AppColors.sapphire,
    backgroundColor: AppColors.baconBeige,
    side: const BorderSide(color: AppColors.gold, width: 2),
    minimumSize: const Size.fromHeight(48),
    padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
    textStyle: const TextStyle(fontWeight: FontWeight.w600),
  );

  Future<void> _confirmWizardAction({
    required List<Map<String, Object?>> words,
    required bool startImmediately,
  }) async {
    final questions = _createQuestions(words);
    if (questions == null) return;
    final confirmed = await showGeneralDialog<bool>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Kumpirmasyon',
      barrierColor: Colors.black54,
      transitionDuration: const Duration(milliseconds: 260),
      pageBuilder: (context, animation, secondaryAnimation) {
        final actionLabel = startImmediately ? 'Simulan na' : 'Itala';
        return ScaleTransition(
          scale: CurvedAnimation(parent: animation, curve: Curves.easeOutBack),
          child: FadeTransition(
            opacity: animation,
            child: Center(
              child: FrostedGoldSurface(
                borderRadius: BorderRadius.circular(24),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 340),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          '$actionLabel ang pagsusulit?',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: AppColors.midnight,
                            fontSize: 20,
                            height: 1.2,
                            fontWeight: FontWeight.w700,
                            decoration: TextDecoration.none,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          '$_quizName · ${questions.length} '
                          '${questions.length == 1 ? 'aytem' : 'na aytem'}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: AppColors.sapphire,
                            fontSize: 16,
                            height: 1.35,
                            fontWeight: FontWeight.w600,
                            decoration: TextDecoration.none,
                          ),
                        ),
                        const SizedBox(height: 18),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () => Navigator.pop(context, false),
                                child: const Text('Kanselahin'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: FilledButton(
                                onPressed: () => Navigator.pop(context, true),
                                child: Text(actionLabel),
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
        );
      },
    );
    if (confirmed != true) return;

    setState(() => _isStarting = true);
    try {
      final draftId = await DatabaseHelper.instance.saveQuizDraft(
        name: _quizName,
        mode: _mode.name,
        source: _source.name,
        kabanataNumber: _source == QuizWordSource.kabanataQuiz
            ? _selectedKabanata
            : null,
        questions: jsonEncode(
          questions.map((question) => question.toJson()).toList(),
        ),
      );
      if (!mounted) return;
      if (startImmediately) {
        AppFeedback.show('Nalikha ang pagsusulit. Sisimulan ang $_quizName.');
        final completed = await Navigator.push<bool>(
          context,
          MaterialPageRoute<bool>(
            builder: (context) => QuizPlayScreen(
              name: _quizName,
              mode: _mode,
              source: _source,
              questions: questions,
              kabanataNumber: _source == QuizWordSource.kabanataQuiz
                  ? _selectedKabanata
                  : null,
            ),
          ),
        );
        if (completed == true) {
          try {
            final deleted = await DatabaseHelper.instance.deleteQuizDraft(
              draftId,
            );
            if (deleted == 0) {
              throw StateError('Hindi na makita ang nakaimbak na pagsusulit.');
            }
          } catch (error) {
            AppFeedback.show(
              'Natapos ang pagsusulit, ngunit hindi naalis sa mga nakaimbak: $error',
            );
          }
        }
        if (mounted) {
          Navigator.pop(
            context,
            completed == true
                ? QuizSetupOutcome.completed
                : QuizSetupOutcome.savedForLater,
          );
        }
      } else {
        AppFeedback.show('Naitala ang pagsusulit na "$_quizName" para mamaya.');
        Navigator.pop(context, QuizSetupOutcome.savedForLater);
      }
    } catch (error) {
      _showMessage('Hindi maitala ang pagsusulit: $error');
    } finally {
      if (mounted) setState(() => _isStarting = false);
    }
  }

  Widget _buildQuizNameField() {
    return TextField(
      controller: _nameController,
      textCapitalization: TextCapitalization.sentences,
      style: Theme.of(context).textTheme.bodyMedium
          ?.copyWith(color: AppColors.sapphire),
      decoration: InputDecoration(
        labelText: 'Pangalan ng pagsusulit',
        labelStyle: Theme.of(context).textTheme.bodySmall
            ?.copyWith(color: AppColors.sapphire),
        errorText: _nameError,
        filled: false,
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
        errorBorder: InputBorder.none,
        focusedErrorBorder: InputBorder.none,
        contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      ),
      onChanged: (value) {
        if (_nameError != null && value.trim().isNotEmpty) {
          setState(() => _nameError = null);
        }
      },
    );
  }

  String get _freestyleDescription => _mode == QuizMode.multipleChoice
      ? 'Magdagdag ng hindi bababa sa dalawang pares ng salita at kahulugan. '
            'Kukunin sa talahuluganan ang mga maling pagpipilian.'
      : 'Idagdag ang mga salita at kahulugang nais mong pag-aralan.';

  bool get _isReviewStep =>
      _wizardStep == (_source == QuizWordSource.chooseWords ? 4 : 3);

  String get _wizardStepTitle {
    if (_wizardStep == 0) return 'Hakbang 1: Pangalan ng gawain';
    if (_wizardStep == 1) return 'Hakbang 2: Paraan ng gawain';
    if (_source == QuizWordSource.randomWords && _wizardStep == 2) {
      return 'Hakbang 3: Itakda ang bilang ng salita';
    }
    if (_source == QuizWordSource.chooseWords) {
      return switch (_wizardStep) {
        2 => 'Hakbang 3: Itakda ang bilang ng salita',
        3 => 'Hakbang 4: Maghanap sa talahuluganan',
        _ => 'Hakbang 5: Pangkalahatang pagsusuri',
      };
    }
    if (_wizardStep == 2) {
      return 'Hakbang 3: ${quizWordSourceLabelFromValue(_source.name)}';
    }
    return 'Hakbang 4: Pangkalahatang pagsusuri';
  }

  String get _wizardStepDescription {
    if (_wizardStep == 0) {
      return 'Bigyan ng natatanging pangalan ang gawain para madali mo itong '
          'makilala sa mga card.';
    }
    if (_wizardStep == 1) {
      return 'Piliin kung paano bubuuin ang mga salita at tanong.';
    }
    if (_source == QuizWordSource.chooseWords && _wizardStep == 2) {
      return 'Piliin kung ilang salita ang gusto mong isama sa pagsusulit.';
    }
    if (_source == QuizWordSource.chooseWords && _wizardStep == 3) {
      return 'Maghanap sa talahuluganan at piliin ang itinakdang dami ng salita.';
    }
    if (_wizardStep == 2) {
      return switch (_source) {
        QuizWordSource.freestyle => _freestyleDescription,
        QuizWordSource.chooseWords => '',
        QuizWordSource.randomWords =>
          'Itakda ang dami ng salita. Pipiliin ang mga ito nang sapalaran mula '
              'sa talahuluganan, nang walang nauulit.',
        QuizWordSource.kabanataQuiz =>
          'Pumili ng kabanata. Gagamitin sa pagsusulit ang mga salitang '
              'nakatala rito.',
      };
    }
    return 'Suriin ang mga detalye bago simulan o itala ang pagsusulit para '
        'mamaya.';
  }

  Widget _buildWizardAppBarTitle() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _wizardStepTitle,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            color: AppColors.sapphire,
            fontSize: 18,
            height: 1.15,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          _wizardStepDescription,
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: AppColors.sapphire,
            fontSize: 12,
            height: 1.2,
            fontWeight: FontWeight.w500,
          ),
        ),
        if (_wizardStep == 0) ...[
          const SizedBox(height: 4),
          _buildQuizNameField(),
        ],
        if (_isReviewStep) ...[
          const SizedBox(height: 3),
          Text(
            'Uri: ${quizModeLabelFromValue(widget.selectedMode)}\n'
            'Paraan: ${quizWordSourceLabelFromValue(_source.name)}\n'
            'Dami: ${_reviewQuestionCount ?? 0} aytem',
            maxLines: 3,
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: AppColors.sapphire, height: 1.3),
          ),
        ],
      ],
    );
  }

  Widget _buildWizardStep(List<Map<String, Object?>> words) {
    if (_wizardStep == 0) {
      return _buildCenteredStepContent([
        _buildQuizNameField(),
        const SizedBox(height: 18),
        FilledButton(
          onPressed: () {
            if (_canContinue(words)) _goToStep(1);
          },
          child: const Text('Magpatuloy'),
        ),
      ]);
    }

    if (_wizardStep == 1) {
      return _buildCenteredStepContent([
        for (final source in QuizWordSource.values.where(
          (source) =>
              source != QuizWordSource.kabanataQuiz ||
              PilakService.instance.owns('custom_quiz_architect'),
        ))
          _SourceOption(
            source: source,
            selected: source == _source,
            onTap: () => setState(() => _source = source),
          ),
        const SizedBox(height: 18),
        FilledButton(
          onPressed: () {
            if (_canContinue(words)) _goToStep(2);
          },
          child: const Text('Magpatuloy'),
        ),
      ]);
    }

    if (_source == QuizWordSource.chooseWords && _wizardStep == 2) {
      return _buildItemCountStep(words.length, onContinue: () => _goToStep(3));
    }

    if (_source == QuizWordSource.randomWords && _wizardStep == 2) {
      return _buildItemCountStep(
        words.length,
        onContinue: () {
          if (_canContinue(words)) _goToStep(3);
        },
      );
    }

    if (_source == QuizWordSource.chooseWords && _wizardStep == 3) {
      return _buildWordSelectionStep(words);
    }

    if (_wizardStep == 2) {
      return _buildCenteredStepContent([
        if (_source == QuizWordSource.freestyle)
          _buildFreestyleEditor()
        else if (_source == QuizWordSource.kabanataQuiz)
          _buildKabanataQuiz(words)
        else
          const SizedBox.shrink(),
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => _goToStep(1),
                style: _secondaryWizardButtonStyle(),
                child: const Text('Bumalik'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton(
                onPressed: () {
                  if (_canContinue(words)) _goToStep(3);
                },
                child: const Text('Suriin'),
              ),
            ),
          ],
        ),
      ]);
    }

    return _buildCenteredStepContent([
      OutlinedButton.icon(
        onPressed: _isStarting
            ? null
            : () => _confirmWizardAction(words: words, startImmediately: false),
        style: _secondaryWizardButtonStyle(),
        icon: const Icon(Icons.bookmark_add_outlined),
        label: const Text('Itala para mamaya'),
      ),
      const SizedBox(height: 8),
      FilledButton.icon(
        onPressed: _isStarting
            ? null
            : () => _confirmWizardAction(words: words, startImmediately: true),
        icon: const Icon(Icons.play_arrow),
        label: Text(_isStarting ? 'Inihahanda...' : 'Simulan na'),
      ),
      const SizedBox(height: 8),
      OutlinedButton(
        onPressed: () =>
            _goToStep(_source == QuizWordSource.chooseWords ? 3 : 2),
        style: _secondaryWizardButtonStyle(),
        child: const Text('Bumalik sa mga aytem'),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope<void>(
      canPop: _wizardStep == 0,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && _wizardStep > 0) {
          _goToStep(_wizardStep - 1);
        }
      },
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          toolbarHeight: _wizardStep == 0
              ? 154
              : _isReviewStep
              ? 148
              : _source == QuizWordSource.chooseWords
              ? 112
              : 128,
          leading: FrostedGoldBackButton(
            onPressed: () {
              Navigator.maybePop(context);
            },
            tooltip: _wizardStep == 0
                ? 'Bumalik'
                : 'Bumalik sa nakaraang hakbang',
          ),
          titleSpacing: 8,
          title: _buildWizardAppBarTitle(),
          centerTitle: false,
          backgroundColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          surfaceTintColor: Colors.transparent,
          flexibleSpace: const FrostedAppBarBackground(wavyBottomBorder: true),
        ),
        body: AdarnaImageBackground(
          child: FutureBuilder<List<Map<String, Object?>>>(
            future: _dictionaryWords,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Center(
                  child: FrostedGoldSurface(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        'Hindi mabuksan ang mga salita sa talahuluganan: ${snapshot.error}',
                      ),
                    ),
                  ),
                );
              }
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              return Form(
                key: _formKey,
                child: PageTransitionSwitcher(
                  duration: const Duration(milliseconds: 420),
                  reverse: _wizardStep == 0,
                  layoutBuilder: (entries) =>
                      Stack(fit: StackFit.expand, children: entries),
                  transitionBuilder:
                      (child, primaryAnimation, secondaryAnimation) {
                        return SharedAxisTransition(
                          animation: primaryAnimation,
                          secondaryAnimation: secondaryAnimation,
                          transitionType: SharedAxisTransitionType.horizontal,
                          fillColor: Colors.transparent,
                          child: child,
                        );
                      },
                  child: KeyedSubtree(
                    key: ValueKey<int>(_wizardStep),
                    child: _buildWizardStep(
                      QuizBuilder.uniqueWords(snapshot.data!),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildFreestyleEditor() {
    final minimumEntries = _mode == QuizMode.multipleChoice ? 2 : 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var index = 0; index < _freestyleEntries.length; index++)
          Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Salita ${index + 1}',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                      if (_freestyleEntries.length > minimumEntries)
                        IconButton(
                          tooltip: 'Alisin ang salita',
                          onPressed: () =>
                              setState(() => _removeFreestyleEntry(index)),
                          icon: const Icon(Icons.delete_outline),
                        ),
                    ],
                  ),
                  FrostedGoldSurface(
                    child: TextFormField(
                      controller: _freestyleEntries[index].termController,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Salita o sagot',
                        filled: false,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        errorBorder: InputBorder.none,
                        focusedErrorBorder: InputBorder.none,
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 16,
                        ),
                      ),
                      validator: (value) =>
                          _source == QuizWordSource.freestyle &&
                              (value == null || value.trim().isEmpty)
                          ? 'Maglagay ng salita.'
                          : null,
                    ),
                  ),
                  const SizedBox(height: 10),
                  FrostedGoldSurface(
                    child: TextFormField(
                      controller: _freestyleEntries[index].definitionController,
                      textCapitalization: TextCapitalization.sentences,
                      minLines: 2,
                      maxLines: 4,
                      decoration: const InputDecoration(
                        labelText: 'Kahulugan o pahiwatig',
                        alignLabelWithHint: true,
                        filled: false,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        errorBorder: InputBorder.none,
                        focusedErrorBorder: InputBorder.none,
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 16,
                        ),
                      ),
                      validator: (value) =>
                          _source == QuizWordSource.freestyle &&
                              (value == null || value.trim().isEmpty)
                          ? 'Maglagay ng kahulugan o pahiwatig.'
                          : null,
                    ),
                  ),
                ],
              ),
            ),
          ),
        OutlinedButton.icon(
          onPressed: () =>
              setState(() => _freestyleEntries.add(_FreestyleEntry())),
          style: _secondaryWizardButtonStyle(),
          icon: const Icon(Icons.add),
          label: const Text('Magdagdag ng salita'),
        ),
      ],
    );
  }

  Widget _buildKabanataQuiz(List<Map<String, Object?>> words) {
    final kabanata = kabanataByNumber(_selectedKabanata)!;
    final chapterWords = _chapterQuizWords(words);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FrostedDropdownMenu<int>(
          options: [
            for (final item in kabanataList)
              FrostedDropdownOption(
                value: item.number,
                label: 'Kabanata ${item.number}',
              ),
          ],
          onSelected: (value) => setState(() => _selectedKabanata = value),
          minWidth: 260,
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
                            'Kabanata',
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(color: AppColors.sapphire),
                          ),
                          Text(
                            'Kabanata ${kabanata.number}: ${kabanata.title}',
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
        const SizedBox(height: 12),
        FrostedGoldSurface(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Text(kabanata.description),
          ),
        ),
        const SizedBox(height: 6),
        FrostedGoldSurface(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              chapterWords.isEmpty
                  ? 'Wala pang salitang nakatala sa kabanatang ito.'
                  : '${chapterWords.length} salitang kasama sa pagsusulit.',
              style: TextStyle(
                color: chapterWords.isEmpty
                    ? AppColors.crimson
                    : AppColors.sapphire,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ],
    );
  }

  List<Map<String, Object?>> _chapterQuizWords(
    List<Map<String, Object?>> words,
  ) {
    final chapterWords = QuizBuilder.wordsForKabanata(words, _selectedKabanata);
    return chapterWords.length > 20
        ? chapterWords.take(20).toList()
        : chapterWords;
  }

  Widget _buildWordSelectionStep(List<Map<String, Object?>> words) {
    final count = int.tryParse(_countController.text) ?? 0;
    final selectionIsComplete = _selectedWordIds.length == count;
    return SafeArea(
      top: false,
      child: Column(
        children: [
          Expanded(child: _buildWordPicker(words)),
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  const Color(0xFFF8F2E4).withValues(alpha: 0.08),
                  const Color(0xFFF8F2E4).withValues(alpha: 0.82),
                  const Color(0xFFF8F2E4),
                ],
                stops: const [0, 0.38, 1],
              ),
            ),
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 10),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _goToStep(1),
                    style: _secondaryWizardButtonStyle(),
                    child: const Text('Baguhin ang bilang'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: selectionIsComplete
                        ? () {
                            if (_canContinue(words)) _goToStep(3);
                          }
                        : null,
                    style: FilledButton.styleFrom(
                      foregroundColor: const Color(0xFFFFF8E7),
                      backgroundColor: const Color(0xFF101B2F),
                      disabledForegroundColor: const Color(0xFF756F64),
                      disabledBackgroundColor: const Color(0xFFD8D0C2),
                      elevation: selectionIsComplete ? 2 : 0,
                      shadowColor: selectionIsComplete
                          ? AppColors.gold.withValues(alpha: 0.3)
                          : Colors.transparent,
                      minimumSize: const Size.fromHeight(48),
                    ),
                    child: const Text('Suriin'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWordPicker(List<Map<String, Object?>> words) {
    final count = int.tryParse(_countController.text) ?? 0;
    final filteredWords = words.where((word) {
      final query = _searchQuery.trim().toLowerCase();
      if (query.isEmpty) return true;
      final term = (word['term'] as String? ?? '').toLowerCase();
      final definition = (word['definition'] as String? ?? '').toLowerCase();
      return term.contains(query) || definition.contains(query);
    }).toList();
    final targetIsValid = count > 0 && count <= words.length;
    final selectionIsComplete = _selectedWordIds.length == count;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xFFEFE4CE),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.gold.withValues(alpha: 0.9)),
            ),
            child: TextField(
              controller: _searchController,
              style: const TextStyle(
                color: AppColors.midnight,
                fontSize: 15,
                fontWeight: FontWeight.w500,
              ),
              onChanged: (value) => setState(() => _searchQuery = value),
              decoration: InputDecoration(
                labelText: 'Maghanap sa talahuluganan',
                labelStyle: const TextStyle(
                  color: AppColors.sapphire,
                  fontWeight: FontWeight.w600,
                ),
                prefixIcon: const Icon(Icons.search, color: AppColors.sapphire),
                suffixIcon: AnimatedSearchTrailingIcon(
                  controller: _searchController,
                  onSearch: () {},
                  onClear: () {
                    _searchController.clear();
                    setState(() => _searchQuery = '');
                  },
                  hideWhenEmpty: true,
                ),
                filled: true,
                fillColor: Colors.transparent,
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(vertical: 16),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: SizedBox(
            height: 28,
            child: Row(
              children: [
                Text(
                  '${_selectedWordIds.length} / $count napili',
                  style: TextStyle(
                    color: selectionIsComplete
                        ? const Color(0xFF101B2F)
                        : AppColors.sapphire,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: count > 0 ? _selectedWordIds.length / count : 0,
                      minHeight: 6,
                      backgroundColor: const Color(0xFFD8CBB2),
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        AppColors.gold,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: filteredWords.isEmpty
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(20),
                    child: FrostedGoldSurface(
                      child: Padding(
                        padding: EdgeInsets.all(12),
                        child: Text(
                          'Walang salitang tumutugma sa iyong paghahanap.',
                          style: TextStyle(
                            color: AppColors.midnight,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  itemCount: filteredWords.length,
                  itemBuilder: (context, index) {
                    final word = filteredWords[index];
                    final id = word['id'] as int;
                    final selected = _selectedWordIds.contains(id);
                    final canSelect =
                        targetIsValid &&
                        (_selectedWordIds.length < count || selected);
                    final isFull = _selectedWordIds.length >= count;
                    void toggleSelection(bool? value) {
                      setState(() {
                        if (value == true) {
                          _selectedWordIds.add(id);
                        } else {
                          _selectedWordIds.remove(id);
                        }
                      });
                    }

                    return Opacity(
                      opacity: isFull && !selected ? 0.55 : 1,
                      child: Card(
                        color: const Color(0xFFF8F2E4),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                          side: BorderSide(
                            color: selected
                                ? const Color(0xFFC84B31)
                                : const Color(0xFFD8B863),
                            width: selected ? 2 : 1,
                          ),
                        ),
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          onTap: canSelect
                              ? () => toggleSelection(!selected)
                              : null,
                          leading: Checkbox(
                            value: selected,
                            shape: const CircleBorder(),
                            side: const BorderSide(
                              color: AppColors.sapphire,
                              width: 1.5,
                            ),
                            activeColor: const Color(0xFF101B2F),
                            checkColor: AppColors.gold,
                            onChanged: canSelect ? toggleSelection : null,
                          ),
                          title: Text(
                            word['term'] as String? ?? '',
                            style: const TextStyle(
                              color: AppColors.midnight,
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          subtitle: Text(
                            word['definition'] as String? ?? '',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.sapphire,
                              fontSize: 14,
                              height: 1.3,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  void _removeFreestyleEntry(int index) {
    final entry = _freestyleEntries.removeAt(index);
    entry.dispose();
  }
}

class QuizDraftEditorScreen extends StatefulWidget {
  const QuizDraftEditorScreen({
    super.key,
    this.draftId,
    this.activityId,
    this.activityType,
    this.initialDetails,
    required this.initialName,
    required this.mode,
    required this.questions,
  }) : assert((draftId == null) != (activityId == null)),
       assert(
         activityId == null || (activityType != null && initialDetails != null),
       );

  final int? draftId;
  final int? activityId;
  final String? activityType;
  final Map<String, Object?>? initialDetails;
  final String initialName;
  final QuizMode mode;
  final List<QuizQuestion> questions;

  @override
  State<QuizDraftEditorScreen> createState() => _QuizDraftEditorScreenState();
}

class _QuizDraftEditorScreenState extends State<QuizDraftEditorScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final List<_EditableQuizQuestion> _questions;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initialName);
    _questions = widget.questions
        .map(_EditableQuizQuestion.new)
        .toList(growable: false);
  }

  @override
  void dispose() {
    _nameController.dispose();
    for (final question in _questions) {
      question.dispose();
    }
    super.dispose();
  }

  Future<void> _saveChanges() async {
    if (_isSaving || !_formKey.currentState!.validate()) return;
    if (_questions.isEmpty) {
      _showMessage('Walang tanong na maaaring itala.');
      return;
    }

    final editedQuestions = <QuizQuestion>[];
    for (final question in _questions) {
      final prompt = question.promptController.text.trim();
      final answer = question.answerController.text.trim();
      final options = question.optionControllers
          .map((option) => option.text.trim())
          .toList();
      if (widget.mode == QuizMode.multipleChoice) {
        final normalizedOptions = options
            .map((option) => option.toLowerCase())
            .toList();
        if (options.length < 2 ||
            normalizedOptions.toSet().length != options.length) {
          _showMessage(
            'Dapat may hindi bababa sa dalawang magkaibang pagpipilian bawat tanong.',
          );
          return;
        }
        if (!normalizedOptions.contains(answer.toLowerCase())) {
          _showMessage('Isama ang tamang sagot sa mga pagpipilian bago itala.');
          return;
        }
      }
      editedQuestions.add(
        QuizQuestion(prompt: prompt, answer: answer, options: options),
      );
    }

    setState(() => _isSaving = true);
    try {
      final encodedQuestions = jsonEncode(
        editedQuestions.map((question) => question.toJson()).toList(),
      );
      late final int updated;
      if (widget.activityId != null) {
        updated = await DatabaseHelper.instance.updateQuizActivity(
          id: widget.activityId!,
          type: widget.activityType!,
          newType: _nameController.text.trim(),
          details: jsonEncode({
            ...widget.initialDetails!,
            'questions': jsonDecode(encodedQuestions),
          }),
        );
      } else {
        updated = await DatabaseHelper.instance.updateQuizDraft(
          id: widget.draftId!,
          name: _nameController.text.trim(),
          questions: encodedQuestions,
        );
      }
      if (updated == 0) {
        throw StateError('Hindi na makita ang nakaimbak na pagsusulit.');
      }
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        _showMessage('Hindi maisulat ang mga pagbabago: $error');
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: const Text('Palitan ang pagsusulit'),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        flexibleSpace: const FrostedAppBarBackground(wavyBottomBorder: true),
      ),
      body: AdarnaImageBackground(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            children: [
              FrostedGoldSurface(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: TextFormField(
                    controller: _nameController,
                    decoration: const InputDecoration(
                      labelText: 'Pangalan ng pagsusulit',
                    ),
                    validator: (value) => value?.trim().isNotEmpty == true
                        ? null
                        : 'Maglagay ng pangalan para sa pagsusulit.',
                  ),
                ),
              ),
              const SizedBox(height: 12),
              for (var index = 0; index < _questions.length; index++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: FrostedGoldSurface(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Tanong ${index + 1}',
                            style: const TextStyle(
                              color: AppColors.sapphire,
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 10),
                          TextFormField(
                            controller: _questions[index].promptController,
                            minLines: 1,
                            maxLines: 3,
                            decoration: const InputDecoration(
                              labelText: 'Tanong o pahiwatig',
                              border: OutlineInputBorder(),
                            ),
                            validator: (value) =>
                                value?.trim().isNotEmpty == true
                                ? null
                                : 'Hindi maaaring walang tanong.',
                          ),
                          const SizedBox(height: 10),
                          TextFormField(
                            controller: _questions[index].answerController,
                            minLines: 1,
                            maxLines: 2,
                            decoration: const InputDecoration(
                              labelText: 'Tamang sagot',
                              border: OutlineInputBorder(),
                            ),
                            validator: (value) =>
                                value?.trim().isNotEmpty == true
                                ? null
                                : 'Hindi maaaring walang sagot.',
                          ),
                          if (widget.mode == QuizMode.multipleChoice) ...[
                            const SizedBox(height: 14),
                            const Text(
                              'Mga pagpipilian',
                              style: TextStyle(
                                color: AppColors.sapphire,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            for (
                              var optionIndex = 0;
                              optionIndex <
                                  _questions[index].optionControllers.length;
                              optionIndex++
                            ) ...[
                              const SizedBox(height: 8),
                              TextFormField(
                                controller: _questions[index]
                                    .optionControllers[optionIndex],
                                decoration: InputDecoration(
                                  labelText: 'Pagpipilian ${optionIndex + 1}',
                                  border: const OutlineInputBorder(),
                                ),
                                validator: (value) =>
                                    value?.trim().isNotEmpty == true
                                    ? null
                                    : 'Hindi maaaring walang pagpipilian.',
                              ),
                            ],
                            const SizedBox(height: 6),
                            const Text(
                              'Tiyaking kasama sa mga pagpipilian ang tamang sagot.',
                              style: TextStyle(
                                color: AppColors.mutedText,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              if (_questions.isEmpty)
                const FrostedGoldSurface(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('Walang tanong sa nakaimbak na pagsusulit.'),
                  ),
                ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton.icon(
            onPressed: _isSaving ? null : _saveChanges,
            icon: const Icon(Icons.save_outlined),
            label: Text(_isSaving ? 'Itinatala...' : 'Itala ang mga pagbabago'),
          ),
        ),
      ),
    );
  }
}

class QuizPlayScreen extends StatefulWidget {
  const QuizPlayScreen({
    super.key,
    required this.name,
    required this.mode,
    required this.source,
    required this.questions,
    this.kabanataNumber,
    this.onSaveResult,
  });

  final String name;
  final QuizMode mode;
  final QuizWordSource source;
  final List<QuizQuestion> questions;
  final int? kabanataNumber;
  final Future<void> Function(int score, int maxScore, String details)?
  onSaveResult;

  @override
  State<QuizPlayScreen> createState() => _QuizPlayScreenState();
}

class _QuizPlayScreenState extends State<QuizPlayScreen>
    with SingleTickerProviderStateMixin {
  final _answerController = TextEditingController();
  final List<bool?> _results = [];
  final Map<int, bool> _flashcardOutcomes = {};
  late final List<int> _flashcardDeck;
  late final AnimationController _flipController;
  int _questionIndex = 0;
  String? _selectedOption;
  bool _submitted = false;
  bool _revealed = false;
  bool _flashcardActionsVisible = false;
  bool _savingResult = false;
  bool _completed = false;
  Object? _saveError;
  int _earnedPilak = 0;
  bool _earnedHeart = false;
  String? _currentImagePath;

  QuizQuestion get _question => widget.mode == QuizMode.flashcards
      ? widget.questions[_flashcardDeck.first]
      : widget.questions[_questionIndex];
  int get _score => widget.mode == QuizMode.flashcards
      ? _flashcardOutcomes.values.where((known) => known).length
      : _results.where((result) => result == true).length;

  @override
  void initState() {
    super.initState();
    _flashcardDeck = List.generate(widget.questions.length, (index) => index);
    _flipController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
    if (widget.mode == QuizMode.flashcards) _loadCurrentImage();
  }

  @override
  void dispose() {
    _answerController.dispose();
    _flipController.dispose();
    super.dispose();
  }

  Future<void> _loadCurrentImage() async {
    if (_flashcardDeck.isEmpty) return;
    final currentIndex = _flashcardDeck.first;
    final question = widget.questions[currentIndex];
    final knownImage = question.imagePath;
    if (knownImage != null && knownImage.isNotEmpty) {
      if (mounted) setState(() => _currentImagePath = knownImage);
      return;
    }
    final words = await DatabaseHelper.instance.getWords();
    final match = words.where(
      (word) =>
          (word['term'] as String? ?? '').toLowerCase() ==
          question.prompt.toLowerCase(),
    );
    if (!mounted ||
        _flashcardDeck.isEmpty ||
        _flashcardDeck.first != currentIndex) {
      return;
    }
    setState(
      () => _currentImagePath = match.isEmpty
          ? null
          : match.first['image_path'] as String?,
    );
  }

  void _submitAnswer() {
    if (_submitted) return;
    final response = widget.mode == QuizMode.multipleChoice
        ? _selectedOption
        : _answerController.text.trim();
    if (response == null || response.isEmpty) return;

    final correct = QuizBuilder.answerMatches(response, _question.answer);
    setState(() {
      _submitted = true;
      _results.add(correct);
    });
  }

  Future<void> _nextQuestion() async {
    if (!_submitted || _savingResult) return;
    if (_questionIndex == widget.questions.length - 1) {
      await _saveResult();
      return;
    }
    setState(() {
      _questionIndex++;
      _selectedOption = null;
      _answerController.clear();
      _submitted = false;
      _revealed = false;
    });
  }

  Future<void> _markFlashcard(bool known) async {
    if (_savingResult || _flashcardDeck.isEmpty) return;
    final currentIndex = _flashcardDeck.first;
    _flashcardOutcomes[currentIndex] = known;
    _flashcardDeck.removeAt(0);
    if (!known) _flashcardDeck.add(currentIndex);
    setState(() {
      _revealed = false;
      _flashcardActionsVisible = false;
      _currentImagePath = null;
    });
    await _flipController.reverse();
    if (_flashcardDeck.isEmpty) {
      await _saveResult();
      return;
    }
    await _loadCurrentImage();
  }

  void _toggleFlashcard() {
    if (_savingResult || _flipController.isAnimating) return;
    final shouldReveal = !_revealed;
    setState(() {
      _revealed = shouldReveal;
      if (shouldReveal) _flashcardActionsVisible = true;
    });
    if (shouldReveal) {
      _flipController.forward();
    } else {
      _flipController.reverse();
    }
  }

  Future<void> _saveResult() async {
    if (_savingResult || _completed) return;
    setState(() {
      _savingResult = true;
      _saveError = null;
    });
    final answers = [
      for (var index = 0; index < widget.questions.length; index++)
        {
          'prompt': widget.questions[index].prompt,
          'answer': widget.questions[index].answer,
          'options': widget.questions[index].options,
          'correct': widget.mode == QuizMode.flashcards
              ? _flashcardOutcomes[index] ?? false
              : _results[index],
        },
    ];
    try {
      final details = jsonEncode({
        'quizMode': widget.mode.name,
        'wordSource': widget.source.name,
        if (widget.kabanataNumber != null) 'kabanata': widget.kabanataNumber,
        'questions': answers,
      });
      final saveResult = widget.onSaveResult;
      if (saveResult == null) {
        final reward = await PilakService.instance.completeQuiz(
          activityType: widget.name,
          score: _score,
          maxScore: widget.questions.length,
          details: details,
        );
        _earnedPilak = reward.pilak;
        _earnedHeart = reward.earnedHeart;
      } else {
        await saveResult(_score, widget.questions.length, details);
      }
      if (mounted) setState(() => _completed = true);
    } catch (error) {
      if (mounted) setState(() => _saveError = error);
    } finally {
      if (mounted) setState(() => _savingResult = false);
    }
  }

  void _retakeQuiz() {
    _answerController.clear();
    _flashcardDeck
      ..clear()
      ..addAll(List.generate(widget.questions.length, (index) => index));
    _flashcardOutcomes.clear();
    _flipController.reset();
    setState(() {
      _results.clear();
      _questionIndex = 0;
      _selectedOption = null;
      _submitted = false;
      _revealed = false;
      _flashcardActionsVisible = false;
      _completed = false;
      _saveError = null;
      _earnedHeart = false;
      _currentImagePath = null;
    });
    if (widget.mode == QuizMode.flashcards) _loadCurrentImage();
  }

  @override
  Widget build(BuildContext context) {
    if (_completed) return _buildCompletion();
    return AdarnaImageBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: Text(quizModeLabelFromValue(widget.name)),
          actions: [
            Center(
              child: Padding(
                padding: const EdgeInsets.only(right: 16),
                child: Text(
                  widget.mode == QuizMode.flashcards
                      ? '${_flashcardDeck.length}/${widget.questions.length}'
                      : '${_questionIndex + 1}/${widget.questions.length}',
                ),
              ),
            ),
          ],
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              LinearProgressIndicator(
                value: widget.mode == QuizMode.flashcards
                    ? _flashcardOutcomes.values.where((known) => known).length /
                          widget.questions.length
                    : (_questionIndex + 1) / widget.questions.length,
                color: AppColors.crimson,
              ),
              const SizedBox(height: 24),
              if (widget.mode == QuizMode.flashcards)
                _buildFlashcardCard()
              else ...[
                FrostedGoldSurface(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(
                      'Anong salita ang tumutugma sa kahulugang ito?',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: AppColors.sapphire,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Card(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(
                      color: AppColors.gold.withValues(alpha: 0.9),
                      width: 1.5,
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Text(
                      _question.prompt,
                      style: const TextStyle(fontSize: 20, height: 1.4),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              if (widget.mode == QuizMode.multipleChoice)
                ..._question.options.map(_buildOption)
              else if (widget.mode == QuizMode.identification)
                TextField(
                  controller: _answerController,
                  enabled: !_submitted,
                  textCapitalization: TextCapitalization.words,
                  onSubmitted: (_) => _submitAnswer(),
                  decoration: const InputDecoration(
                    labelText: 'I-type ang iyong sagot',
                    border: OutlineInputBorder(),
                  ),
                )
              else if (widget.mode != QuizMode.flashcards)
                Text(
                  'Pindutin ang “Ipakita ang sagot” kapag handa ka na.',
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
              if (_submitted && widget.mode != QuizMode.flashcards)
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.parchment.withValues(alpha: 0.96),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.gold, width: 1.5),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          _results.last == true
                              ? Icons.check_circle_rounded
                              : Icons.info_outline_rounded,
                          color: _results.last == true
                              ? AppColors.success
                              : const Color(0xFF9B1C1C),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            _results.last == true
                                ? 'Tama!'
                                : 'Sagot: ${_question.answer}',
                            style: TextStyle(
                              color: _results.last == true
                                  ? AppColors.success
                                  : const Color(0xFF7F1D1D),
                              fontSize: 16,
                              height: 1.3,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              if (_saveError != null)
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Text(
                    'Hindi naitala ang iyong pagsusulit: $_saveError',
                    style: const TextStyle(color: AppColors.crimson),
                  ),
                ),
              const SizedBox(height: 24),
              if (widget.mode == QuizMode.flashcards)
                AnimatedOpacity(
                  opacity: _flashcardActionsVisible ? 1 : 0,
                  duration: const Duration(milliseconds: 220),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _flashcardActionsVisible && !_savingResult
                              ? () => _markFlashcard(false)
                              : null,
                          child: const Text('Balikan Mamaya'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton(
                          onPressed: _flashcardActionsVisible && !_savingResult
                              ? () => _markFlashcard(true)
                              : null,
                          child: const Text('Alam ko na'),
                        ),
                      ),
                    ],
                  ),
                )
              else if (!_submitted)
                FilledButton(
                  onPressed:
                      widget.mode == QuizMode.multipleChoice &&
                          _selectedOption == null
                      ? null
                      : _submitAnswer,
                  child: const Text('Suriin ang sagot'),
                )
              else
                FilledButton(
                  onPressed: _savingResult ? null : _nextQuestion,
                  child: _savingResult
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(
                          _questionIndex == widget.questions.length - 1
                              ? 'Tapusin ang pagsusulit'
                              : 'Susunod na tanong',
                        ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOption(String option) {
    final isCorrectAnswer =
        _submitted && QuizBuilder.answerMatches(option, _question.answer);
    final isIncorrectSelection =
        _submitted && option == _selectedOption && !isCorrectAnswer;
    final color = isCorrectAnswer
        ? Colors.green.shade100
        : isIncorrectSelection
        ? AppColors.crimson.withValues(alpha: 0.14)
        : null;
    return Card(
      color: color,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: AppColors.gold.withValues(alpha: 0.9),
          width: option == _selectedOption ? 2 : 1.5,
        ),
      ),
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Icon(
          option == _selectedOption
              ? Icons.radio_button_checked
              : Icons.radio_button_unchecked,
          color: option == _selectedOption
              ? AppColors.crimson
              : AppColors.sapphire,
        ),
        title: Text(option),
        onTap: _submitted
            ? null
            : () => setState(() => _selectedOption = option),
      ),
    );
  }

  Widget _buildFlashcardCard() {
    final front = Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: AppColors.gold, width: 1.5),
      ),
      child: Column(
        children: [
          Expanded(
            child: _currentImagePath == null || _currentImagePath!.isEmpty
                ? Container(
                    color: AppColors.baconBeige,
                    alignment: Alignment.center,
                    child: const Icon(
                      Icons.image_not_supported_outlined,
                      size: 72,
                      color: AppColors.sapphire,
                    ),
                  )
                : LocalOrAssetImage(
                    path: _currentImagePath!,
                    fit: BoxFit.cover,
                    errorBuilder: (_) => Container(
                      color: AppColors.baconBeige,
                      alignment: Alignment.center,
                      child: const Icon(
                        Icons.image_not_supported_outlined,
                        size: 72,
                        color: AppColors.sapphire,
                      ),
                    ),
                  ),
          ),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
            color: AppColors.parchment,
            child: Text(
              _question.prompt,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.midnight,
                fontSize: 25,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
    final back = Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: AppColors.gold, width: 1.5),
      ),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(24),
        color: AppColors.parchment,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              _question.prompt,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.midnight,
                fontSize: 27,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 18),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.baconBeige.withValues(alpha: 0.86),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: AppColors.gold.withValues(alpha: 0.75),
                ),
              ),
              child: Text(
                _question.answer,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.sapphire,
                  fontSize: 19,
                  height: 1.45,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );

    return Semantics(
      button: true,
      label: _revealed
          ? 'Kahulugan ng ${_question.prompt}'
          : 'Pindutin upang ipakita ang kahulugan',
      child: GestureDetector(
        onTap: _toggleFlashcard,
        child: SizedBox(
          height: 390,
          child: AnimatedBuilder(
            animation: _flipController,
            builder: (context, _) {
              final angle = _flipController.value * math.pi;
              final showBack = _flipController.value >= 0.5;
              return Transform(
                alignment: Alignment.center,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, 0.001)
                  ..rotateY(angle),
                child: showBack
                    ? Transform(
                        alignment: Alignment.center,
                        transform: Matrix4.rotationY(math.pi),
                        child: back,
                      )
                    : front,
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildCompletion() {
    return AdarnaImageBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(title: const Text('Tapos na ang Pagsusulit')),
        body: Center(
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: SizedBox(
                      width: double.infinity,
                      child: FrostedGoldSurface(
                        borderRadius: BorderRadius.circular(22),
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.emoji_events,
                                color: AppColors.gold,
                                size: 64,
                              ),
                              const SizedBox(height: 10),
                              Text(
                                '$_score / ${widget.questions.length}',
                                style: const TextStyle(
                                  fontSize: 30,
                                  height: 1.15,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.midnight,
                                ),
                              ),
                              const SizedBox(height: 10),
                              const Text(
                                'Naitala ang resulta ng pagsusulit sa Kasaysayan ng mga Gawain. Hiwalay na itinatala ang bawat pagsubok.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: AppColors.sapphire,
                                  fontSize: 15,
                                  height: 1.4,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (widget.onSaveResult == null) ...[
                    const SizedBox(height: 16),
                    TweenAnimationBuilder<double>(
                      tween: Tween<double>(begin: 0.88, end: 1),
                      duration: const Duration(milliseconds: 520),
                      curve: Curves.easeOutBack,
                      builder: (context, scale, child) =>
                          Transform.scale(scale: scale, child: child),
                      child: FrostedGoldSurface(
                        borderRadius: BorderRadius.circular(22),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const PilakIcon(size: 28),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      '+$_earnedPilak Pilak',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium
                                          ?.copyWith(
                                            color: AppColors.midnight,
                                            fontWeight: FontWeight.bold,
                                          ),
                                    ),
                                  ),
                                ],
                              ),
                              if (_earnedHeart) ...[
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    const Icon(
                                      Icons.flutter_dash,
                                      color: AppColors.sapphire,
                                      size: 26,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        '+1 puso ng Adarna',
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleSmall
                                            ?.copyWith(
                                              color: AppColors.midnight,
                                              fontWeight: FontWeight.bold,
                                            ),
                                      ),
                                    ),
                                    const Icon(
                                      Icons.favorite,
                                      color: AppColors.crimson,
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.sapphire,
                      backgroundColor: AppColors.baconBeige,
                      side: const BorderSide(color: AppColors.gold, width: 1.5),
                    ),
                    onPressed: _retakeQuiz,
                    icon: const Icon(Icons.replay),
                    label: const Text('Ulitin ang pagsusulit'),
                  ),
                  const SizedBox(height: 8),
                  FilledButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('Tapos na'),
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

class _SourceOption extends StatelessWidget {
  const _SourceOption({
    required this.source,
    required this.selected,
    required this.onTap,
  });

  final QuizWordSource source;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (title, subtitle, icon) = switch (source) {
      QuizWordSource.freestyle => (
        'Sariling Gawa',
        'Ilagay ang sarili mong mga salita at kahulugan.',
        Icons.edit_note,
      ),
      QuizWordSource.chooseWords => (
        'Pumili ng mga Salita',
        'Pumili ng mga salita sa talahuluganan at hanapin ang mga ito.',
        Icons.checklist,
      ),
      QuizWordSource.randomWords => (
        'Pagpili nang Sapalaran',
        'Bumuo ng pagsusulit mula sa mga salitang pinili nang sapalaran.',
        Icons.shuffle,
      ),
      QuizWordSource.kabanataQuiz => (
        'Pagsusulit sa Kabanata',
        'Sagutan ang lahat ng salita mula sa napiling kabanata.',
        Icons.auto_stories_outlined,
      ),
    };
    final baseCardColor =
        Theme.of(context).cardTheme.color ?? AppColors.baconBeige;
    return Card(
      color: selected
          ? Color.alphaBlend(
              AppColors.sapphire.withValues(alpha: 0.08),
              baseCardColor,
            )
          : null,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: AppColors.gold.withValues(alpha: selected ? 1 : 0.65),
          width: selected ? 2 : 1,
        ),
      ),
      margin: const EdgeInsets.only(bottom: 6),
      child: ListTile(
        leading: Icon(icon, color: AppColors.sapphire),
        title: Text(title),
        subtitle: Text(subtitle),
        trailing: Icon(
          selected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
          color: selected ? AppColors.crimson : AppColors.sapphire,
        ),
        onTap: onTap,
      ),
    );
  }
}

class _EditableQuizQuestion {
  _EditableQuizQuestion(QuizQuestion question)
    : promptController = TextEditingController(text: question.prompt),
      answerController = TextEditingController(text: question.answer),
      optionControllers = question.options
          .map((option) => TextEditingController(text: option))
          .toList();

  final TextEditingController promptController;
  final TextEditingController answerController;
  final List<TextEditingController> optionControllers;

  void dispose() {
    promptController.dispose();
    answerController.dispose();
    for (final option in optionControllers) {
      option.dispose();
    }
  }
}

class _FreestyleEntry {
  final TextEditingController termController = TextEditingController();
  final TextEditingController definitionController = TextEditingController();

  void dispose() {
    termController.dispose();
    definitionController.dispose();
  }
}

QuizMode _parseMode(String mode) => switch (mode) {
  'Multiple Choice' => QuizMode.multipleChoice,
  'Identification' => QuizMode.identification,
  'Flashcards' || 'Cards' => QuizMode.flashcards,
  _ => throw ArgumentError.value(
    mode,
    'mode',
    'Hindi kilalang paraan ng pagsusulit.',
  ),
};
