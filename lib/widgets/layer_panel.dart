import 'package:flutter/material.dart';

import '../utils/localization.dart';

class LayerPanel extends StatelessWidget {
  final double opacity;
  final double contrast;
  final double saturation;
  final double terrainExaggeration;
  final ValueChanged<double> onOpacityChanged;
  final ValueChanged<double> onContrastChanged;
  final ValueChanged<double> onSaturationChanged;
  final ValueChanged<double> onTerrainExaggerationChanged;

  const LayerPanel({
    super.key,
    required this.opacity,
    required this.contrast,
    required this.saturation,
    required this.terrainExaggeration,
    required this.onOpacityChanged,
    required this.onContrastChanged,
    required this.onSaturationChanged,
    required this.onTerrainExaggerationChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.all(12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              KurdishText.t('layers'),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            _slider(KurdishText.t('opacity'), opacity, onOpacityChanged),
            _slider(KurdishText.t('contrast'), contrast, onContrastChanged),
            _slider(
              KurdishText.t('saturation'),
              saturation,
              onSaturationChanged,
            ),
            _slider(
              KurdishText.t('terrain'),
              terrainExaggeration,
              onTerrainExaggerationChanged,
              max: 3,
            ),
          ],
        ),
      ),
    );
  }

  Widget _slider(
    String label,
    double value,
    ValueChanged<double> onChanged, {
    double max = 1,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('$label: ${value.toStringAsFixed(2)}'),
        Slider(value: value.clamp(0.0, max), max: max, onChanged: onChanged),
      ],
    );
  }
}
