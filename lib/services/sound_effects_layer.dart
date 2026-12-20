import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import 'app_feedback.dart';
import 'sound_effects_service.dart';

class SoundScaffoldMessenger extends ScaffoldMessenger {
  const SoundScaffoldMessenger({super.key, required super.child});

  @override
  ScaffoldMessengerState createState() => _SoundScaffoldMessengerState();
}

class _SoundScaffoldMessengerState extends ScaffoldMessengerState {
  @override
  ScaffoldFeatureController<SnackBar, SnackBarClosedReason> showSnackBar(
    SnackBar snackBar, {
    AnimationStyle? snackBarAnimationStyle,
  }) {
    var soundPlayed = false;
    final pilakReward =
        snackBar.content.key == AppFeedback.pilakRewardSnackBarKey;
    final soundSnackBar = SnackBar(
      key: snackBar.key,
      content: snackBar.content,
      backgroundColor: snackBar.backgroundColor,
      elevation: snackBar.elevation,
      margin: snackBar.margin,
      padding: snackBar.padding,
      width: snackBar.width,
      shape: snackBar.shape,
      hitTestBehavior: snackBar.hitTestBehavior,
      behavior: snackBar.behavior,
      action: snackBar.action,
      actionOverflowThreshold: snackBar.actionOverflowThreshold,
      showCloseIcon: snackBar.showCloseIcon,
      closeIconColor: snackBar.closeIconColor,
      duration: snackBar.duration,
      persist: snackBar.persist,
      animation: snackBar.animation,
      dismissDirection: snackBar.dismissDirection,
      clipBehavior: snackBar.clipBehavior,
      onVisible: () {
        if (!soundPlayed) {
          soundPlayed = true;
          unawaited(
            SoundEffectsService.instance.playNotification(
              pilakReward: pilakReward,
            ),
          );
        }
        snackBar.onVisible?.call();
      },
    );
    return super.showSnackBar(
      soundSnackBar,
      snackBarAnimationStyle: snackBarAnimationStyle,
    );
  }
}

class SoundEffectsLayer extends StatefulWidget {
  const SoundEffectsLayer({super.key, required this.child});

  final Widget child;

  @override
  State<SoundEffectsLayer> createState() => _SoundEffectsLayerState();
}

class _SoundEffectsLayerState extends State<SoundEffectsLayer> {
  final Map<int, _PointerGesture> _pointerGestures = {};

  @override
  Widget build(BuildContext context) {
    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        if (notification is UserScrollNotification &&
            notification.direction != ScrollDirection.idle) {
          unawaited(SoundEffectsService.instance.playScroll());
        }
        return false;
      },
      child: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: _onPointerDown,
        onPointerMove: _onPointerMove,
        onPointerUp: _onPointerUp,
        onPointerCancel: (event) => _pointerGestures.remove(event.pointer),
        child: widget.child,
      ),
    );
  }

  void _onPointerDown(PointerDownEvent event) {
    if ((event.buttons & kPrimaryButton) == 0) return;
    _pointerGestures[event.pointer] = _PointerGesture(
      position: event.position,
      hasTapAction: _hasTapActionAt(event.position),
    );
  }

  void _onPointerMove(PointerMoveEvent event) {
    final gesture = _pointerGestures[event.pointer];
    if (gesture == null) return;
    if ((event.position - gesture.position).distance > kTouchSlop) {
      gesture.moved = true;
    }
  }

  void _onPointerUp(PointerUpEvent event) {
    final gesture = _pointerGestures.remove(event.pointer);
    if (gesture == null || gesture.moved || !gesture.hasTapAction) return;
    unawaited(SoundEffectsService.instance.playTap());
  }

  bool _hasTapActionAt(Offset globalPosition) {
    final renderObject = context.findRenderObject();
    if (renderObject is! RenderBox || !renderObject.hasSize) return false;
    final localPosition = renderObject.globalToLocal(globalPosition);
    if (!renderObject.size.contains(localPosition)) return false;

    final hitTestResult = BoxHitTestResult();
    renderObject.hitTest(hitTestResult, position: localPosition);
    return hitTestResult.path.any((entry) {
      final target = entry.target;
      return target is RenderSemanticsGestureHandler && target.onTap != null;
    });
  }
}

class _PointerGesture {
  _PointerGesture({required this.position, required this.hasTapAction});

  final Offset position;
  final bool hasTapAction;
  bool moved = false;
}
