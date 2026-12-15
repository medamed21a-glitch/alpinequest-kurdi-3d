import 'waypoint.dart';

class MapRoute {
  final String name;
  final List<Waypoint> waypoints;

  const MapRoute({required this.name, required this.waypoints});

  MapRoute copyWith({String? name, List<Waypoint>? waypoints}) {
    return MapRoute(
      name: name ?? this.name,
      waypoints: waypoints ?? this.waypoints,
    );
  }

  Map<String, dynamic> toJson() => {
    'name': name,
    'waypoints': waypoints.map((point) => point.toJson()).toList(),
  };

  factory MapRoute.fromJson(Map<String, dynamic> json) => MapRoute(
    name: json['name'] as String,
    waypoints: (json['waypoints'] as List<dynamic>)
        .map((point) => Waypoint.fromJson(point as Map<String, dynamic>))
        .toList(),
  );
}
