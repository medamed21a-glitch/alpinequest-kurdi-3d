import 'dart:io';

import 'package:alpinequest_kurdi_3d/models/app_settings.dart';
import 'package:alpinequest_kurdi_3d/models/route.dart';
import 'package:alpinequest_kurdi_3d/models/track.dart';
import 'package:alpinequest_kurdi_3d/models/waypoint.dart';
import 'package:alpinequest_kurdi_3d/services/gpx_service.dart';
import 'package:alpinequest_kurdi_3d/services/storage_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('saved map data round-trips through JSON', () {
    final data = StoredAppData(
      settings: const AppSettings(
        localeCode: 'kmr',
        metric: false,
        mapStyle: 'hybrid',
      ),
      waypoints: [
        Waypoint(
          lat: 36.19,
          lon: 44.01,
          name: 'Çiya',
          icon: 'peak',
          color: '#2ECC71',
        ),
      ],
      routes: [
        MapRoute(
          name: 'Rêya Çiya',
          waypoints: [Waypoint(lat: 36.19, lon: 44.01, name: 'Destpêk')],
        ),
      ],
      tracks: [
        Track(
          name: 'Şop',
          points: [
            TrackPoint(
              lat: 36.19,
              lon: 44.01,
              elevation: 890,
              speed: 1.4,
              timestamp: DateTime.utc(2026, 12, 15),
            ),
          ],
        ),
      ],
    );

    expect(StoredAppData.fromJson(data.toJson()).toJson(), data.toJson());
  });

  test('GeoJSON imports points and line tracks', () async {
    final directory = await Directory.systemTemp.createTemp('alpinequest-');
    addTearDown(() => directory.delete(recursive: true));
    final file = File('${directory.path}/sample.geojson');
    await file.writeAsString(
      '{"type":"FeatureCollection","features":['
      '{"type":"Feature","properties":{"name":"Xal"},"geometry":'
      '{"type":"Point","coordinates":[44.01,36.19]}},'
      '{"type":"Feature","properties":{"name":"Şop"},"geometry":'
      '{"type":"LineString","coordinates":[[44.01,36.19],[44.02,36.20]]}}]}',
    );

    final result = await GpxService.parseFile(file);

    expect(result.waypoints, hasLength(1));
    expect(result.waypoints.single.lat, 36.19);
    expect(result.tracks, hasLength(1));
    expect(result.tracks.single.points, hasLength(2));
  });
}
