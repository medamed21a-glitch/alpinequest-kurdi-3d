class TrackPoint {
  final double lat;
  final double lon;
  final double? elevation;
  final double? speed;
  final DateTime? timestamp;

  TrackPoint({
    required this.lat,
    required this.lon,
    this.elevation,
    this.speed,
    this.timestamp,
  });

  Map<String, dynamic> toJson() => {
    'lat': lat,
    'lon': lon,
    'elevation': elevation,
    'speed': speed,
    'timestamp': timestamp?.toIso8601String(),
  };

  factory TrackPoint.fromJson(Map<String, dynamic> json) => TrackPoint(
    lat: (json['lat'] as num).toDouble(),
    lon: (json['lon'] as num).toDouble(),
    elevation: (json['elevation'] as num?)?.toDouble(),
    speed: (json['speed'] as num?)?.toDouble(),
    timestamp: json['timestamp'] == null
        ? null
        : DateTime.parse(json['timestamp'] as String),
  );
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

  Map<String, dynamic> toJson() => {
    'name': name,
    'points': points.map((point) => point.toJson()).toList(),
    'startTime': startTime?.toIso8601String(),
    'endTime': endTime?.toIso8601String(),
  };

  factory Track.fromJson(Map<String, dynamic> json) => Track(
    name: json['name'] as String,
    points: (json['points'] as List<dynamic>)
        .map((point) => TrackPoint.fromJson(point as Map<String, dynamic>))
        .toList(),
    startTime: json['startTime'] == null
        ? null
        : DateTime.parse(json['startTime'] as String),
    endTime: json['endTime'] == null
        ? null
        : DateTime.parse(json['endTime'] as String),
  );
}
