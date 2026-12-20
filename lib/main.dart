import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

import 'app/themes/app_colors.dart';
import 'features/search/search_screen.dart';
import 'features/splash/splash_screen.dart';
import 'features/home/home_screen.dart';
import 'features/activities/activities_screen.dart';
import 'features/saves/saves_screen.dart';
import 'features/rewards/rewards_screen.dart';
import 'features/growth/growth_screen.dart';
import 'features/pilak/pilak_marketplace_screen.dart';
import 'features/pilak/pilak_product.dart';
import 'features/pilak/pilak_service.dart';
import 'app/themes/adarna_loading.dart';
import 'services/delta_sync_service.dart';
import 'firebase_options.dart';
import 'services/app_feedback.dart';
import 'services/sound_effects_layer.dart';
import 'widgets/dictionary_bar.dart';
import 'widgets/dictionary_drawer.dart';
import 'widgets/adarna_image_background.dart';
import 'widgets/frosted_glass.dart';
import 'widgets/word_flash_card_border_painter.dart';

final GlobalKey<NavigatorState> _rootNavigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (kIsWeb || Platform.isAndroid || Platform.isIOS || Platform.isMacOS) {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  }
  if (kIsWeb) {
    databaseFactory = databaseFactoryFfiWeb;
  } else if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }
  unawaited(DeltaSyncService.instance.autoSync());
  runApp(const IbongAdarnaApp());
}

class IbongAdarnaApp extends StatelessWidget {
  const IbongAdarnaApp({super.key});

