import 'package:flutter/material.dart';

import '../../app/themes/app_colors.dart';
import '../../data/database_helper.dart';
import '../../services/app_feedback.dart';
import '../../widgets/adarna_image_background.dart';
import '../../widgets/frosted_glass.dart';
import 'quiz_builder.dart';
import 'quiz_screens.dart';

class ChooseModeDialog extends StatelessWidget {
  const ChooseModeDialog({super.key, this.onCompleted});

  final ValueChanged<bool>? onCompleted;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      child: FrostedGoldSurface(
        borderRadius: BorderRadius.circular(28),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  'Bagong Gawain',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              const SizedBox(height: 8),
              _modeButton(context, 'Multiple Choice', Icons.list_alt),
              _modeButton(context, 'Identification', Icons.text_fields),
              _modeButton(context, 'Flashcards', Icons.style),
            ],
          ),
        ),
      ),
    );
  }

  Widget _modeButton(BuildContext context, String mode, IconData icon) {
    return ListTile(
      leading: Icon(icon, color: AppColors.sapphire),
      title: Text(quizModeLabelFromValue(mode)),
      onTap: () {
        Navigator.push<QuizSetupOutcome>(
          context,
          MaterialPageRoute<QuizSetupOutcome>(
            builder: (context) => QuizSetupScreen(selectedMode: mode),
          ),
        ).then((outcome) {
          if (!context.mounted) return;
          Navigator.pop(context);
          if (outcome != null) {
            onCompleted?.call(outcome == QuizSetupOutcome.completed);
          }
        });
      },
    );
  }
}

class ActivityInputsScreen extends StatefulWidget {
  const ActivityInputsScreen({
    super.key,
    required this.selectedMode,
    this.activity,
  });

  final String selectedMode;
  final Map<String, Object?>? activity;

  @override
  State<ActivityInputsScreen> createState() => _ActivityInputsScreenState();
}

class _ActivityInputsScreenState extends State<ActivityInputsScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _typeController;
  late final TextEditingController _scoreController;
  late final TextEditingController _maxScoreController;
  late final TextEditingController _detailsController;
  bool _isSaving = false;

  String get _activityType {
    final initialType =
        widget.activity?['type'] as String? ?? widget.selectedMode;
    final enteredType = _typeController.text.trim();
    return enteredType == quizModeLabelFromValue(initialType)
        ? initialType
        : enteredType;
  }

  @override
  void initState() {
    super.initState();
    final activity = widget.activity;
    _typeController = TextEditingController(
      text: quizModeLabelFromValue(
        activity?['type'] as String? ?? widget.selectedMode,
      ),
    );
    _scoreController = TextEditingController(
      text: '${activity?['score'] as int? ?? 0}',
    );
    _maxScoreController = TextEditingController(
      text: '${activity?['max_score'] as int? ?? 100}',
    );
    _detailsController = TextEditingController(
      text: activity?['details'] as String? ?? '',
    );
  }

  @override
  void dispose() {
    _typeController.dispose();
    _scoreController.dispose();
    _maxScoreController.dispose();
    _detailsController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate() || _isSaving) return;
    setState(() => _isSaving = true);
    final score = int.parse(_scoreController.text.trim());
    final maxScore = int.parse(_maxScoreController.text.trim());
    final activityId = widget.activity?['id'] as int?;
    try {
      if (activityId == null) {
        await DatabaseHelper.instance.insertActivity(
          type: _activityType,
          score: score,
          maxScore: maxScore,
          details: _detailsController.text,
        );
      } else {
        await DatabaseHelper.instance.updateActivity(
          id: activityId,
          type: _activityType,
          score: score,
          maxScore: maxScore,
          details: _detailsController.text,
          date: DateTime.tryParse(widget.activity?['date'] as String? ?? ''),
        );
      }
      final previousDetails = widget.activity?['details'];
      final isQuiz =
          previousDetails is String && previousDetails.contains('"quizMode"');
      AppFeedback.show(
        activityId == null
            ? 'Nalikha ang gawain.'
            : isQuiz
            ? 'Nabago ang pagsusulit.'
            : 'Nabago ang gawain.',
      );
      AppFeedback.showBadges(
        DatabaseHelper.instance.takeNewlyUnlockedRewards(),
      );
      if (mounted) Navigator.pop(context, true);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.activity != null;
    return AdarnaImageBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: Text(
            isEditing
                ? 'Baguhin ang Gawain'
                : quizModeLabelFromValue(widget.selectedMode),
          ),
        ),
        body: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              TextFormField(
                controller: _typeController,
                decoration: const InputDecoration(
                  labelText: 'Pangalan ng gawain',
                  border: OutlineInputBorder(),
                ),
                textCapitalization: TextCapitalization.sentences,
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Maglagay ng pangalan ng gawain.'
                    : null,
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _scoreController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Iskor',
                        border: OutlineInputBorder(),
                      ),
                      validator: (value) {
                        final score = int.tryParse(value ?? '');
                        if (score == null || score < 0) {
                          return 'Maglagay ng wastong iskor.';
                        }
                        final max = int.tryParse(_maxScoreController.text);
                        if (max != null && score > max) {
                          return 'Hindi maaaring lumampas ang iskor sa pinakamataas na puntos.';
                        }
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _maxScoreController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Pinakamataas na iskor',
                        border: OutlineInputBorder(),
                      ),
                      validator: (value) {
                        final max = int.tryParse(value ?? '');
                        if (max == null || max <= 0) {
                          return 'Maglagay ng pinakamataas na iskor na higit sa sero.';
                        }
                        final score = int.tryParse(_scoreController.text);
                        if (score != null && score > max) {
                          return 'Dapat katumbas o mas mataas ang pinakamataas na iskor sa iskor.';
                        }
                        return null;
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _detailsController,
                minLines: 4,
                maxLines: 8,
                decoration: const InputDecoration(
                  labelText: 'Mga tala o tanong tungkol sa gawain',
                  alignLabelWithHint: true,
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 28),
              FilledButton(
                onPressed: _isSaving ? null : _save,
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                child: _isSaving
                    ? const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(
                        isEditing
                            ? 'Ilagay ang mga Pagbabago'
                            : 'Itala ang Gawain',
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
