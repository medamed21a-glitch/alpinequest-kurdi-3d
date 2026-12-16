import 'package:flutter/material.dart';

import '../utils/localization.dart';

class LayerPanel extends StatelessWidget {
  final double opacity;
  final double contrast;
  final double saturation;
  final double terrainExaggeration;
  final String mapStyle;
  final ValueChanged<double> onOpacityChanged;
  final ValueChanged<double> onContrastChanged;
  final ValueChanged<double> onSaturationChanged;
  final ValueChanged<double> onTerrainExaggerationChanged;
  final ValueChanged<String> onMapStyleChanged;

  const LayerPanel({
    super.key,
    required this.opacity,
    required this.contrast,
    required this.saturation,
    required this.terrainExaggeration,
    required this.mapStyle,
    required this.onOpacityChanged,
    required this.onContrastChanged,
    required this.onSaturationChanged,
    required this.onTerrainExaggerationChanged,
    required this.onMapStyleChanged,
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
            Row(
              children: [
                const Icon(Icons.layers_outlined),
                const SizedBox(width: 8),
                Text(
                  KurdishText.t('layers'),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              KurdishText.t('map_style'),
              style: Theme.of(context).textTheme.labelLarge,
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final style in const [
                  'topographic',
                  'satellite',
                  'hybrid',
                  'dark_map',
                ])
                  ChoiceChip(
                    label: Text(KurdishText.t(style)),
                    selected: mapStyle == style,
                    onSelected: (_) => onMapStyleChanged(style),
                  ),
              ],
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
              min: 1,
              max: 2.5,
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
    double min = 0,
    double max = 1,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '$label: ${max <= 1 ? '${(value * 100).round()}%' : '${value.toStringAsFixed(1)}x'}',
        ),
        Slider(
          value: value.clamp(min, max).toDouble(),
          min: min,
          max: max,
          onChanged: onChanged,
        ),
      ],
    );
  }
}
