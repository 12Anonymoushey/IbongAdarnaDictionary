import 'dart:async';

import 'package:flutter/material.dart';

class AdarnaImageBackground extends StatefulWidget {
  const AdarnaImageBackground({super.key, this.child});

  static const String assetPath = 'assets/images/adarna_bg.webp';

  final Widget? child;

  @override
  State<AdarnaImageBackground> createState() => _AdarnaImageBackgroundState();
}

class _AdarnaImageBackgroundState extends State<AdarnaImageBackground> {
  bool _precacheStarted = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_precacheStarted) return;
    _precacheStarted = true;
    unawaited(
      precacheImage(
        const AssetImage(AdarnaImageBackground.assetPath),
        context,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(
          child: Image.asset(
            AdarnaImageBackground.assetPath,
            fit: BoxFit.cover,
            width: double.infinity,
            height: double.infinity,
            filterQuality: FilterQuality.low,
          ),
        ),
        ?widget.child,
      ],
    );
  }
}