  @override
  Widget build(BuildContext context) {
    final service = PilakService.instance;
    return ValueListenableBuilder<String?>(
      valueListenable: service.activeThemeIdListenable,
      builder: (context, themeId, _) => MaterialApp(
        navigatorKey: _rootNavigatorKey,
        title: 'TalaAdarna',
        debugShowCheckedModeBanner: false,
        theme: _buildAppTheme(themeId),
        home: const SplashScreen(),
        builder: (context, navigator) => SoundScaffoldMessenger(
          key: AppFeedback.scaffoldMessengerKey,
          child: SoundEffectsLayer(
            child: ValueListenableBuilder<bool>(
              valueListenable: DeltaSyncService.instance.showBlockingOverlay,
              builder: (context, showOverlay, _) => ListenableBuilder(
                listenable: service,
                child: navigator,
                builder: (context, navigator) => Stack(
                  fit: StackFit.expand,
                  children: [
                    ?navigator,
                    if (showOverlay)
                      Positioned.fill(
                        child: AbsorbPointer(
                          absorbing: true,
                          child: BackdropFilter(
                            filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                            child: ColoredBox(
                              color: AppColors.midnight.withValues(alpha: 0.38),
                              child: Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const SizedBox(
                                      width: 150,
                                      height: 150,
                                      child: AdarnaLoadingScreen(),
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      'Inu-update ang TalaAdarna...',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium
                                          ?.copyWith(
                                            color: Colors.white,
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    if (service.adarnaModeEnabled || service.adarnaHearts < 3)
                      Positioned(
                        right: 12,
                        bottom: MediaQuery.paddingOf(context).bottom + 88,
                        child: _AdarnaHeartHud(
                          hearts: service.adarnaHearts,
                          isModeEnabled: service.adarnaModeEnabled,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AdarnaHeartHud extends StatefulWidget {
  const _AdarnaHeartHud({required this.hearts, required this.isModeEnabled});

  final int hearts;
  final bool isModeEnabled;

  @override
  State<_AdarnaHeartHud> createState() => _AdarnaHeartHudState();
}

class _AdarnaHeartHudState extends State<_AdarnaHeartHud>
    with SingleTickerProviderStateMixin {
  final _service = PilakService.instance;
  late final AnimationController _changeController;
  Timer? _timer;
  bool _isRefreshing = false;
  int _changeDirection = 0;

  @override
  void initState() {
    super.initState();
    _changeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    );
    _syncRecoveryTimer();
  }

  @override
  void didUpdateWidget(covariant _AdarnaHeartHud oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.hearts != widget.hearts) {
      _changeDirection = widget.hearts > oldWidget.hearts ? 1 : -1;
      _changeController.forward(from: 0);
      _syncRecoveryTimer();
    }
  }

  void _syncRecoveryTimer() {
    if (widget.hearts < 3) {
      _timer ??= Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    } else {
      _timer?.cancel();
      _timer = null;
    }
  }

  void _tick() {
    if (!mounted) return;
    setState(() {});
    final remaining = _service.adarnaHeartRecoveryRemaining;
    if (_service.adarnaHearts < 3 &&
        (remaining == null || remaining == Duration.zero) &&
        !_isRefreshing) {
      _refreshHearts();
    }
  }

  Future<void> _refreshHearts() async {
    _isRefreshing = true;
    try {
      await _service.refreshAdarnaHeartRecovery();
    } catch (error) {
      if (mounted) AppFeedback.show('Hindi nabawi ang puso ng Adarna: $error');
    } finally {
      _isRefreshing = false;
    }
  }

  Future<void> _showHeartRules() async {
    final remaining = _service.adarnaHeartRecoveryRemaining;
    final navigatorContext = _rootNavigatorKey.currentState?.overlay?.context;
    if (navigatorContext == null) {
      AppFeedback.show('Hindi mabuksan ang mga tuntunin ng puso ng Adarna.');
      return;
    }
    await showDialog<void>(
      context: navigatorContext,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 36, vertical: 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: FrostedGoldSurface(
            borderRadius: BorderRadius.circular(24),
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Mga Puso ng Adarna',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: AppColors.sapphire,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Isang puso ang gagamitin sa pagbubukas ng salita. '
                    'Libre ang paghahanap at pagbabago ng query.',
                    style: Theme.of(context).textTheme.bodyMedium
                        ?.copyWith(color: AppColors.midnight, height: 1.4),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    !_service.adarnaModeEnabled
                        ? 'Naka-off ang Paraan ng Adarna. Maaari ka pa ring magbasa; bumabawi ng isang puso bawat 30 minuto, hanggang tatlo.'
                        : 'Bumabawi ng isang puso bawat 30 minuto, hanggang tatlo.',
                    style: Theme.of(context).textTheme.bodyMedium
                        ?.copyWith(color: AppColors.midnight, height: 1.4),
                  ),
                  if (remaining != null && remaining > Duration.zero) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Susunod na puso sa ${_formatHeartDuration(remaining)}.',
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: AppColors.sapphire,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: FilledButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Naiintindihan'),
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

  @override
  void dispose() {
    _timer?.cancel();
    _changeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label:
          'Adarna ${widget.isModeEnabled ? 'naka-on' : 'naka-off'}: '
          '${widget.hearts} sa 3 puso. Pindutin para sa mga tuntunin.',
      liveRegion: true,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        child: FrostedGoldSurface(
          borderRadius: BorderRadius.circular(18),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: _showHeartRules,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: AnimatedBuilder(
                animation: _changeController,
                builder: (context, child) {
                  final progress = _changeController.value;
                  final shake = _changeDirection < 0
                      ? math.sin(progress * math.pi * 8) * 3 * (1 - progress)
                      : 0.0;
                  final scale = _changeDirection > 0
                      ? 1 + math.sin(progress * math.pi) * 0.08
                      : 1.0;
                  return Transform.translate(
                    offset: Offset(shake, 0),
                    child: Transform.scale(scale: scale, child: child),
                  );
                },
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.flutter_dash,
                      color: AppColors.sapphire,
                      size: 23,
                    ),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (var index = 0; index < 3; index++)
                              Padding(
                                padding: const EdgeInsets.only(right: 2),
                                child: AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 220),
                                  transitionBuilder: (child, animation) =>
                                      ScaleTransition(
                                        scale: animation,
                                        child: FadeTransition(
                                          opacity: animation,
                                          child: child,
                                        ),
                                      ),
                                  child: Icon(
                                    index < widget.hearts
                                        ? Icons.favorite
                                        : Icons.favorite_border,
                                    key: ValueKey<bool>(index < widget.hearts),
                                    color: index < widget.hearts
                                        ? AppColors.crimson
                                        : AppColors.mutedText,
                                    size: 16,
                                  ),
                                ),
                              ),
                            const SizedBox(width: 3),
                            Text(
                              '${widget.hearts}/3',
                              style: Theme.of(context).textTheme.labelLarge
                                  ?.copyWith(
                                    color: AppColors.sapphire,
                                    fontWeight: FontWeight.bold,
                                  ),
                            ),
                          ],
                        ),
                        Text(
                          _recoveryLabel(),
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(color: AppColors.mutedText),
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
  }

  String _recoveryLabel() {
    final remaining = _service.adarnaHeartRecoveryRemaining;
    if (remaining == null) {
      return widget.isModeEnabled
          ? 'Pindutin para sa gabay'
          : 'Adarna naka-off';
    }
    if (remaining == Duration.zero) {
      return widget.isModeEnabled
          ? 'Bumabawi ng puso...'
          : 'Naka-off · bumabawi ng puso';
    }
    return '${widget.isModeEnabled ? '' : 'Naka-off · '}+1 puso sa ${_formatHeartDuration(remaining)}';
  }
}

String _formatHeartDuration(Duration duration) {
  final totalSeconds =
      duration.inSeconds + (duration.inMilliseconds % 1000 > 0 ? 1 : 0);
  final minutes = (totalSeconds ~/ 60).toString().padLeft(2, '0');
  final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
  return '$minutes:$seconds';
}

ThemeData _buildAppTheme(String? themeId) {
  var primary = AppColors.sapphire;
  var secondary = AppColors.crimson;
  var surface = AppColors.parchment;
  var brightness = Brightness.light;
  String? fontFamily;
  final blocky = themeId == '8bit_retro';
  switch (themeId) {
    case 'armenya_forest':
      primary = const Color(0xFF14532D);
      secondary = const Color(0xFF4D7C0F);
      break;
    case 'berbanya_crimson':
      primary = const Color(0xFF8F1024);
      secondary = const Color(0xFFC51E3A);
      break;
    case 'cave_ermitanyo':
      primary = Colors.black;
      secondary = const Color(0xFF7C3AED);
      surface = Colors.black;
      brightness = Brightness.dark;
      break;
    case 'sepia_manuscript':
      primary = const Color(0xFF6F4E37);
      secondary = const Color(0xFF9A6B3F);
      surface = const Color(0xFFF2E6CF);
      break;
    case 'typewriter_typography':
      fontFamily = 'monospace';
      break;
    case 'piedras_platas_gold':
      primary = const Color(0xFF8A5A00);
      secondary = const Color(0xFFE0A800);
      break;
    case 'cristales_glass':
      primary = const Color(0xFF075985);
      secondary = const Color(0xFF06B6D4);
      break;
    case '8bit_retro':
      primary = const Color(0xFF0F766E);
      secondary = const Color(0xFFD946EF);
      break;
    case 'colonial_calligraphy':
    case 'baybayin_overlay':
      fontFamily = 'serif';
      break;
  }
  final bodyFontFamily = fontFamily ?? GoogleFonts.nunitoSans().fontFamily!;
  final headingFontFamily = fontFamily ?? GoogleFonts.lora().fontFamily!;
  final platformTextTheme = ThemeData(
    brightness: brightness,
    fontFamily: bodyFontFamily,
  ).textTheme;
  if (fontFamily == null) {
    for (final weight in const [
      FontWeight.w400,
      FontWeight.w600,
      FontWeight.w700,
    ]) {
      GoogleFonts.nunitoSans(fontWeight: weight);
      GoogleFonts.lora(fontWeight: weight);
    }
  }
  final baseTextTheme = platformTextTheme.apply(fontFamily: bodyFontFamily);
  final headingTextTheme = platformTextTheme.apply(
    fontFamily: headingFontFamily,
  );
  final onSurface = brightness == Brightness.dark
      ? Colors.white
      : AppColors.midnight;
  final colorScheme =
      ColorScheme.fromSeed(
        seedColor: primary,
        brightness: brightness,
        primary: primary,
        onPrimary: Colors.white,
        secondary: secondary,
        onSecondary: Colors.white,
        tertiary: AppColors.gold,
        surface: surface,
        onSurface: onSurface,
      ).copyWith(
        onSurfaceVariant: brightness == Brightness.dark
            ? const Color(0xFFCBD5E1)
            : AppColors.mutedText,
        outline: brightness == Brightness.dark
            ? const Color(0xFF64748B)
            : const Color(0xFF9A8F7C),
        outlineVariant: brightness == Brightness.dark
            ? const Color(0xFF334155)
            : const Color(0xFFD8CBB7),
      );
  final textTheme = baseTextTheme
      .copyWith(
        displayLarge: headingTextTheme.displayLarge?.copyWith(
          fontSize: 32,
          height: 1.12,
          fontWeight: FontWeight.w700,
        ),
        displayMedium: headingTextTheme.displayMedium?.copyWith(
          fontSize: 28,
          height: 1.15,
          fontWeight: FontWeight.w700,
        ),
        displaySmall: headingTextTheme.displaySmall?.copyWith(
          fontSize: 24,
          height: 1.18,
          fontWeight: FontWeight.w700,
        ),
        headlineLarge: headingTextTheme.headlineLarge?.copyWith(
          fontSize: 26,
          height: 1.18,
          fontWeight: FontWeight.w700,
        ),
        headlineMedium: headingTextTheme.headlineMedium?.copyWith(
          fontSize: 24,
          height: 1.2,
          fontWeight: FontWeight.w700,
        ),
        headlineSmall: headingTextTheme.headlineSmall?.copyWith(
          fontSize: 22,
          height: 1.22,
          fontWeight: FontWeight.w700,
        ),
        titleLarge: headingTextTheme.titleLarge?.copyWith(
          fontSize: 22,
          height: 1.22,
          fontWeight: FontWeight.w700,
        ),
        titleMedium: baseTextTheme.titleMedium?.copyWith(
          fontSize: 18,
          height: 1.25,
          fontWeight: FontWeight.w700,
        ),
        titleSmall: baseTextTheme.titleSmall?.copyWith(
          fontSize: 16,
          height: 1.3,
          fontWeight: FontWeight.w600,
        ),
        bodyLarge: baseTextTheme.bodyLarge?.copyWith(
          fontSize: 16,
          height: 1.45,
        ),
        bodyMedium: baseTextTheme.bodyMedium?.copyWith(
          fontSize: 15,
          height: 1.45,
        ),
        bodySmall: baseTextTheme.bodySmall?.copyWith(fontSize: 13, height: 1.4),
        labelLarge: baseTextTheme.labelLarge?.copyWith(
          fontSize: 15,
          fontWeight: FontWeight.w700,
        ),
        labelMedium: baseTextTheme.labelMedium?.copyWith(
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
        labelSmall: baseTextTheme.labelSmall?.copyWith(
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      )
      .apply(bodyColor: onSurface, displayColor: onSurface)
      .copyWith(
        bodySmall: baseTextTheme.bodySmall?.copyWith(
          fontSize: 13,
          height: 1.4,
          color: colorScheme.onSurfaceVariant,
        ),
        labelMedium: baseTextTheme.labelMedium?.copyWith(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: colorScheme.onSurfaceVariant,
        ),
        labelSmall: baseTextTheme.labelSmall?.copyWith(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: colorScheme.onSurfaceVariant,
        ),
      );
  final controlShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(blocky ? 0 : 12),
  );
  return ThemeData(
    brightness: brightness,
    scaffoldBackgroundColor: Colors.transparent,
    primaryColor: primary,
    colorScheme: colorScheme,
    fontFamily: bodyFontFamily,
    textTheme: textTheme,
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      foregroundColor: Colors.white,
      elevation: 0,
      shadowColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      iconTheme: const IconThemeData(color: Colors.white),
      titleTextStyle: textTheme.titleLarge?.copyWith(
        color: Colors.white,
        fontSize: 20,
        fontWeight: FontWeight.bold,
      ),
    ),
    cardTheme: CardThemeData(
      color: brightness == Brightness.dark
          ? const Color(0xFF111111)
          : AppColors.baconBeige,
      shape: controlShape,
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: AppColors.midnight,
      contentTextStyle: const TextStyle(
        color: Colors.white,
        fontWeight: FontWeight.w500,
      ),
      actionTextColor: AppColors.gold,
      behavior: SnackBarBehavior.floating,
      elevation: 8,
      insetPadding: const EdgeInsets.all(12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: AppColors.gold.withValues(alpha: 0.72)),
      ),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: const Color(0xFFFFF1C2),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.gold, width: 1),
        boxShadow: const [
          BoxShadow(
            color: Color(0x330F172A),
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      textStyle: const TextStyle(
        color: AppColors.midnight,
        fontSize: 12,
        fontWeight: FontWeight.w600,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      waitDuration: const Duration(milliseconds: 350),
      showDuration: const Duration(seconds: 2),
      preferBelow: false,
    ),
    bottomNavigationBarTheme: BottomNavigationBarThemeData(
      backgroundColor: surface,
      selectedItemColor: secondary,
      unselectedItemColor: primary,
      type: BottomNavigationBarType.fixed,
      showUnselectedLabels: true,
      selectedLabelStyle: textTheme.labelSmall?.copyWith(
        fontWeight: FontWeight.w700,
      ),
      unselectedLabelStyle: textTheme.labelSmall,
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: secondary,
      foregroundColor: Colors.white,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        textStyle: textTheme.labelLarge,
        shape: controlShape,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        textStyle: textTheme.labelLarge,
        side: BorderSide(color: colorScheme.tertiary, width: 1.5),
        shape: controlShape,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        textStyle: textTheme.labelLarge,
        shape: controlShape,
      ),
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: brightness == Brightness.dark ? Colors.white : primary,
      unselectedLabelColor: colorScheme.onSurfaceVariant,
      labelStyle: textTheme.labelLarge,
      unselectedLabelStyle: textTheme.labelMedium,
      indicatorColor: colorScheme.tertiary,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: brightness == Brightness.dark
          ? const Color(0xFF1A1A1A)
          : Colors.white,
      iconColor: primary,
      prefixIconColor: primary,
      suffixIconColor: primary,
      labelStyle: textTheme.bodySmall?.copyWith(
        color: colorScheme.onSurfaceVariant,
        fontWeight: FontWeight.w600,
      ),
      hintStyle: textTheme.bodyMedium?.copyWith(
        color: colorScheme.onSurfaceVariant,
      ),
      enabledBorder: OutlineInputBorder(
        borderSide: BorderSide(color: colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(blocky ? 0 : 14),
      ),
      focusedBorder: OutlineInputBorder(
        borderSide: BorderSide(color: colorScheme.tertiary, width: 2),
        borderRadius: BorderRadius.circular(blocky ? 0 : 14),
      ),
      errorBorder: OutlineInputBorder(
        borderSide: BorderSide(color: colorScheme.error),
        borderRadius: BorderRadius.circular(blocky ? 0 : 14),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderSide: BorderSide(color: colorScheme.error, width: 2),
        borderRadius: BorderRadius.circular(blocky ? 0 : 14),
      ),
    ),
    dividerTheme: DividerThemeData(
      color: colorScheme.outlineVariant,
      thickness: 1,
      space: 1,
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: secondary,
      selectionHandleColor: secondary,
    ),
  );
}

// --- Main Navigation Shell (Bottom Tabs) ---
class MainNavScreen extends StatefulWidget {
  const MainNavScreen({super.key});

  @override
  State<MainNavScreen> createState() => _MainNavScreenState();
}

class _MainNavScreenState extends State<MainNavScreen> {
  static const _materialsIndex = 5;
  static const _themesIndex = 6;

  int _currentIndex = 2;

  final List<Widget> _screens = const [
    ActivitiesScreen(),
    RewardsScreen(),
    HomeScreen(),
    SavesScreen(),
    GrowthScreen(),
    PilakMarketplaceScreen(category: PilakProductCategory.material),
    PilakThemesScreen(),
  ];

  @override
  void initState() {
    super.initState();
    _recordDailyLogin();
  }

  Future<void> _recordDailyLogin() async {
    try {
      await PilakService.instance.recordDailyLogin();
    } catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'Pilak economy',
          context: ErrorDescription('while recording the daily login reward'),
        ),
      );
    }
  }

  Widget _buildNavigationButton({
    required int index,
    required String label,
    required IconData icon,
    required IconData activeIcon,
  }) {
    final isSelected = _currentIndex == index;

    return Expanded(
      child: Tooltip(
        message: index == 3 ? null : label,
        richMessage: index == 3
            ? TextSpan(
                children: [
                  WidgetSpan(
                    alignment: PlaceholderAlignment.middle,
                    child: Padding(
                      padding: const EdgeInsets.only(right: 5),
                      child: Icon(
                        Icons.bookmark_rounded,
                        size: 14,
                        color: AppColors.darkBrown,
                      ),
                    ),
                  ),
                  TextSpan(text: label),
                ],
              )
            : null,
        child: IconButton(
          onPressed: () => setState(() => _currentIndex = index),
          icon: _buildMorphingNavigationIcon(
            isSelected: isSelected,
            inactiveIcon: icon,
            activeIcon: activeIcon,
            size: 25,
          ),
        ),
      ),
    );
  }

  Widget _buildMorphingNavigationIcon({
    required bool isSelected,
    required IconData inactiveIcon,
    required IconData activeIcon,
    required double size,
  }) {
    const selectedOutlineColor = AppColors.darkBrown;
    final child = isSelected
        ? Stack(
            key: const ValueKey('selected'),
            alignment: Alignment.center,
            children: [
              for (final offset in const [
                Offset(-1.2, 0),
                Offset(1.2, 0),
                Offset(0, -1.2),
                Offset(0, 1.2),
                Offset(-0.85, -0.85),
                Offset(0.85, -0.85),
                Offset(-0.85, 0.85),
                Offset(0.85, 0.85),
              ])
                Transform.translate(
                  offset: offset,
                  child: Icon(
                    activeIcon,
                    size: size,
                    color: selectedOutlineColor,
                  ),
                ),
              ShaderMask(
                blendMode: BlendMode.srcIn,
                shaderCallback: (bounds) => const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0xFF8C6223),
                    Color(0xFFFFF3B0),
                    Color(0xFFC59B38),
                    Color(0xFFFFE680),
                    Color(0xFF7A5218),
                  ],
                  stops: [0, 0.24, 0.5, 0.76, 1],
                ).createShader(bounds),
                child: Icon(activeIcon, size: size, color: Colors.white),
              ),
            ],
          )
        : Icon(
            inactiveIcon,
            key: const ValueKey('unselected'),
            size: size,
            color: AppColors.sapphire,
          );
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 320),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.7, end: 1).animate(animation),
          child: RotationTransition(
            turns: Tween<double>(begin: -0.08, end: 0).animate(animation),
            child: child,
          ),
        ),
      ),
      child: child,
    );
  }

  Widget _buildHomeNavigationButton() {
    final isSelected = _currentIndex == 2;
    return SizedBox(
      width: 72,
      height: 62,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            top: -5,
            bottom: -5,
            left: 0,
            right: 0,
            child: Material(
              color: Colors.transparent,
              child: Tooltip(
                message: 'Tahanan',
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () => setState(() => _currentIndex = 2),
                  child: Center(
                    child: _buildMorphingNavigationIcon(
                      isSelected: isSelected,
                      inactiveIcon: Icons.home_outlined,
                      activeIcon: Icons.home,
                      size: 72,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AdarnaImageBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        extendBodyBehindAppBar: _currentIndex == 2,
        appBar: DictionaryBar(),
        drawer: DictionaryDrawer(
          onRouteSelected: (destination) {
            switch (destination) {
              case DictionaryDrawerDestination.search:
                Navigator.push<void>(
                  context,
                  MaterialPageRoute<void>(
                    builder: (context) => const SearchScreen(),
                  ),
                );
                return;
              case DictionaryDrawerDestination.materials:
                setState(() => _currentIndex = _materialsIndex);
                return;
              case DictionaryDrawerDestination.themes:
                setState(() => _currentIndex = _themesIndex);
                return;
            }
          },
        ),
        body: _screens[_currentIndex],
        bottomNavigationBar: CustomPaint(
          foregroundPainter: WordFlashCardBorderPainter(),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: ClipPath(
                  clipper: const WordFlashCardHexagonClipper(),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ClipRect(
                        child: RepaintBoundary(
                          child: ImageFiltered(
                            imageFilter: ImageFilter.blur(
                              sigmaX: 20,
                              sigmaY: 20,
                            ),
                            child: Transform.scale(
                              scale: 1.12,
                              child: Image.asset(
                                'assets/images/adarna_bg.webp',
                                fit: BoxFit.cover,
                                alignment: Alignment.bottomCenter,
                                width: double.infinity,
                                height: double.infinity,
                              ),
                            ),
                          ),
                        ),
                      ),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              Colors.white.withValues(alpha: 0.38),
                              Colors.white.withValues(alpha: 0.22),
                            ],
                          ),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.45),
                            width: 1,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              BottomAppBar(
                elevation: 0,
                color: Colors.transparent,
                child: SafeArea(
                  top: false,
                  child: SizedBox(
                    height: 62,
                    child: Row(
                      children: [
                        _buildNavigationButton(
                          index: 0,
                          label: 'Mga Gawain',
                          icon: Icons.extension_outlined,
                          activeIcon: Icons.extension,
                        ),
                        _buildNavigationButton(
                          index: 1,
                          label: 'Gantimpala',
                          icon: Icons.emoji_events_outlined,
                          activeIcon: Icons.emoji_events,
                        ),
                        _buildHomeNavigationButton(),
                        _buildNavigationButton(
                          index: 3,
                          label: 'Mga Itinabi',
                          icon: Icons.favorite_border,
                          activeIcon: Icons.favorite,
                        ),
                        _buildNavigationButton(
                          index: 4,
                          label: 'Pag-unlad',
                          icon: Icons.trending_up,
                          activeIcon: Icons.trending_up,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
