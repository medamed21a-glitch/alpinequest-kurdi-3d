import 'dart:convert';
import 'dart:io';

import '../models/track.dart';
import '../models/waypoint.dart';
import '../utils/localization.dart';

class GpxData {
  final List<Waypoint> waypoints;
  final List<Track> tracks;

  const GpxData({required this.waypoints, required this.tracks});
}

class GpxService {
  static Future<GpxData> parseFile(File file) async {
    final content = await file.readAsString();
    final lowerName = file.path.toLowerCase();

    if (lowerName.endsWith('.gpx')) {
      return _parseSimpleXml(content);
    }

    if (lowerName.endsWith('.kml') || lowerName.endsWith('.geojson')) {
      return _parseKmlOrGeoJson(content);
    }
    if (lowerName.endsWith('.csv')) {
      return GpxData(waypoints: _parseCsv(content), tracks: const []);
    }
    return GpxData(
      waypoints: _parseSimpleXml(content).waypoints,
      tracks: const [],
    );
  }

  static GpxData _parseSimpleXml(String content) {
    final waypoints = <Waypoint>[];
    final tracks = <Track>[];

    final waypointMatches = RegExp(
      r'<wpt\b[^>]*lat="([^"]+)"[^>]*lon="([^"]+)"[^>]*>([\s\S]*?)</wpt>',
      caseSensitive: false,
    ).allMatches(content);
    for (final match in waypointMatches) {
      final body = match.group(3) ?? '';
      waypoints.add(
        Waypoint(
          lat: double.parse(match.group(1)!),
          lon: double.parse(match.group(2)!),
          name: _tagValue(body, 'name') ?? KurdishText.t('unnamed'),
          description: _tagValue(body, 'desc'),
        ),
      );
    }

    final trackMatches = RegExp(
      r'<trk\b[^>]*>([\s\S]*?)</trk>',
      caseSensitive: false,
    ).allMatches(content);
    for (final match in trackMatches) {
      final body = match.group(1) ?? '';
      final points = <TrackPoint>[];
      final pointMatches = RegExp(
        r'<trkpt\b[^>]*lat="([^"]+)"[^>]*lon="([^"]+)"[^>]*>([\s\S]*?)</trkpt>',
        caseSensitive: false,
      ).allMatches(body);
      for (final pointMatch in pointMatches) {
        final pointBody = pointMatch.group(3) ?? '';
        final elevationText = _tagValue(pointBody, 'ele');
        points.add(
          TrackPoint(
            lat: double.parse(pointMatch.group(1)!),
            lon: double.parse(pointMatch.group(2)!),
            elevation: elevationText == null
                ? null
                : double.tryParse(elevationText),
          ),
        );
      }
      tracks.add(
        Track(
          name: _tagValue(body, 'name') ?? KurdishText.t('unnamed_track'),
          points: points,
        ),
      );
    }
    final routeMatches = RegExp(
      r'<rte\b[^>]*>([\s\S]*?)</rte>',
      caseSensitive: false,
    ).allMatches(content);
    for (final match in routeMatches) {
      final body = match.group(1) ?? '';
      final points = <TrackPoint>[];
      final pointMatches = RegExp(
        r'<rtept\b[^>]*lat="([^"]+)"[^>]*lon="([^"]+)"[^>]*>',
        caseSensitive: false,
      ).allMatches(body);
      for (final point in pointMatches) {
        final latitude = double.tryParse(point.group(1)!);
        final longitude = double.tryParse(point.group(2)!);
        if (latitude != null && longitude != null) {
          points.add(TrackPoint(lat: latitude, lon: longitude));
        }
      }
      if (points.length > 1) {
        tracks.add(
          Track(
            name: _tagValue(body, 'name') ?? KurdishText.t('routes'),
            points: points,
          ),
        );
      }
    }
    return GpxData(waypoints: waypoints, tracks: tracks);
  }

