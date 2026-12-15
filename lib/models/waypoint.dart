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
}