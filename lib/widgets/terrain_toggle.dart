import 'package:flutter/material.dart';

import '../utils/localization.dart';

class TerrainToggle extends StatelessWidget {
  final bool value;
  final ValueChanged<bool> onChanged;

  const TerrainToggle({
    super.key,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return FilterChip(
      selected: value,
      label: Text(KurdishText.t('terrain')),
      avatar: const Icon(Icons.terrain),
      onSelected: onChanged,
    );
  }
}
