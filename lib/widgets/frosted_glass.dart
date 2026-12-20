import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';

import '../app/themes/app_colors.dart';
import '../app/themes/curved_bottom_shape.dart';
import 'word_flash_card_border_painter.dart';

class FrostedAppBarBackground extends StatelessWidget {
  const FrostedAppBarBackground({
    super.key,
    this.child,
    this.curvedBottomBorder = false,
    this.wavyBottomBorder = false,
  });

  final Widget? child;
  final bool curvedBottomBorder;
  final bool wavyBottomBorder;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final appBarHeight = constraints.maxHeight;
        final waveDepth = wavyBottomBorder ? 26.0 : 0.0;
        final glassHeight =
            appBarHeight + (curvedBottomBorder ? 28 : waveDepth);
        Widget glass = Stack(
          fit: StackFit.expand,
          children: [
            ClipRect(
              child: RepaintBoundary(
                child: ImageFiltered(
                  imageFilter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                  child: Transform.scale(
                    scale: 1.12,
                    child: Image.asset(
                      'assets/images/adarna_bg.webp',
                      fit: BoxFit.cover,
                      alignment: Alignment.topCenter,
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
        );
        if (curvedBottomBorder) {
          glass = ClipPath(
            clipper: _CurvedBottomAppBarClipper(appBarHeight),
            child: glass,
          );
        } else if (wavyBottomBorder) {
          glass = ClipPath(
            clipper: _WavyBottomAppBarClipper(appBarHeight),
            child: glass,
          );
        }

        return Stack(
          fit: StackFit.expand,
          clipBehavior: Clip.none,
          children: [
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: glassHeight,
              child: ClipRRect(child: glass),
            ),
            ?child,
            if (wavyBottomBorder)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: glassHeight,
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _AppBarGoldBorderPainter(
                      curvedBottom: false,
                      wavyBottom: true,
                      appBarHeight: appBarHeight,
                    ),
                  ),
                ),
              )
            else
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _AppBarGoldBorderPainter(
                      curvedBottom: curvedBottomBorder,
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class FrostedGoldBackButton extends StatelessWidget {
  const FrostedGoldBackButton({
    super.key,
    required this.onPressed,
    this.tooltip = 'Bumalik',
  });

  final VoidCallback onPressed;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.only(left: 4),
        child: SizedBox.square(
          dimension: 48,
          child: FrostedGoldSurface(
            borderRadius: BorderRadius.circular(14),
            child: IconButton(
              tooltip: tooltip,
              onPressed: onPressed,
              icon: const Icon(Icons.arrow_back_rounded),
              style: IconButton.styleFrom(
                foregroundColor: AppColors.sapphire,
                padding: EdgeInsets.zero,
                minimumSize: const Size(48, 48),
                maximumSize: const Size(48, 48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class MagneticRefreshIndicator extends StatelessWidget {
  const MagneticRefreshIndicator({
    super.key,
    required this.onRefresh,
    required this.child,
  });

  final Future<void> Function() onRefresh;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: onRefresh,
      color: AppColors.gold,
      backgroundColor: AppColors.sapphire,
      displacement: 56,
      triggerMode: RefreshIndicatorTriggerMode.onEdge,
      notificationPredicate: (notification) => true,
      child: ScrollConfiguration(
        behavior: ScrollConfiguration.of(context).copyWith(
          dragDevices: const {
            PointerDeviceKind.touch,
            PointerDeviceKind.mouse,
            PointerDeviceKind.stylus,
            PointerDeviceKind.invertedStylus,
          },
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          overscroll: true,
        ),
        child: child,
      ),
    );
  }
}

class FrostedGlassSearchField extends StatelessWidget {
  const FrostedGlassSearchField({
    super.key,
    required this.child,
    this.borderRadius = const BorderRadius.all(Radius.circular(12)),
  });

  final Widget child;
  final BorderRadius borderRadius;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: borderRadius,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Colors.white.withValues(alpha: 0.24),
              Colors.white.withValues(alpha: 0.08),
            ],
          ),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.32),
            width: 1,
          ),
          borderRadius: borderRadius,
        ),
        child: child,
      ),
    );
  }
}

class FrostedGoldSurface extends StatelessWidget {
  const FrostedGoldSurface({
    super.key,
    required this.child,
    this.borderRadius = const BorderRadius.all(Radius.circular(14)),
  });

  final Widget child;
  final BorderRadius borderRadius;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: borderRadius,
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          Positioned.fill(
            child: RepaintBoundary(
              child: ImageFiltered(
                imageFilter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                child: Transform.scale(
                  scale: 1.12,
                  child: Image.asset(
                    'assets/images/adarna_bg.webp',
                    fit: BoxFit.cover,
                    width: double.infinity,
                    height: double.infinity,
                  ),
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    AppColors.baconBeige.withValues(alpha: 0.42),
                    Colors.white.withValues(alpha: 0.24),
                  ],
                ),
              ),
            ),
          ),
          child,
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: _FrostedGoldBorderPainter(borderRadius),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class RotatingSearchHint extends StatefulWidget {
  const RotatingSearchHint({super.key, required this.controller});

  final TextEditingController controller;

  @override
  State<RotatingSearchHint> createState() => _RotatingSearchHintState();
}

class _RotatingSearchHintState extends State<RotatingSearchHint> {
  static const _hints = [
    'Maghanap ng salita (hal. Aatungal)...',
    'Maghanap ng kahulugan...',
    'Maghanap sa 46 na kabanata...',
  ];

  Timer? _timer;
  var _hintIndex = 0;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_handleTextChanged);
    _timer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (!mounted || widget.controller.text.isNotEmpty) return;
      setState(() => _hintIndex = (_hintIndex + 1) % _hints.length);
    });
  }

  @override
  void didUpdateWidget(covariant RotatingSearchHint oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_handleTextChanged);
      widget.controller.addListener(_handleTextChanged);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    widget.controller.removeListener(_handleTextChanged);
    super.dispose();
  }

  void _handleTextChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    if (widget.controller.text.isNotEmpty) return const SizedBox.shrink();

    return IgnorePointer(
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 450),
        switchInCurve: Curves.easeInOutCubic,
        switchOutCurve: Curves.easeInOutCubic,
        transitionBuilder: (child, animation) => FadeTransition(
          opacity: animation,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.35),
              end: Offset.zero,
            ).animate(animation),
            child: child,
          ),
        ),
        child: Text(
          _hints[_hintIndex],
          key: ValueKey<int>(_hintIndex),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }
}