  static GpxData _parseKmlOrGeoJson(String content) {
    final waypoints = <Waypoint>[];
    final tracks = <Track>[];
    if (content.trimLeft().startsWith('{')) {
      final decoded = jsonDecode(content);
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('GeoJSON root must be an object.');
      }
      final features = decoded['type'] == 'FeatureCollection'
          ? decoded['features'] as List<dynamic>? ?? const []
          : [decoded];
      var index = 1;
      for (final item in features) {
        if (item is! Map<String, dynamic>) continue;
        final feature = item['type'] == 'Feature' ? item : null;
        final geometry =
            feature?['geometry'] as Map<String, dynamic>? ?? item;
        if (geometry == null) continue;
        final properties =
            feature?['properties'] as Map<String, dynamic>? ?? const {};
        final name =
            properties['name'] as String? ??
            '${KurdishText.t('waypoints')} $index';
        final coordinates = geometry['coordinates'];
        switch (geometry['type']) {
          case 'Point':
            final point = _geoJsonPoint(coordinates);
            if (point != null) {
              waypoints.add(
                Waypoint(lat: point.lat, lon: point.lon, name: name),
              );
            }
            break;
          case 'LineString':
            final points = _geoJsonLine(coordinates);
            if (points.length > 1) tracks.add(Track(name: name, points: points));
            break;
          case 'MultiLineString':
            if (coordinates is List<dynamic>) {
              for (final line in coordinates) {
                final points = _geoJsonLine(line);
                if (points.length > 1) {
                  tracks.add(
                    Track(name: '$name ${tracks.length + 1}', points: points),
                  );
                }
              }
              break;
            }
        }
        index++;
      }
      return GpxData(waypoints: waypoints, tracks: tracks);
    }

