import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../../app/themes/app_colors.dart';
import '../../data/database_helper.dart';
import '../pilak/pilak_service.dart';
import '../../services/app_feedback.dart';
import '../../services/speech_service.dart';
import '../../widgets/adarna_image_background.dart';
import '../../widgets/local_or_asset_image.dart';
import '../../widgets/kabanata_card_border_painter.dart';
import 'word_card.dart';

class WordDetailScreen extends StatefulWidget {
  const WordDetailScreen({super.key, required this.word});

  final Map<String, Object?> word;

  static PageRoute<void> routeFor(Map<String, Object?> word) {
    return PageRouteBuilder<void>(
      transitionDuration: const Duration(milliseconds: 420),
      reverseTransitionDuration: const Duration(milliseconds: 300),
      pageBuilder: (context, animation, secondaryAnimation) =>
          WordDetailScreen(word: word),
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        final scale = Tween<double>(begin: 0.84, end: 1).animate(
          CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutBack,
            reverseCurve: Curves.easeInCubic,
          ),
        );
        return FadeTransition(
          opacity: animation,
          child: ScaleTransition(scale: scale, child: child),
        );
      },
    );
  }

  @override
  State<WordDetailScreen> createState() => _WordDetailScreenState();
}

class _WordDetailScreenState extends State<WordDetailScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _flipController;
  late bool _isSaved;
  final Stopwatch _readingClock = Stopwatch();
  Timer? _readingTimer;
  int _reportedReadingMinutes = 0;
  bool _readingTrackingFailed = false;
  bool _isUpdatingSave = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _isSaved = (widget.word['is_saved'] as int? ?? 0) == 1;
    _flipController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 560),
    );
    _startReadingTracking();
    _recordWordDiscovery();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stopReadingTracking();
    _flipController.dispose();
    super.dispose();
  }

  String get _wordTerm => widget.word['term'] as String? ?? '';

  void _startReadingTracking() {
    _readingClock.start();
    _readingTimer ??= Timer.periodic(
      const Duration(seconds: 15),
      (_) => _recordElapsedReading(),
    );
  }

  void _stopReadingTracking() {
    _readingClock.stop();
    _readingTimer?.cancel();
    _readingTimer = null;
    _recordElapsedReading();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _startReadingTracking();
    } else {
      _stopReadingTracking();
    }
  }

  void _recordElapsedReading() {
    if (_readingTrackingFailed) return;
    final elapsedMinutes = _readingClock.elapsed.inMinutes;
    final minutesToRecord = elapsedMinutes - _reportedReadingMinutes;
    if (minutesToRecord <= 0) return;
    _reportedReadingMinutes = elapsedMinutes;
    unawaited(_saveReadingMinutes(minutesToRecord));
  }

  Future<void> _saveReadingMinutes(int minutes) async {
    try {
      await PilakService.instance.rewardActiveReading(minutes);
    } catch (error) {
      _readingTrackingFailed = true;
      _readingTimer?.cancel();
      _readingTimer = null;
      AppFeedback.show('Hindi maitala ang oras ng pagbabasa: $error');
    }
  }

  Future<void> _recordWordDiscovery() async {
    try {
      final isNew = await DatabaseHelper.instance.recordWordDiscovery(
        _wordTerm,
      );
      if (isNew && mounted) {
        AppFeedback.showBadges(
          DatabaseHelper.instance.takeNewlyUnlockedRewards(),
        );
      }
    } catch (error) {
      if (mounted) {
        AppFeedback.show('Hindi maitala ang natuklasang salita: $error');
      }
    }
  }

  String _metadataValue(String key) {
    final value = widget.word[key];
    return value is String ? value.trim() : '';
  }

  void _flipCard() {
    if (_flipController.value < 0.5) {
      _flipController.forward();
    } else {
      _flipController.reverse();
    }
  }

  Future<void> _toggleSaved() async {
    if (_isUpdatingSave) return;
    setState(() => _isUpdatingSave = true);
    final nextValue = !_isSaved;
    try {
      await DatabaseHelper.instance.setWordSaved(
        widget.word['id'] as int,
        nextValue,
      );
      if (mounted) {
        setState(() => _isSaved = nextValue);
        AppFeedback.show(
          nextValue
              ? 'Naitala ang "$_wordTerm".'
              : 'Inalis ang "$_wordTerm" sa mga nakaimbak na salita.',
        );
        AppFeedback.showBadges(
          DatabaseHelper.instance.takeNewlyUnlockedRewards(),
        );
      }
    } catch (error) {
      if (mounted) AppFeedback.show('Hindi mabago ang tala ng salita: $error');
    } finally {
      if (mounted) setState(() => _isUpdatingSave = false);
    }
  }

  Future<void> _shareWord() async {
    try {
      final result = await SharePlus.instance.share(
        ShareParams(
          subject: _wordTerm,
          text: '$_wordTerm\n\n${widget.word['definition'] as String? ?? ''}',
        ),
      );
      if (result.status == ShareResultStatus.success) {
        AppFeedback.show('Matagumpay na naibahagi ang "$_wordTerm".');
      }
    } catch (error) {
      if (mounted) AppFeedback.show('Hindi maibahagi ang "$_wordTerm": $error');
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

  @override
  Widget build(BuildContext context) {
    final pronunciation = _metadataValue('pronunciation').isEmpty
        ? _wordTerm
        : _metadataValue('pronunciation');
    final imagePath = _metadataValue('image_path');
    final partOfSpeech = _metadataValue('part_of_speech');
    final definition = _metadataValue('definition');

    return AdarnaImageBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(title: const SizedBox.shrink()),
        body: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 16),
            child: Column(
              children: [
                Expanded(
                  child: Center(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final cardWidth = math.min(constraints.maxWidth, 520.0);
                        return SizedBox(
                          width: cardWidth,
                          height: constraints.maxHeight,
                          child: AnimatedBuilder(
                            animation: _flipController,
                            builder: (context, child) {
                              final angle = _flipController.value * math.pi;
                              final showBack = _flipController.value >= 0.5;
                              return GestureDetector(
                                onTap: _flipCard,
                                child: Transform(
                                  alignment: Alignment.center,
                                  transform: Matrix4.identity()
                                    ..setEntry(3, 2, 0.001)
                                    ..rotateY(angle),
                                  child: Transform(
                                    alignment: Alignment.center,
                                    transform: Matrix4.rotationY(
                                      showBack ? math.pi : 0,
                                    ),
                                    child: CustomPaint(
                                      foregroundPainter:
                                          KabanataCardBorderPainter(),
                                      child: Card(
                                        key: const ValueKey('word-flash-card'),
                                        margin: EdgeInsets.zero,
                                        clipBehavior: Clip.antiAlias,
                                        elevation: 8,
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            26,
                                          ),
                                        ),
                                        child: ColoredBox(
                                          color: AppColors.baconBeige,
                                          child: showBack
                                              ? _WordBackFace(
                                                  term: _wordTerm,
                                                  synonyms: _metadataValue(
                                                    'synonyms',
                                                  ),
                                                  antonyms: _metadataValue(
                                                    'antonyms',
                                                  ),
                                                  example: _metadataValue(
                                                    'sample_sentence',
                                                  ),
                                                )
                                              : _WordFrontFace(
                                                  term: _wordTerm,
                                                  pronunciation: pronunciation,
                                                  partOfSpeech: partOfSpeech,
                                                  definition: definition,
                                                  imagePath: imagePath,
                                                  onSpeak: () => _speak(
                                                    pronunciation,
                                                    localAudioPath:
                                                        widget.word['local_audio_path']
                                                            as String?,
                                                    audioUrl:
                                                        widget.word['audio_url']
                                                            as String?,
                                                  ),
                                                ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        );
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton.filledTonal(
                      tooltip: _isSaved
                          ? 'Alisin sa mga nakaimbak'
                          : 'Itala ang salita',
                      onPressed: _isUpdatingSave ? null : _toggleSaved,
                      icon: AnimatedSavedWordIcon(isSaved: _isSaved),
                    ),
                    const SizedBox(width: 28),
                    IconButton.filledTonal(
                      tooltip: 'Ibahagi ang salita',
                      onPressed: _shareWord,
                      icon: const Icon(Icons.share_outlined),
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

class _WordFrontFace extends StatelessWidget {
  const _WordFrontFace({
    required this.term,
    required this.pronunciation,
    required this.partOfSpeech,
    required this.definition,
    required this.imagePath,
    required this.onSpeak,
  });

  final String term;
  final String pronunciation;
  final String partOfSpeech;
  final String definition;
  final String imagePath;
  final VoidCallback onSpeak;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(22),
      children: [
        Text(
          term,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
            color: AppColors.sapphire,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 18),
        ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: GestureDetector(
            onTap: imagePath.isEmpty ? null : () => _showImageZoom(context),
            child: SizedBox(
              height: 170,
              child: imagePath.isEmpty
                  ? _imageFallback()
                  : LocalOrAssetImage(
                      path: imagePath,
                      fit: BoxFit.cover,
                      cacheWidth:
                          ((MediaQuery.sizeOf(context).width - 44) *
                                  MediaQuery.devicePixelRatioOf(context))
                              .round(),
                      errorBuilder: (_) => _imageFallback(),
                    ),
            ),
          ),
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: _WordSection(title: 'Pagbigkas', value: pronunciation),
            ),
            IconButton(
              tooltip: 'Pakinggan ang pagbigkas',
              onPressed: onSpeak,
              color: AppColors.sapphire,
              icon: const Icon(Icons.volume_up_outlined),
            ),
          ],
        ),
        const SizedBox(height: 8),
        _WordSection(
          title: 'Bahagi ng pananalita',
          value: partOfSpeech.isEmpty ? 'Walang nakatala.' : partOfSpeech,
        ),
        const SizedBox(height: 14),
        _WordSection(
          title: 'Kahulugan',
          value: definition.isEmpty
              ? 'Walang kahulugang nakatala.'
              : definition,
        ),
      ],
    );
  }

  void _showImageZoom(BuildContext context) {
    final screenSize = MediaQuery.sizeOf(context);
    showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      barrierColor: Colors.black87.withValues(alpha: 0.82),
      transitionDuration: const Duration(milliseconds: 280),
      pageBuilder: (dialogContext, animation, secondaryAnimation) => Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0,
        insetPadding: EdgeInsets.zero,
        child: SizedBox(
          width: math.min(screenSize.width - 40, 900.0),
          height: math.min(screenSize.height - 64, 700.0),
          child: Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: AppColors.gold,
              borderRadius: BorderRadius.circular(22),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x66000000),
                  blurRadius: 28,
                  offset: Offset(0, 12),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: ColoredBox(
                color: AppColors.baconBeige,
                child: InteractiveViewer(
                  minScale: 1,
                  maxScale: 4,
                  child: LocalOrAssetImage(
                    path: imagePath,
                    fit: BoxFit.contain,
                    errorBuilder: (_) => _imageFallback(),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      transitionBuilder: (context, animation, secondaryAnimation, child) {
        final zoom = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutBack,
        );
        return FadeTransition(
          opacity: animation,
          child: ScaleTransition(scale: zoom, child: child),
        );
      },
    );
  }

  Widget _imageFallback() {
    return ColoredBox(
      color: AppColors.sapphire.withValues(alpha: 0.08),
      child: const Center(
        child: Icon(
          Icons.image_not_supported_outlined,
          size: 64,
          color: AppColors.sapphire,
        ),
      ),
    );
  }
}

class _WordBackFace extends StatelessWidget {
  const _WordBackFace({
    required this.term,
    required this.synonyms,
    required this.antonyms,
    required this.example,
  });

  final String term;
  final String synonyms;
  final String antonyms;
  final String example;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Text(
          term,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
            color: AppColors.sapphire,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 28),
        _WordSection(
          title: 'Kasingkahulugan',
          value: synonyms.isEmpty ? 'Walang nakatala.' : synonyms,
        ),
        const SizedBox(height: 22),
        _WordSection(
          title: 'Kasalungat',
          value: antonyms.isEmpty ? 'Walang nakatala.' : antonyms,
        ),
        const SizedBox(height: 22),
        _WordSection(
          title: 'Halimbawa',
          value: example.isEmpty ? 'Walang halimbawa.' : example,
          italic: true,
        ),
      ],
    );
  }
}

class _WordSection extends StatelessWidget {
  const _WordSection({
    required this.title,
    required this.value,
    this.italic = false,
  });

  final String title;
  final String value;
  final bool italic;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
            color: AppColors.sapphire,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          value,
          style: Theme.of(context).textTheme.bodyLarge?.copyWith(
            color: AppColors.midnight,
            height: 1.45,
            fontStyle: italic ? FontStyle.italic : FontStyle.normal,
          ),
        ),
      ],
    );
  }
}
