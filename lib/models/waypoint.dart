class Waypoint {
  final double lat;
  final double lon;
  final String name;
  final String? description;
  final String icon;
  final String color;

  Waypoint({
    required this.lat,
    required this.lon,
    required this.name,
    this.description,
    this.icon = 'place',
    this.color = '#E74C3C',
  });

  Waypoint copyWith({
    double? lat,
    double? lon,
    String? name,
    String? description,
    String? icon,
    String? color,
  }) {
    return Waypoint(
      lat: lat ?? this.lat,
      lon: lon ?? this.lon,
      name: name ?? this.name,
      description: description ?? this.description,
      icon: icon ?? this.icon,
      color: color ?? this.color,
    );
  }

  Map<String, dynamic> toJson() => {
    'lat': lat,
    'lon': lon,
    'name': name,
    'description': description,
    'icon': icon,
    'color': color,
  };

  factory Waypoint.fromJson(Map<String, dynamic> json) => Waypoint(
    lat: (json['lat'] as num).toDouble(),
    lon: (json['lon'] as num).toDouble(),
    name: json['name'] as String,
    description: json['description'] as String?,
    icon: json['icon'] as String? ?? 'place',
    color: json['color'] as String? ?? '#E74C3C',
  );
}
