class TrackPoint {
  final double lat;
  final double lon;
  final double? elevation;

  TrackPoint({required this.lat, required this.lon, this.elevation});
}

class Track {
  final String name;
  final List<TrackPoint> points;

  Track({required this.name, required this.points});
}