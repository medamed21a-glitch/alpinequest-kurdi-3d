import 'dart:math' as math;
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import '../models/track.dart';
import '../services/gpx_service.dart';
import '../utils/localization.dart';

class TracksScreen extends StatefulWidget {
  final List<Track> tracks;

  const TracksScreen({super.key, required this.tracks});

  @override
  State<TracksScreen> createState() => _TracksScreenState();
}

class _TracksScreenState extends State<TracksScreen> {
  int _playbackIndex = 0;

  double _distance(Track track) {
    var distance = 0.0;
    for (var i = 1; i < track.points.length; i++) {
      distance += _pointDistance(track.points[i - 1], track.points[i]);
    }
    return distance;
  }

  double _pointDistance(TrackPoint a, TrackPoint b) {
    const earthRadius = 6371000.0;
    final lat1 = a.lat * math.pi / 180;
    final lat2 = b.lat * math.pi / 180;
    final deltaLat = (b.lat - a.lat) * math.pi / 180;
    final deltaLon = (b.lon - a.lon) * math.pi / 180;
    final h =
        (math.sin(deltaLat / 2) * math.sin(deltaLat / 2)) +
        (math.cos(lat1) *
            math.cos(lat2) *
            math.sin(deltaLon / 2) *
            math.sin(deltaLon / 2));
    return earthRadius * 2 * math.atan2(math.sqrt(h), math.sqrt(1 - h));
  }

  Future<void> _exportTrack(Track track) async {
    final directory = await getApplicationDocumentsDirectory();
    final file = File(
      '${directory.path}/${track.name.replaceAll(' ', '_')}.gpx',
    );
    await file.writeAsString(GpxService.toGpx(const [], [track]));
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(file.path)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(KurdishText.t('tracks'))),
      body: widget.tracks.isEmpty
          ? Center(child: Text(KurdishText.t('no_items')))
          : ListView.builder(
              itemCount: widget.tracks.length,
              itemBuilder: (context, index) {
                final track = widget.tracks[index];
                final distance = _distance(track);
                return Card(
                  margin: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          track.name,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        Text(
                          '${KurdishText.t('distance')}: ${(distance / 1000).toStringAsFixed(2)} km',
                        ),
                        Text(
                          '${KurdishText.t('route_points')}: ${track.points.length}',
                        ),
                        Slider(
                          value: track.points.isEmpty
                              ? 0
                              : (_playbackIndex
                                    .clamp(0, track.points.length - 1)
                                    .toDouble()),
                          max: track.points.isEmpty
                              ? 1
                              : (track.points.length - 1).toDouble(),
                          onChanged: track.points.isEmpty
                              ? null
                              : (value) => setState(
                                  () => _playbackIndex = value.toInt(),
                                ),
                        ),
                        Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: TextButton.icon(
                            onPressed: () => _exportTrack(track),
                            icon: const Icon(Icons.download),
                            label: Text(KurdishText.t('export')),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}
