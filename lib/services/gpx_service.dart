import 'dart:io';
import 'package:geoxml/geoxml.dart';
import '../models/waypoint.dart';
import '../models/track.dart';

class GpxService {
  static Future<GpxData> parseFile(File file) async {
    final content = await file.readAsString();
    final geoXml = GeoXml();
    final gpx = geoXml.parseGpx(content);

    final waypoints = gpx.waypoints.map((w) => Waypoint(
      lat: w.point.latitude,
      lon: w.point.longitude,
      name: w.name ?? 'Bê nav',
      description: w.description,
    )).toList();

    final tracks = gpx.tracks.map((t) => Track(
      name: t.name ?? 'Bê nav',
      points: t.segments.expand((s) => s.points).map((p) => TrackPoint(
        lat: p.point.latitude,
        lon: p.point.longitude,
        elevation: p.elevation,
      )).toList(),
    )).toList();

    return GpxData(waypoints: waypoints, tracks: tracks);
  }
}

class GpxData {
  final List<Waypoint> waypoints;
  final List<Track> tracks;

  GpxData({required this.waypoints, required this.tracks});
}