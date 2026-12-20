import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

class LocalOrAssetImage extends StatelessWidget {
  const LocalOrAssetImage({
    super.key,
    required this.path,
    required this.fit,
    required this.errorBuilder,
    this.cacheWidth,
    this.alignment = Alignment.center,
  });

  final String path;
  final BoxFit fit;
  final WidgetBuilder errorBuilder;
  final int? cacheWidth;
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) {
    final isLocalFile =
        !kIsWeb && !path.startsWith('assets/') && File(path).existsSync();
    final image = isLocalFile
        ? Image.file(
            File(path),
            fit: fit,
            cacheWidth: cacheWidth,
            alignment: alignment,
            errorBuilder: (context, error, stackTrace) => errorBuilder(context),
          )
        : Image.asset(
            path,
            fit: fit,
            cacheWidth: cacheWidth,
            alignment: alignment,
            errorBuilder: (context, error, stackTrace) => errorBuilder(context),
          );
    return image;
  }
}