    final placemarks = RegExp(
      r'<Placemark\b[\s\S]*?</Placemark>',
      caseSensitive: false,
    ).allMatches(content);
    var index = 1;
    for (final placemark in placemarks) {
      final body = placemark.group(0)!;
      final name =
          _tagValue(body, 'name') ?? '${KurdishText.t('waypoints')} $index';
      final lineCoordinates = RegExp(
        r'<LineString\b[\s\S]*?<coordinates>([\s\S]*?)</coordinates>',
        caseSensitive: false,
      ).firstMatch(body)?.group(1);
      if (lineCoordinates != null) {
        final points = _coordinateLine(lineCoordinates);
        if (points.length > 1) tracks.add(Track(name: name, points: points));
        index++;
        continue;
      }
      final coordinate = _tagValue(body, 'coordinates');
      if (coordinate != null) {
        final first = coordinate.trim().split(RegExp(r'\s+')).first;
        final values = first.split(',');
        if (values.length >= 2) {
          final lon = double.tryParse(values[0]);
          final lat = double.tryParse(values[1]);
          if (lon != null && lat != null) {
            waypoints.add(Waypoint(lat: lat, lon: lon, name: name));
          }
        }
      }
      index++;
    }
    return GpxData(waypoints: waypoints, tracks: tracks);
  }

  static TrackPoint? _geoJsonPoint(Object? value) {
    if (value is! List || value.length < 2) return null;
    final longitude = value[0];
    final latitude = value[1];
    if (longitude is! num || latitude is! num) return null;
    return TrackPoint(lat: latitude.toDouble(), lon: longitude.toDouble());
  }

  static List<TrackPoint> _geoJsonLine(Object? value) {
    if (value is! List) return [];
    return value.map(_geoJsonPoint).whereType<TrackPoint>().toList();
  }

  static List<TrackPoint> _coordinateLine(String coordinates) {
    final result = <TrackPoint>[];
    for (final coordinate in coordinates.trim().split(RegExp(r'\s+'))) {
      final parts = coordinate.split(',');
      if (parts.length < 2) continue;
      final longitude = double.tryParse(parts[0]);
      final latitude = double.tryParse(parts[1]);
      if (longitude == null || latitude == null) continue;
      result.add(TrackPoint(lat: latitude, lon: longitude));
    }
    return result;
  }

  static List<Waypoint> _parseCsv(String content) {
    final result = <Waypoint>[];
    final lines = content
        .split(RegExp(r'\r?\n'))
        .where((line) => line.trim().isNotEmpty)
        .toList();
    for (var i = 1; i < lines.length; i++) {
      final parts = lines[i].split(',');
      if (parts.length < 2) continue;
      final lat = double.tryParse(parts[0].trim());
      final lon = double.tryParse(parts[1].trim());
      if (lat == null || lon == null) continue;
      result.add(
        Waypoint(
          lat: lat,
          lon: lon,
          name: parts.length > 2
              ? parts[2].trim()
              : '${KurdishText.t('waypoints')} ${i + 1}',
          description: parts.length > 3 ? parts[3].trim() : null,
        ),
      );
    }
    return result;
  }

  static String? _tagValue(String body, String tag) {
    final match = RegExp(
      '<$tag(?:\\b[^>]*)>([^<]*)</$tag>',
      caseSensitive: false,
    ).firstMatch(body);
    return match?.group(1)?.trim();
  }

  static String toGpx(List<Waypoint> waypoints, List<Track> tracks) {
    final buffer = StringBuffer(
      '<?xml version="1.0" encoding="UTF-8"?>\n'
      '<gpx version="1.1" creator="AlpineQuest Kurdî 3D">\n',
    );
    for (final waypoint in waypoints) {
      buffer.writeln(
        '<wpt lat="${waypoint.lat}" lon="${waypoint.lon}"><name>${_escapeXml(waypoint.name)}</name>'
        '<desc>${_escapeXml(waypoint.description ?? '')}</desc></wpt>',
      );
    }
    for (final track in tracks) {
      buffer.writeln('<trk><name>${_escapeXml(track.name)}</name><trkseg>');
      for (final point in track.points) {
        buffer.write('<trkpt lat="${point.lat}" lon="${point.lon}">');
        if (point.elevation != null) {
          buffer.write('<ele>${point.elevation}</ele>');
        }
        if (point.timestamp != null) {
          buffer.write(
            '<time>${point.timestamp!.toUtc().toIso8601String()}</time>',
          );
        }
        buffer.writeln('</trkpt>');
      }
      buffer.writeln('</trkseg></trk>');
    }
    buffer.write('</gpx>');
    return buffer.toString();
  }

  static String toKml(List<Waypoint> waypoints, {List<Track> tracks = const []}) {
    final buffer = StringBuffer(
      '<?xml version="1.0" encoding="UTF-8"?>\n'
      '<kml xmlns="http://www.opengis.net/kml/2.2"><Document>',
    );
    for (final waypoint in waypoints) {
      buffer.writeln(
        '<Placemark><name>${_escapeXml(waypoint.name)}</name>'
        '<description>${_escapeXml(waypoint.description ?? '')}</description>'
        '<Point><coordinates>${waypoint.lon},${waypoint.lat}</coordinates></Point></Placemark>',
      );
    }
    for (final track in tracks) {
      if (track.points.length < 2) continue;
      final coordinates = track.points
          .map((point) => '${point.lon},${point.lat}')
          .join(' ');
      buffer.writeln(
        '<Placemark><name>${_escapeXml(track.name)}</name>'
        '<LineString><coordinates>$coordinates</coordinates></LineString></Placemark>',
      );
    }
    buffer.write('</Document></kml>');
    return buffer.toString();
  }

  static String toGeoJson(List<Waypoint> waypoints, List<Track> tracks) {
    final features = <Map<String, dynamic>>[
      ...waypoints.map(
        (waypoint) => {
          'type': 'Feature',
          'properties': {
            'name': waypoint.name,
            'description': waypoint.description,
            'icon': waypoint.icon,
            'color': waypoint.color,
          },
          'geometry': {
            'type': 'Point',
            'coordinates': [waypoint.lon, waypoint.lat],
          },
        },
      ),
      ...tracks.where((track) => track.points.length > 1).map(
        (track) => {
          'type': 'Feature',
          'properties': {'name': track.name},
          'geometry': {
            'type': 'LineString',
            'coordinates': track.points
                .map((point) => [point.lon, point.lat])
                .toList(),
          },
        },
      ),
    ];
    return jsonEncode({'type': 'FeatureCollection', 'features': features});
  }

  static String toCsv(List<Waypoint> waypoints) {
    final buffer = StringBuffer('latitude,longitude,name,description\n');
    for (final waypoint in waypoints) {
      buffer.writeln(
        '${waypoint.lat},${waypoint.lon},${_csv(waypoint.name)},${_csv(waypoint.description ?? '')}',
      );
    }
    return buffer.toString();
  }

  static String _escapeXml(String value) => value
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;')
      .replaceAll("'", '&apos;');

  static String _csv(String value) =>
      value.contains(',') || value.contains('"') || value.contains('\n')
      ? '"${value.replaceAll('"', '""')}"'
      : value;
}
