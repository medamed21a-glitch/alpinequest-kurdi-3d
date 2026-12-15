import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import '../models/track.dart';
import '../utils/localization.dart';

class TrackRecorder extends ChangeNotifier {
  final List<Track> tracks = [];
  final List<TrackPoint> _activePoints = [];
  StreamSubscription<Position>? _subscription;
  bool isRecording = false;

  Track? get currentTrack => _activePoints.isEmpty
      ? null
      : Track(
          name: KurdishText.t('current_track'),
          points: List<TrackPoint>.unmodifiable(_activePoints),
        );

  Future<bool> start() async {
    if (isRecording) return true;
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      return false;
    }
    isRecording = true;
    _activePoints.clear();
    _subscription =
        Geolocator.getPositionStream(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.best,
            distanceFilter: 5,
          ),
        ).listen((position) {
          _activePoints.add(
            TrackPoint(
              lat: position.latitude,
              lon: position.longitude,
              elevation: position.altitude,
              timestamp: position.timestamp,
            ),
          );
          notifyListeners();
        });
    notifyListeners();
    return true;
  }

  void stop() {
    if (!isRecording) return;
    _subscription?.cancel();
    _subscription = null;
    isRecording = false;
    if (_activePoints.isNotEmpty) {
      tracks.add(
        Track(
          name: '${KurdishText.t('tracks')} ${tracks.length + 1}',
          points: List<TrackPoint>.from(_activePoints),
          startTime: _activePoints.first.timestamp,
          endTime: _activePoints.last.timestamp,
        ),
      );
    }
    _activePoints.clear();
    notifyListeners();
  }

  void removeTrack(int index) {
    tracks.removeAt(index);
    notifyListeners();
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
