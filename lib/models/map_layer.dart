class MapLayerConfig {
  final String id;
  final String name;
  final bool visible;
  final double opacity;
  final double contrast;
  final double saturation;

  const MapLayerConfig({
    required this.id,
    required this.name,
    this.visible = true,
    this.opacity = 1,
    this.contrast = 1,
    this.saturation = 1,
  });

  MapLayerConfig copyWith({
    bool? visible,
    double? opacity,
    double? contrast,
    double? saturation,
  }) {
    return MapLayerConfig(
      id: id,
      name: name,
      visible: visible ?? this.visible,
      opacity: opacity ?? this.opacity,
      contrast: contrast ?? this.contrast,
      saturation: saturation ?? this.saturation,
    );
  }
}
