import 'package:flutter/material.dart';

import '../app/themes/app_colors.dart';

class PilakIcon extends StatelessWidget {
  const PilakIcon({super.key, this.size = 20});

  final double size;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: const CustomPaint(painter: _PilakIconPainter()),
      ),
    );
  }
}

class _PilakIconPainter extends CustomPainter {
  const _PilakIconPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24, size.height / 24);

    final center = const Offset(12, 12);
    final coinBounds = Rect.fromCircle(center: center, radius: 10.25);
    canvas.drawCircle(
      center,
      10.25,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFF3B0), AppColors.gold, Color(0xFFFFD166)],
        ).createShader(coinBounds),
    );
    canvas.drawCircle(
      center,
      10.25,
      Paint()
        ..color = AppColors.darkBrown
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );
    canvas.drawCircle(
      center,
      8.15,
      Paint()
        ..color = const Color(0xFFFFF3B0)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.7,
    );

    final feather = Path()
      ..moveTo(8.1, 17.2)
      ..cubicTo(5.8, 13.3, 6.4, 7.7, 16.9, 5.2)
      ..cubicTo(16.2, 11.4, 13.6, 15.1, 8.1, 17.2)
      ..close();
    canvas.drawPath(feather, Paint()..color = AppColors.sapphire);
    final shaft = Path()
      ..moveTo(8.1, 17.2)
      ..cubicTo(10.4, 13.1, 13.3, 9.1, 16.1, 6.1);
    canvas.drawPath(
      shaft,
      Paint()
        ..color = const Color(0xFFFFF3B0)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9
        ..strokeCap = StrokeCap.round,
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _PilakIconPainter oldDelegate) => false;
}
