import 'dart:io';

import 'package:geoxml/geoxml.dart';

import '../models/track.dart';
import '../models/waypoint.dart';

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
      try {
        final geoXml = GeoXml();
        final gpx = geoXml.parseGpx(content);
        final waypoints = gpx.waypoints
            .map((w) => Waypoint(
                  lat: w.point.latitude,
                  lon: w.point.longitude,
                  name: w.name ?? 'Bê nav',
                  description: w.description,
                ))
            .toList();
        final tracks = gpx.tracks
            .map((t) => Track(
                  name: t.name ?? 'Şopê bê nav',
                  points: t.segments
                      .expand((segment) => segment.points)
                      .map((point) => TrackPoint(
                            lat: point.point.latitude,
                            lon: point.point.longitude,
                            elevation: point.elevation,
                          ))
                      .toList(),
                ))
            .toList();
        return GpxData(waypoints: waypoints, tracks: tracks);
      } catch (_) {
        return _parseSimpleXml(content);
      }
    }

    if (lowerName.endsWith('.kml') || lowerName.endsWith('.geojson')) {
      return _parseKmlOrGeoJson(content);
    }
    if (lowerName.endsWith('.csv')) {
      return GpxData(waypoints: _parseCsv(content), tracks: const []);
    }
    return GpxData(waypoints: _parseSimpleXml(content).waypoints, tracks: const []);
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
      waypoints.add(Waypoint(
        lat: double.parse(match.group(1)!),
        lon: double.parse(match.group(2)!),
        name: _tagValue(body, 'name') ?? 'Bê nav',
        description: _tagValue(body, 'desc'),
      ));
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
        points.add(TrackPoint(
          lat: double.parse(pointMatch.group(1)!),
          lon: double.parse(pointMatch.group(2)!),
          elevation: elevationText == null ? null : double.tryParse(elevationText),
        ));
      }
      tracks.add(Track(
        name: _tagValue(body, 'name') ?? 'Şopê bê nav',
        points: points,
      ));
    }
    return GpxData(waypoints: waypoints, tracks: tracks);
  }

  static GpxData _parseKmlOrGeoJson(String content) {
    final waypoints = <Waypoint>[];
    if (content.trimLeft().startsWith('{')) {
      final coordinatePattern = RegExp(
        r'"coordinates"\s*:\s*\[\s*(-?\d+(?:\.\d+)?)\s*,\s*(-?\d+(?:\.\d+)?)',
        caseSensitive: false,
      );
      var index = 1;
      for (final match in coordinatePattern.allMatches(content)) {
        waypoints.add(Waypoint(
          lat: double.parse(match.group(2)!),
          lon: double.parse(match.group(1)!),
          name: 'Xal $index',
        ));
        index++;
      }
      return GpxData(waypoints: waypoints, tracks: const []);
    }

    final placemarks = RegExp(
      r'<Placemark\b[\s\S]*?</Placemark>',
      caseSensitive: false,
    ).allMatches(content);
    var index = 1;
    for (final placemark in placemarks) {
      final body = placemark.group(0)!;
      final name = _tagValue(body, 'name') ?? 'Xal $index';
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
    return GpxData(waypoints: waypoints, tracks: const []);
  }

  static List<Waypoint> _parseCsv(String content) {
    final result = <Waypoint>[];
    final lines = content.split(RegExp(r'\r?\n')).where((line) => line.trim().isNotEmpty).toList();
    for (var i = 1; i < lines.length; i++) {
      final parts = lines[i].split(',');
      if (parts.length < 2) continue;
      final lat = double.tryParse(parts[0].trim());
      final lon = double.tryParse(parts[1].trim());
      if (lat == null || lon == null) continue;
      result.add(Waypoint(
        lat: lat,
        lon: lon,
        name: parts.length > 2 ? parts[2].trim() : 'Xal ${i + 1}',
        description: parts.length > 3 ? parts[3].trim() : null,
      ));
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
          buffer.write('<time>${point.timestamp!.toUtc().toIso8601String()}</time>');
        }
        buffer.writeln('</trkpt>');
      }
      buffer.writeln('</trkseg></trk>');
    }
    buffer.write('</gpx>');
    return buffer.toString();
  }

  static String toKml(List<Waypoint> waypoints) {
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
    buffer.write('</Document></kml>');
    return buffer.toString();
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
