import 'dart:async';

import 'package:animations/animations.dart';
import 'package:flutter/material.dart';

import '../../app/themes/app_colors.dart';
import '../../data/database_helper.dart';
import '../../services/app_feedback.dart';
import '../../widgets/kabanata_card_border_painter.dart';
import '../../widgets/local_or_asset_image.dart';
import '../../widgets/press_scale.dart';
import 'word_detail_screen.dart';

class WordCard extends StatefulWidget {
  const WordCard({
    super.key,
    required this.word,
    required this.onTap,
    this.onClosed,
  });

  final Map<String, Object?> word;
  final Future<void> Function(VoidCallback openContainer) onTap;
  final VoidCallback? onClosed;

  @override
  State<WordCard> createState() => _WordCardState();
}

class _WordCardState extends State<WordCard> {
  late bool _isSaved;
  bool _isUpdatingSave = false;
  bool _isOpeningWord = false;

  @override
  void initState() {
    super.initState();
    _isSaved = (widget.word['is_saved'] as int? ?? 0) == 1;
  }

  @override
  void didUpdateWidget(covariant WordCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.word['is_saved'] != widget.word['is_saved']) {
      _isSaved = (widget.word['is_saved'] as int? ?? 0) == 1;
    }
  }

  Future<void> _toggleSaved() async {
    if (_isUpdatingSave) return;
    final previousValue = _isSaved;
    final nextValue = !previousValue;
    setState(() {
      _isUpdatingSave = true;
      _isSaved = nextValue;
    });
    try {
      await DatabaseHelper.instance.setWordSaved(
        widget.word['id'] as int,
        nextValue,
      );
      if (mounted) {
        AppFeedback.show(
          nextValue
              ? 'Naitala ang "${widget.word['term']}".'
              : 'Inalis ang "${widget.word['term']}" sa mga nakaimbak na salita.',
        );
      }
    } catch (error) {
      if (mounted) {
        setState(() => _isSaved = previousValue);
        AppFeedback.show('Hindi mabago ang tala ng salita: $error');
      }
    } finally {
      if (mounted) setState(() => _isUpdatingSave = false);
    }
  }

  Future<void> _openWord(VoidCallback openContainer) async {
    if (_isOpeningWord) return;
    _isOpeningWord = true;
    try {
      await widget.onTap(openContainer);
    } finally {
      _isOpeningWord = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final imagePath = widget.word['image_path'] as String?;
    return OpenContainer<void>(
      tappable: false,
      transitionDuration: const Duration(milliseconds: 380),
      transitionType: ContainerTransitionType.fade,
      closedColor: Colors.transparent,
      openColor: Colors.transparent,
      closedElevation: 0,
      openElevation: 0,
      onClosed: (_) => widget.onClosed?.call(),
      openBuilder: (context, closeContainer) =>
          WordDetailScreen(word: widget.word),
      closedBuilder: (context, openContainer) => PressScale(
        child: Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: CustomPaint(
            foregroundPainter: KabanataCardBorderPainter(),
            child: Card(
              margin: EdgeInsets.zero,
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => unawaited(_openWord(openContainer)),
                child: SizedBox(
                  height: 128,
                  child: Row(
                    children: [
                      SizedBox(
                        width: 116,
                        height: double.infinity,
                        child: imagePath == null || imagePath.isEmpty
                            ? _imageFallback()
                            : LocalOrAssetImage(
                                path: imagePath,
                                fit: BoxFit.cover,
                                cacheWidth:
                                    (116 *
                                            MediaQuery.devicePixelRatioOf(
                                              context,
                                            ))
                                        .round(),
                                errorBuilder: (_) => _imageFallback(),
                              ),
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.word['term'] as String? ?? '',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: AppColors.sapphire,
                                  fontSize: 17,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Expanded(
                                child: Text(
                                  widget.word['definition'] as String? ?? '',
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: AppColors.mutedText,
                                  ),
                                ),
                              ),
                              Text(
                                'Pindutin upang makita ang buong kahulugan',
                                style: TextStyle(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .secondary,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: _isSaved
                            ? 'Alisin sa mga nakaimbak'
                            : 'Itala ang salita',
                        onPressed: _isUpdatingSave ? null : _toggleSaved,
                        icon: AnimatedSavedWordIcon(isSaved: _isSaved),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _imageFallback() => Container(
    color: Colors.grey.shade200,
    child: const Center(
      child: Icon(
        Icons.image_not_supported_outlined,
        size: 36,
        color: Colors.grey,
      ),
    ),
  );
}

class AnimatedSavedWordIcon extends StatelessWidget {
  const AnimatedSavedWordIcon({super.key, required this.isSaved});

  final bool isSaved;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 220),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.75, end: 1).animate(animation),
          child: child,
        ),
      ),
      child: Icon(
        isSaved ? Icons.bookmark : Icons.bookmark_border,
        key: ValueKey<bool>(isSaved),
        color: isSaved ? AppColors.crimson : null,
      ),
    );
  }
}