class AnimatedSearchTrailingIcon extends StatefulWidget {
  const AnimatedSearchTrailingIcon({
    super.key,
    required this.controller,
    required this.onSearch,
    this.onClear,
    this.isLoading = false,
    this.enabled = true,
    this.hideWhenEmpty = false,
  });

  final TextEditingController controller;
  final VoidCallback onSearch;
  final VoidCallback? onClear;
  final bool isLoading;
  final bool enabled;
  final bool hideWhenEmpty;

  @override
  State<AnimatedSearchTrailingIcon> createState() =>
      _AnimatedSearchTrailingIconState();
}

class _AnimatedSearchTrailingIconState
    extends State<AnimatedSearchTrailingIcon> {
  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_handleTextChanged);
  }

  @override
  void didUpdateWidget(covariant AnimatedSearchTrailingIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_handleTextChanged);
      widget.controller.addListener(_handleTextChanged);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_handleTextChanged);
    super.dispose();
  }

  void _handleTextChanged() {
    if (mounted) setState(() {});
  }

  void _handlePressed() {
    if (!widget.enabled || widget.isLoading) return;
    if (widget.controller.text.isNotEmpty) {
      widget.controller.clear();
      widget.onClear?.call();
    } else {
      widget.onSearch();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.isLoading) {
      return const Padding(
        padding: EdgeInsets.all(14),
        child: SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }

    final hasQuery = widget.controller.text.isNotEmpty;
    if (widget.hideWhenEmpty && !hasQuery) return const SizedBox.shrink();

    return IconButton(
      tooltip: hasQuery ? 'Burahin ang paghahanap' : 'Maghanap ng salita',
      onPressed: widget.enabled ? _handlePressed : null,
      icon: AnimatedSwitcher(
        duration: const Duration(milliseconds: 200),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (child, animation) {
          return FadeTransition(
            opacity: animation,
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.75, end: 1).animate(animation),
              child: RotationTransition(
                turns: Tween<double>(begin: -0.125, end: 0).animate(animation),
                child: child,
              ),
            ),
          );
        },
        child: Icon(
          hasQuery ? Icons.close : Icons.arrow_forward,
          key: ValueKey<bool>(hasQuery),
        ),
      ),
    );
  }
}

