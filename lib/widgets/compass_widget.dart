import 'dart:math' as math;

import 'package:flutter/material.dart';

class CompassWidget extends StatelessWidget {
  final double? heading;

  const CompassWidget({super.key, required this.heading});

  @override
  Widget build(BuildContext context) {
    final degrees = heading ?? 0;
    return Container(
      width: 56,
      height: 56,
      decoration: BoxDecoration(
        color: Colors.black54,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white70),
      ),
      child: Transform.rotate(
        angle: -degrees * math.pi / 180,
        child: const Icon(
          Icons.navigation,
          color: Colors.redAccent,
          size: 34,
        ),
      ),
    );
  }
}
