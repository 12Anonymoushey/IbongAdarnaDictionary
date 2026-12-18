import 'package:flutter/material.dart';

class WordFlashCardBorderPainter extends CustomPainter {
  WordFlashCardBorderPainter({this.backgroundColor});

  final Color? backgroundColor;

  static Path outerHexagonPath(Size size) => _hexagonPath(size, 1.2);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    const outerInset = 1.2;
    final lineSpacing = size.shortestSide < 25 ? size.shortestSide * 0.2 : 5.0;
    final innerInset = outerInset + lineSpacing;
    if (size.width <= innerInset * 2 || size.height <= innerInset * 2) return;

    final outerPath = _hexagonPath(size, outerInset);
    final fillColor = backgroundColor;
    if (fillColor != null) {
      final fillPaint = Paint()
        ..color = fillColor
        ..style = PaintingStyle.fill;
      canvas.drawPath(outerPath, fillPaint);
    }

    final paint = Paint()
      ..shader = const LinearGradient(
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
      ).createShader(Offset.zero & size)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..strokeJoin = StrokeJoin.miter;

    canvas
      ..drawPath(outerPath, paint)
      ..drawPath(_hexagonPath(size, innerInset), paint);

    final centerX = size.width / 2;
    final apexAccents = Path()
      ..moveTo(centerX - 3, innerInset + 2.5)
      ..lineTo(centerX, outerInset - 0.2)
      ..lineTo(centerX + 3, innerInset + 2.5)
      ..moveTo(centerX - 3, size.height - innerInset - 2.5)
      ..lineTo(centerX, size.height - outerInset + 0.2)
      ..lineTo(centerX + 3, size.height - innerInset - 2.5);
    canvas.drawPath(apexAccents, paint);
  }

  @override
  bool shouldRepaint(covariant WordFlashCardBorderPainter oldDelegate) =>
      backgroundColor != oldDelegate.backgroundColor;
}

Path _hexagonPath(Size size, double inset) {
  final height = size.height - inset * 2;
  final centerX = size.width / 2;
  final shoulderY = height * 0.24;
  return Path()
    ..moveTo(centerX, inset)
    ..lineTo(size.width - inset, inset + shoulderY)
    ..lineTo(size.width - inset, size.height - inset - shoulderY)
    ..lineTo(centerX, size.height - inset)
    ..lineTo(inset, size.height - inset - shoulderY)
    ..lineTo(inset, inset + shoulderY)
    ..close();
}
