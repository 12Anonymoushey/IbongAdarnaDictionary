import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';

import '/main.dart'; // Import MainNavScreen
import '/app/themes/adarna_loading.dart';
import '/services/delta_sync_service.dart';
import '/services/sound_effects_service.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  Timer? _navigationTimer;
  late final AnimationController _dotsController;
  bool _backgroundPrecacheStarted = false;

  @override
  void initState() {
    super.initState();
    unawaited(SoundEffectsService.instance.playLogoAnimation());
    _dotsController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 960),
    )..repeat();
    _navigationTimer = Timer(const Duration(seconds: 3), _navigateToHome);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_backgroundPrecacheStarted) return;
    _backgroundPrecacheStarted = true;
    unawaited(
      precacheImage(const AssetImage('assets/images/adarna_bg.webp'), context),
    );
  }

  void _navigateToHome() {
    if (!mounted) return;
    DeltaSyncService.instance.enableBlockingOverlay();

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (context) => const MainNavScreen()),
    );
    unawaited(SoundEffectsService.instance.startBackgroundMusic());
  }

  @override
  void dispose() {
    _navigationTimer?.cancel();
    _dotsController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        fit: StackFit.expand,
        children: [
          RepaintBoundary(
            child: ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 12.0, sigmaY: 12.0),
              child: Transform.scale(
                scale: 1.08,
                child: Image.asset(
                  'assets/images/adarna_bg.webp',
                  fit: BoxFit.cover,
                ),
              ),
            ),
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: Alignment.center,
                radius: 1.5,
                colors: [Color(0x26000000), Color(0x73000000)],
              ),
            ),
            child: SizedBox.expand(),
          ),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 180,
                      height: 180,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Container(
                            width: 120,
                            height: 120,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFFFFE680)
                                      .withValues(alpha: 0.35),
                                  blurRadius: 32,
                                ),
                              ],
                            ),
                          ),
                          const AdarnaLoadingScreen(),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'TalaAdarna',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 2,
                      ),
                    ),
                    const SizedBox(height: 60),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _buildDot(0),
                        const SizedBox(width: 8),
                        _buildDot(1),
                        const SizedBox(width: 8),
                        _buildDot(2),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDot(int index) {
    return AnimatedBuilder(
      animation: _dotsController,
      child: Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.primary,
          shape: BoxShape.circle,
        ),
      ),
      builder: (context, child) {
        final phase = (_dotsController.value - index * 0.2 + 1) % 1;
        final bounce = phase < 0.5
            ? Curves.easeOut.transform(phase * 2)
            : Curves.easeIn.transform((1 - phase) * 2);
        return Transform.translate(
          offset: Offset(0, -8 * bounce),
          child: Transform.scale(scale: 1 + bounce * 0.12, child: child),
        );
      },
    );
  }
}
