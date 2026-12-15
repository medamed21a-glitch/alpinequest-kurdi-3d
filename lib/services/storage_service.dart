import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../models/app_settings.dart';
import '../models/route.dart';
import '../models/track.dart';
import '../models/waypoint.dart';

class StoredAppData {
  final AppSettings settings;
  final List<Waypoint> waypoints;
  final List<MapRoute> routes;
  final List<Track> tracks;

  const StoredAppData({
    this.settings = const AppSettings(),
    this.waypoints = const [],
    this.routes = const [],
    this.tracks = const [],
  });

  Map<String, dynamic> toJson() => {
    'settings': settings.toJson(),
    'waypoints': waypoints.map((waypoint) => waypoint.toJson()).toList(),
    'routes': routes.map((route) => route.toJson()).toList(),
    'tracks': tracks.map((track) => track.toJson()).toList(),
  };

  factory StoredAppData.fromJson(Map<String, dynamic> json) => StoredAppData(
    settings: AppSettings.fromJson(
      json['settings'] as Map<String, dynamic>? ?? const {},
    ),
    waypoints: (json['waypoints'] as List<dynamic>? ?? const [])
        .map((item) => Waypoint.fromJson(item as Map<String, dynamic>))
        .toList(),
    routes: (json['routes'] as List<dynamic>? ?? const [])
        .map((item) => MapRoute.fromJson(item as Map<String, dynamic>))
        .toList(),
    tracks: (json['tracks'] as List<dynamic>? ?? const [])
        .map((item) => Track.fromJson(item as Map<String, dynamic>))
        .toList(),
  );
}

class StorageService {
  Future<File> _dataFile() async {
    final directory = await getApplicationDocumentsDirectory();
    return File('${directory.path}/alpinequest_data.json');
  }

  Future<StoredAppData> load() async {
    final file = await _dataFile();
    if (!await file.exists()) return const StoredAppData();
    final decoded = jsonDecode(await file.readAsString());
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Stored app data must be a JSON object.');
    }
    return StoredAppData.fromJson(decoded);
  }

  Future<void> save(StoredAppData data) async {
    final file = await _dataFile();
    await file.writeAsString(jsonEncode(data.toJson()), flush: true);
  }
}
