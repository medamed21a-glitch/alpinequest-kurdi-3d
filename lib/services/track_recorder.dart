import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import '../models/track.dart';
import '../utils/localization.dart';

class TrackRecorder extends ChangeNotifier {
  final List<Track> tracks = [];
  final List<TrackPoint> _activePoints = [];
  final Stopwatch _elapsed = Stopwatch();
  StreamSubscription<Position>? _subscription;
  bool isRecording = false;
  bool isPaused = false;

  Duration get duration => _elapsed.elapsed;

  double get distanceMeters {
    var distance = 0.0;
    for (var index = 1; index < _activePoints.length; index++) {
      final previous = _activePoints[index - 1];
      final current = _activePoints[index];
      distance += Geolocator.distanceBetween(
        previous.lat,
        previous.lon,
        current.lat,
        current.lon,
      );
    }
    return distance;
  }

  double get currentSpeed {
    if (_activePoints.isEmpty) return 0;
    return _activePoints.last.speed ?? 0;
  }

  double get averageSpeed {
    final seconds = duration.inSeconds;
    return seconds == 0 ? 0 : distanceMeters / seconds;
  }

  double get elevationGain {
    var gain = 0.0;
    for (var index = 1; index < _activePoints.length; index++) {
      final previous = _activePoints[index - 1].elevation;
      final current = _activePoints[index].elevation;
      if (previous != null && current != null && current > previous) {
        gain += current - previous;
      }
    }
    return gain;
  }

  double? get minimumElevation {
    final values = _activePoints
        .map((point) => point.elevation)
        .whereType<double>();
    return values.isEmpty ? null : values.reduce((a, b) => a < b ? a : b);
  }

  double? get maximumElevation {
    final values = _activePoints
        .map((point) => point.elevation)
        .whereType<double>();
    return values.isEmpty ? null : values.reduce((a, b) => a > b ? a : b);
  }

  Track? get currentTrack => _activePoints.isEmpty
      ? null
      : Track(
          name: KurdishText.t('current_track'),
          points: List<TrackPoint>.unmodifiable(_activePoints),
          startTime: _activePoints.first.timestamp,
          endTime: _activePoints.last.timestamp,
        );

  Future<bool> start() async {
    if (isRecording) return !isPaused;
    if (!await Geolocator.isLocationServiceEnabled()) return false;
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      return false;
    }
    _activePoints.clear();
    _elapsed
      ..reset()
      ..start();
    isRecording = true;
    isPaused = false;
    _listenForPositions();
    notifyListeners();
    return true;
  }

  void pause() {
    if (!isRecording || isPaused) return;
    isPaused = true;
    _elapsed.stop();
    unawaited(_subscription?.cancel());
    _subscription = null;
    notifyListeners();
  }

  Future<bool> resume() async {
    if (!isRecording || !isPaused) return false;
    if (!await Geolocator.isLocationServiceEnabled()) return false;
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      return false;
    }
    isPaused = false;
    _elapsed.start();
    _listenForPositions();
    notifyListeners();
    return true;
  }

  void _listenForPositions() {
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
              speed: position.speed,
              timestamp: position.timestamp,
            ),
          );
          notifyListeners();
        });
  }

  void stop() {
    if (!isRecording) return;
    unawaited(_subscription?.cancel());
    _subscription = null;
    _elapsed.stop();
    isRecording = false;
    isPaused = false;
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
    _elapsed.reset();
    notifyListeners();
  }

  void removeTrack(int index) {
    tracks.removeAt(index);
    notifyListeners();
  }

  @override
  void dispose() {
    unawaited(_subscription?.cancel());
    _elapsed.stop();
    super.dispose();
  }
}
