import 'dart:math' as math;

import 'package:flutter/material.dart';

class KabanataCardBorderPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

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
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final flourishSize = math.min(
      30.0,
      math.min(size.width, size.height) * 0.16,
    );
    final inset = flourishSize * 0.24 + paint.strokeWidth / 2;
    final border = Path()
      ..moveTo(inset + flourishSize, inset)
      ..lineTo(size.width - inset - flourishSize, inset)
      ..moveTo(size.width - inset, inset + flourishSize)
      ..lineTo(size.width - inset, size.height - inset - flourishSize)
      ..moveTo(size.width - inset - flourishSize, size.height - inset)
      ..lineTo(inset + flourishSize, size.height - inset)
      ..moveTo(inset, size.height - inset - flourishSize)
      ..lineTo(inset, inset + flourishSize);
    canvas.drawPath(border, paint);

    final cornerFlourish = Path()
      ..moveTo(flourishSize, 0)
      ..lineTo(flourishSize * 0.62, 0)
      ..cubicTo(
        flourishSize * 0.4,
        0,
        flourishSize * 0.44,
        -flourishSize * 0.2,
        flourishSize * 0.22,
        -flourishSize * 0.2,
      )
      ..cubicTo(
        -flourishSize * 0.02,
        -flourishSize * 0.2,
        -flourishSize * 0.02,
        flourishSize * 0.12,
        flourishSize * 0.22,
        flourishSize * 0.12,
      )
      ..cubicTo(
        flourishSize * 0.4,
        flourishSize * 0.12,
        flourishSize * 0.4,
        -flourishSize * 0.04,
        flourishSize * 0.24,
        -flourishSize * 0.04,
      )
      ..cubicTo(
        flourishSize * 0.16,
        -flourishSize * 0.04,
        flourishSize * 0.16,
        flourishSize * 0.04,
        flourishSize * 0.23,
        flourishSize * 0.04,
      )
      ..cubicTo(
        flourishSize * 0.38,
        flourishSize * 0.04,
        flourishSize * 0.43,
        0,
        flourishSize * 0.62,
        0,
      )
      ..lineTo(flourishSize, 0)
      ..moveTo(0, flourishSize)
      ..lineTo(0, flourishSize * 0.62)
      ..cubicTo(
        0,
        flourishSize * 0.4,
        -flourishSize * 0.2,
        flourishSize * 0.44,
        -flourishSize * 0.2,
        flourishSize * 0.22,
      )
      ..cubicTo(
        -flourishSize * 0.2,
        -flourishSize * 0.02,
        flourishSize * 0.12,
        -flourishSize * 0.02,
        flourishSize * 0.12,
        flourishSize * 0.22,
      )
      ..cubicTo(
        flourishSize * 0.12,
        flourishSize * 0.4,
        -flourishSize * 0.04,
        flourishSize * 0.4,
        -flourishSize * 0.04,
        flourishSize * 0.24,
      )
      ..cubicTo(
        -flourishSize * 0.04,
        flourishSize * 0.16,
        flourishSize * 0.04,
        flourishSize * 0.16,
        flourishSize * 0.04,
        flourishSize * 0.23,
      )
      ..cubicTo(
        flourishSize * 0.04,
        flourishSize * 0.38,
        0,
        flourishSize * 0.43,
        0,
        flourishSize * 0.62,
      )
      ..lineTo(0, flourishSize)
      ..moveTo(flourishSize * 0.16, flourishSize * 0.17)
      ..cubicTo(
        flourishSize * 0.34,
        flourishSize * 0.13,
        flourishSize * 0.39,
        flourishSize * 0.31,
        flourishSize * 0.27,
        flourishSize * 0.39,
      )
      ..cubicTo(
        flourishSize * 0.15,
        flourishSize * 0.47,
        flourishSize * 0.05,
        flourishSize * 0.37,
        flourishSize * 0.14,
        flourishSize * 0.29,
      )
      ..cubicTo(
        flourishSize * 0.21,
        flourishSize * 0.23,
        flourishSize * 0.28,
        flourishSize * 0.31,
        flourishSize * 0.22,
        flourishSize * 0.34,
      );

    final corners = [
      (Offset(inset, inset), 1.0, 1.0),
      (Offset(size.width - inset, inset), -1.0, 1.0),
      (Offset(inset, size.height - inset), 1.0, -1.0),
      (Offset(size.width - inset, size.height - inset), -1.0, -1.0),
    ];
    for (final (origin, scaleX, scaleY) in corners) {
      canvas
        ..save()
        ..translate(origin.dx, origin.dy)
        ..scale(scaleX, scaleY)
        ..drawPath(cornerFlourish, paint)
        ..restore();
    }
  }

  @override
  bool shouldRepaint(covariant KabanataCardBorderPainter oldDelegate) => false;
}