class WordFlashCardHexagonClipper extends CustomClipper<Path> {
  const WordFlashCardHexagonClipper();

  @override
  Path getClip(Size size) => WordFlashCardBorderPainter.outerHexagonPath(size);

  @override
  bool shouldReclip(covariant WordFlashCardHexagonClipper oldClipper) => false;
}

class _CurvedBottomAppBarClipper extends CustomClipper<Path> {
  const _CurvedBottomAppBarClipper(this.appBarHeight);

  final double appBarHeight;

  @override
  Path getClip(Size size) => CurvedBottomShape().getOuterPath(
    Rect.fromLTWH(0, 0, size.width, appBarHeight),
  );

  @override
  bool shouldReclip(covariant _CurvedBottomAppBarClipper oldClipper) =>
      appBarHeight != oldClipper.appBarHeight;
}

class _WavyBottomAppBarClipper extends CustomClipper<Path> {
  const _WavyBottomAppBarClipper(this.appBarHeight);

  final double appBarHeight;

  @override
  Path getClip(Size size) => _wavyAppBarPath(size, appBarHeight);

  @override
  bool shouldReclip(covariant _WavyBottomAppBarClipper oldClipper) =>
      appBarHeight != oldClipper.appBarHeight;
}

Path _wavyAppBarPath(Size size, double appBarHeight) {
  const waveDepth = 24.0;
  final baseline = appBarHeight - 1;
  final path = Path()
    ..moveTo(0, 0)
    ..lineTo(size.width, 0)
    ..lineTo(size.width, baseline)
    ..quadraticBezierTo(size.width / 2, baseline + waveDepth * 2, 0, baseline);

  return path
    ..lineTo(0, 0)
    ..close();
}

class _AppBarGoldBorderPainter extends CustomPainter {
  const _AppBarGoldBorderPainter({
    required this.curvedBottom,
    this.wavyBottom = false,
    this.appBarHeight,
  });

  final bool curvedBottom;
  final bool wavyBottom;
  final double? appBarHeight;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    final paint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [
          Color(0xFF8C6223),
          Color(0xFFFFF3B0),
          Color(0xFFC59B38),
          Color(0xFFFFE680),
          Color(0xFF7A5218),
        ],
        stops: [0, 0.24, 0.5, 0.76, 1],
      ).createShader(Offset.zero & size)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    final waveHeight = appBarHeight;
    if (wavyBottom && waveHeight != null) {
      canvas.drawPath(_wavyAppBarPath(size, waveHeight), paint);
      return;
    }

    final y = size.height - 0.75;
    final path = Path()..moveTo(0, y);
    if (curvedBottom) {
      const cutoutRadius = 62.0;
      const controlPointDepth = 28.0;
      final center = size.width / 2;
      path
        ..lineTo(center - cutoutRadius, y)
        ..quadraticBezierTo(
          center,
          y + controlPointDepth,
          center + cutoutRadius,
          y,
        )
        ..lineTo(size.width, y);
    } else {
      path.lineTo(size.width, y);
    }

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _AppBarGoldBorderPainter oldDelegate) =>
      curvedBottom != oldDelegate.curvedBottom ||
      wavyBottom != oldDelegate.wavyBottom ||
      appBarHeight != oldDelegate.appBarHeight;
}

class _FrostedGoldBorderPainter extends CustomPainter {
  const _FrostedGoldBorderPainter(this.borderRadius);

  final BorderRadius borderRadius;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final bounds = Rect.fromLTWH(
      0.75,
      0.75,
      size.width - 1.5,
      size.height - 1.5,
    );
    final paint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [
          Color(0xFF8C6223),
          Color(0xFFFFF3B0),
          Color(0xFFC59B38),
          Color(0xFFFFE680),
          Color(0xFF7A5218),
        ],
        stops: [0, 0.24, 0.5, 0.76, 1],
      ).createShader(Offset.zero & size)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawRRect(borderRadius.toRRect(bounds), paint);
  }

  @override
  bool shouldRepaint(covariant _FrostedGoldBorderPainter oldDelegate) =>
      borderRadius != oldDelegate.borderRadius;
}
