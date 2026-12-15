import 'dart:convert';
import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/route.dart';
import '../models/track.dart';
import '../services/gpx_service.dart';
import '../utils/localization.dart';
import '../widgets/elevation_profile.dart';

class TracksScreen extends StatefulWidget {
  final List<Track> tracks;
  final List<MapRoute> routes;
  final ValueChanged<TrackPoint> onPlaybackPoint;
  final ValueChanged<MapRoute> onRouteSelected;
  final ValueChanged<MapRoute> onRouteDeleted;
  final ValueChanged<Track> onTrackDeleted;

  const TracksScreen({
    super.key,
    required this.tracks,
    required this.routes,
    required this.onPlaybackPoint,
    required this.onRouteSelected,
    required this.onRouteDeleted,
    required this.onTrackDeleted,
  });

  @override
  State<TracksScreen> createState() => _TracksScreenState();
}

class _TracksScreenState extends State<TracksScreen> {
  final Map<int, int> _playbackIndices = {};
  Timer? _playbackTimer;
  double _playbackSpeed = 1;
  int? _playingTrackIndex;

  @override
  void dispose() {
    _playbackTimer?.cancel();
    super.dispose();
  }

  double _distance(List<TrackPoint> points) {
    var distance = 0.0;
    for (var index = 1; index < points.length; index++) {
      distance += _pointDistance(points[index - 1], points[index]);
    }
    return distance;
  }

  double _pointDistance(TrackPoint a, TrackPoint b) {
    const earthRadius = 6371000.0;
    final latitude1 = a.lat * math.pi / 180;
    final latitude2 = b.lat * math.pi / 180;
    final latitudeDelta = (b.lat - a.lat) * math.pi / 180;
    final longitudeDelta = (b.lon - a.lon) * math.pi / 180;
    final h =
        math.sin(latitudeDelta / 2) * math.sin(latitudeDelta / 2) +
        math.cos(latitude1) *
            math.cos(latitude2) *
            math.sin(longitudeDelta / 2) *
            math.sin(longitudeDelta / 2);
    return earthRadius * 2 * math.atan2(math.sqrt(h), math.sqrt(1 - h));
  }

  Future<void> _exportTrack(Track track) async {
    try {
      await FilePicker.saveFile(
        fileName: '${track.name.replaceAll(' ', '_')}.gpx',
        bytes: Uint8List.fromList(
          utf8.encode(GpxService.toGpx(const [], [track])),
        ),
        mimeType: 'application/gpx+xml',
      );
    } on PlatformException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(KurdishText.t('export_error'))),
        );
      }
    }
  }

  void _togglePlayback(int trackIndex, Track track) {
    if (_playingTrackIndex == trackIndex) {
      _playbackTimer?.cancel();
      setState(() => _playingTrackIndex = null);
      return;
    }
    _playbackTimer?.cancel();
    var index = _playbackIndices[trackIndex] ?? 0;
    if (index >= track.points.length - 1) index = 0;
    setState(() => _playingTrackIndex = trackIndex);
    _playbackTimer = Timer.periodic(
      Duration(milliseconds: (1000 / _playbackSpeed).round()),
      (timer) {
        if (index >= track.points.length) {
          timer.cancel();
          if (mounted) setState(() => _playingTrackIndex = null);
          return;
        }
        widget.onPlaybackPoint(track.points[index]);
        _playbackIndices[trackIndex] = index;
        index++;
        if (mounted) setState(() {});
      },
    );
  }

  Widget _routeCard(MapRoute route) {
    final points = route.waypoints
        .map((point) => TrackPoint(lat: point.lat, lon: point.lon))
        .toList();
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      child: ListTile(
        leading: const CircleAvatar(child: Icon(Icons.route_outlined)),
        title: Text(route.name),
        subtitle: Text(
          '${_distance(points) < 1000 ? _distance(points).toStringAsFixed(0) : (_distance(points) / 1000).toStringAsFixed(2)} '
          '${_distance(points) < 1000 ? 'm' : 'km'} · '
          '${route.waypoints.length} ${KurdishText.t('points')}',
        ),
        onTap: () => widget.onRouteSelected(route),
        trailing: IconButton(
          tooltip: KurdishText.t('delete'),
          icon: const Icon(Icons.delete_outline),
          onPressed: () => widget.onRouteDeleted(route),
        ),
      ),
    );
  }

  Widget _trackCard(int index, Track track) {
    final distance = _distance(track.points);
    final elevation = track.points.map((point) => point.elevation).toList();
    final playbackIndex = (_playbackIndices[index] ?? 0)
        .clamp(0, math.max(0, track.points.length - 1));
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.timeline, color: Color(0xFF35C7A1)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    track.name,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                IconButton(
                  tooltip: KurdishText.t('delete'),
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => widget.onTrackDeleted(track),
                ),
              ],
            ),
            Text(
              '${KurdishText.t('distance')}: '
              '${distance < 1000 ? distance.toStringAsFixed(0) : (distance / 1000).toStringAsFixed(2)} '
              '${distance < 1000 ? 'm' : 'km'} · '
              '${KurdishText.t('route_points')}: ${track.points.length}',
            ),
            const SizedBox(height: 8),
            ElevationProfile(elevations: elevation),
            Row(
              children: [
                IconButton(
                  tooltip: KurdishText.t(
                    _playingTrackIndex == index ? 'pause_recording' : 'play_track',
                  ),
                  onPressed: track.points.isEmpty
                      ? null
                      : () => _togglePlayback(index, track),
                  icon: Icon(
                    _playingTrackIndex == index
                        ? Icons.pause_circle
                        : Icons.play_circle,
                  ),
                ),
                Expanded(
                  child: Slider(
                    value: track.points.isEmpty
                        ? 0
                        : playbackIndex.toDouble(),
                    max: track.points.length < 2
                        ? 1
                        : (track.points.length - 1).toDouble(),
                    onChanged: track.points.isEmpty
                        ? null
                        : (value) {
                            final pointIndex = value.toInt();
                            setState(() => _playbackIndices[index] = pointIndex);
                            widget.onPlaybackPoint(track.points[pointIndex]);
                          },
                  ),
                ),
                DropdownButton<double>(
                  value: _playbackSpeed,
                  items: const [
                    DropdownMenuItem(value: 1, child: Text('1×')),
                    DropdownMenuItem(value: 2, child: Text('2×')),
                    DropdownMenuItem(value: 4, child: Text('4×')),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      setState(() => _playbackSpeed = value);
                      if (_playingTrackIndex == index) {
                        _togglePlayback(index, track);
                        _togglePlayback(index, track);
                      }
                    }
                  },
                ),
                IconButton(
                  tooltip: KurdishText.t('export'),
                  onPressed: () => _exportTrack(track),
                  icon: const Icon(Icons.ios_share),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final itemCount = widget.routes.length + widget.tracks.length;
    return Scaffold(
      appBar: AppBar(title: Text(KurdishText.t('tracks'))),
      body: itemCount == 0
          ? Center(child: Text(KurdishText.t('no_items')))
          : ListView.builder(
              itemCount: itemCount,
              itemBuilder: (context, index) {
                if (index < widget.routes.length) {
                  return _routeCard(widget.routes[index]);
                }
                final trackIndex = index - widget.routes.length;
                return _trackCard(trackIndex, widget.tracks[trackIndex]);
              },
            ),
    );
  }
}
