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
}
