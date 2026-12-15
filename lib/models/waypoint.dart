class Waypoint {
  final double lat;
  final double lon;
  final String name;
  final String? description;

  Waypoint({
    required this.lat,
    required this.lon,
    required this.name,
    this.description,
  });

  Waypoint copyWith({
    double? lat,
    double? lon,
    String? name,
    String? description,
  }) {
    return Waypoint(
      lat: lat ?? this.lat,
      lon: lon ?? this.lon,
      name: name ?? this.name,
      description: description ?? this.description,
    );
  }
}
