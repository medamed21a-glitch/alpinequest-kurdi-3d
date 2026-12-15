class TrackPoint {
  final double lat;
  final double lon;
  final double? elevation;
  final DateTime? timestamp;

  TrackPoint({
    required this.lat,
    required this.lon,
    this.elevation,
    this.timestamp,
  });
}

class Track {
  final String name;
  final List<TrackPoint> points;
  final DateTime? startTime;
  final DateTime? endTime;

  Track({
    required this.name,
    required this.points,
    this.startTime,
    this.endTime,
  });
}
