import 'package:flutter/material.dart';
import '../theme/app_theme.dart';


class MiniTrendChart extends StatelessWidget {
  final List<String> labels;

  const MiniTrendChart({
    super.key,
    this.labels = const ['Explore', 'Assess', 'Choose', 'Prepare', 'Achieve'],
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 90,
          child: CustomPaint(
            painter: _TrendPainter(),
            child: Container(),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: labels
              .map((l) => Text(l, style: AppText.label.copyWith(fontSize: 12)))
              .toList(),
        ),
      ],
    );
  }
}

class _TrendPainter extends CustomPainter {
  // 0 = উপরে, 1 = নিচে — screenshot এর প্যাটার্ন অনুযায়ী
  final List<double> values = const [0.85, 0.55, 0.65, 0.25, 0.05];

  @override
  void paint(Canvas canvas, Size size) {
    final linePaint = Paint()
      ..color = AppColors.accent
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final dotPaint = Paint()..color = AppColors.accent;

    final points = <Offset>[];
    for (int i = 0; i < values.length; i++) {
      final dx = size.width * (i / (values.length - 1));
      final dy = size.height * values[i];
      points.add(Offset(dx, dy));
    }

    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (final p in points.skip(1)) {
      path.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(path, linePaint);

    for (int i = 0; i < points.length; i++) {
      final isLast = i == points.length - 1;
      canvas.drawCircle(points[i], isLast ? 6 : 4, dotPaint);
      if (isLast) {
        canvas.drawCircle(
          points[i],
          6,
          Paint()
            ..color = Colors.white
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
