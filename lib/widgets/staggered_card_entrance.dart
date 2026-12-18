import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

class StaggeredCardEntrance extends StatefulWidget {
  const StaggeredCardEntrance({
    super.key,
    required this.index,
    required this.child,
  }) : assert(index >= 0);

  final int index;
  final Widget child;

  @override
  State<StaggeredCardEntrance> createState() => _StaggeredCardEntranceState();
}

class _StaggeredCardEntranceState extends State<StaggeredCardEntrance>
    with SingleTickerProviderStateMixin {
  static const _entryVisibilityThreshold = 0.25;
  static const _exitVisibilityThreshold = 0.15;
  static const _entryStagger = Duration(milliseconds: 35);

  late final AnimationController _controller;
  late final Animation<double> _animation;
  late final Animation<Offset> _slide;
  ScrollPosition? _scrollPosition;
  Timer? _entryDelay;
  var _isVisible = false;
  var _visibilityCheckScheduled = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
      reverseDuration: const Duration(milliseconds: 350),
    );
    _animation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    _slide = Tween<Offset>(
      begin: const Offset(0, 0.06),
      end: Offset.zero,
    ).animate(_animation);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final position = Scrollable.maybeOf(context)?.position;
    if (identical(position, _scrollPosition)) return;
    _scrollPosition?.removeListener(_scheduleVisibilityCheck);
    _scrollPosition = position;
    _scrollPosition?.addListener(_scheduleVisibilityCheck);
    _scheduleVisibilityCheck();
  }

  void _scheduleVisibilityCheck() {
    if (_visibilityCheckScheduled) return;
    _visibilityCheckScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _visibilityCheckScheduled = false;
      if (mounted) _updateVisibility();
    });
  }

  void _updateVisibility() {
    final renderObject = context.findRenderObject();
    if (renderObject is! RenderBox || !renderObject.hasSize) return;
    final viewport = RenderAbstractViewport.of(renderObject);
    final cardRect =
        renderObject.localToGlobal(Offset.zero) & renderObject.size;
    final viewportRect = MatrixUtils.transformRect(
      viewport.getTransformTo(null),
      viewport.paintBounds,
    );
    final visibleHeight = math.max(
      0.0,
      math.min(cardRect.bottom, viewportRect.bottom) -
          math.max(cardRect.top, viewportRect.top),
    );
    final visibleWidth = math.max(
      0.0,
      math.min(cardRect.right, viewportRect.right) -
          math.max(cardRect.left, viewportRect.left),
    );
    final visibleFraction = cardRect.width == 0 || cardRect.height == 0
        ? 0.0
        : visibleWidth * visibleHeight / (cardRect.width * cardRect.height);

    if (!_isVisible && visibleFraction >= _entryVisibilityThreshold) {
      _showCard();
    } else if (_isVisible && visibleFraction <= _exitVisibilityThreshold) {
      _hideCard();
    }
  }

  void _showCard() {
    _isVisible = true;
    setState(() {});
    _entryDelay?.cancel();
    if (widget.index == 0) {
      _controller.forward();
      return;
    }
    _entryDelay = Timer(
      Duration(milliseconds: _entryStagger.inMilliseconds * widget.index),
      () {
        if (mounted && _isVisible) _controller.forward();
      },
    );
  }

  void _hideCard() {
    _isVisible = false;
    setState(() {});
    _entryDelay?.cancel();
    _controller.reverse();
  }

  @override
  void dispose() {
    _scrollPosition?.removeListener(_scheduleVisibilityCheck);
    _entryDelay?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      excluding: !_isVisible,
      child: IgnorePointer(
        ignoring: !_isVisible,
        child: FadeTransition(
          opacity: _animation,
          child: SlideTransition(position: _slide, child: widget.child),
        ),
      ),
    );
  }
}
