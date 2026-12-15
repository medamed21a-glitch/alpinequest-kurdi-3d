import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../utils/localization.dart';

class CompassWidget extends StatelessWidget {
  final double? heading;
  final VoidCallback? onTap;

  const CompassWidget({super.key, required this.heading, this.onTap});

  @override
  Widget build(BuildContext context) {
    final degrees = heading ?? 0;
    return Material(
      color: const Color(0xE61A212B),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Container(
          width: 58,
          height: 58,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white70),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Transform.rotate(
                angle: -degrees * math.pi / 180,
                child: const Icon(
                  Icons.navigation,
                  color: Color(0xFFE74C3C),
                  size: 31,
                ),
              ),
              Positioned(
                bottom: 3,
                child: Text(
                  heading == null
                      ? KurdishText.t('north')
                      : '${degrees.round()}°',
                  style: const TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
