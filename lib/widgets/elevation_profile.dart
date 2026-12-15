import 'package:flutter/material.dart';

class ElevationProfile extends StatelessWidget {
  final List<double?> elevations;

  const ElevationProfile({super.key, required this.elevations});

  @override
  Widget build(BuildContext context) {
    final values = elevations.whereType<double>().toList(growable: false);
    if (values.length < 2) return const SizedBox.shrink();
    return SizedBox(
      height: 64,
      width: double.infinity,
      child: CustomPaint(
        painter: _ElevationPainter(
          values,
          Theme.of(context).colorScheme.primary,
        ),
      ),
    );
  }
}

class _ElevationPainter extends CustomPainter {
  final List<double> values;
  final Color color;

  const _ElevationPainter(this.values, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final minimum = values.reduce((a, b) => a < b ? a : b);
    final maximum = values.reduce((a, b) => a > b ? a : b);
    final span = maximum - minimum;
    final path = Path();
    for (var index = 0; index < values.length; index++) {
      final x = size.width * index / (values.length - 1);
      final normalized = span == 0 ? 0.5 : (values[index] - minimum) / span;
      final y = size.height - (normalized * (size.height - 8)) - 4;
      if (index == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }

    final fillPath = Path.from(path)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      fillPath,
      Paint()
        ..color = color.withValues(alpha: 0.16)
        ..style = PaintingStyle.fill,
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(_ElevationPainter oldDelegate) =>
      oldDelegate.values != values || oldDelegate.color != color;
}
