class AppSettings {
  final String localeCode;
  final bool metric;
  final bool terrainEnabled;
  final bool hillshadeEnabled;
  final bool threeDimensional;
  final String mapStyle;
  final double opacity;
  final double contrast;
  final double saturation;
  final double terrainExaggeration;

  const AppSettings({
    this.localeCode = 'kmr',
    this.metric = true,
    this.terrainEnabled = true,
    this.hillshadeEnabled = true,
    this.threeDimensional = true,
    this.mapStyle = 'topographic',
    this.opacity = 1,
    this.contrast = 0.5,
    this.saturation = 0.5,
    this.terrainExaggeration = 1.5,
  });

  Map<String, dynamic> toJson() => {
    'localeCode': localeCode,
    'metric': metric,
    'terrainEnabled': terrainEnabled,
    'hillshadeEnabled': hillshadeEnabled,
    'threeDimensional': threeDimensional,
    'mapStyle': mapStyle,
    'opacity': opacity,
    'contrast': contrast,
    'saturation': saturation,
    'terrainExaggeration': terrainExaggeration,
  };

  factory AppSettings.fromJson(Map<String, dynamic> json) => AppSettings(
    localeCode: json['localeCode'] as String? ?? 'kmr',
    metric: json['metric'] as bool? ?? true,
    terrainEnabled: json['terrainEnabled'] as bool? ?? true,
    hillshadeEnabled: json['hillshadeEnabled'] as bool? ?? true,
    threeDimensional: json['threeDimensional'] as bool? ?? true,
    mapStyle: _validMapStyle(
      json['mapStyle'] as String? ??
          ((json['satellite'] as bool? ?? false)
              ? 'satellite'
              : 'topographic'),
    ),
    opacity: ((json['opacity'] as num?)?.toDouble() ?? 1)
        .clamp(0.0, 1.0)
        .toDouble(),
    contrast: ((json['contrast'] as num?)?.toDouble() ?? 0.5)
        .clamp(0.0, 1.0)
        .toDouble(),
    saturation: ((json['saturation'] as num?)?.toDouble() ?? 0.5)
        .clamp(0.0, 1.0)
        .toDouble(),
    terrainExaggeration:
        ((json['terrainExaggeration'] as num?)?.toDouble() ?? 1.5)
            .clamp(1.0, 2.5)
            .toDouble(),
  );

  static String _validMapStyle(String value) =>
      const {'topographic', 'satellite', 'hybrid', 'dark_map'}.contains(value)
      ? value
      : 'topographic';
}
