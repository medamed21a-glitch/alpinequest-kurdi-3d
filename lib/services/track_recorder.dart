import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';

import '../models/track.dart';

class TrackRecorder extends ChangeNotifier {
  final List<Track> tracks = [];
  final List<TrackPoint> _activePoints = [];
  StreamSubscription<Position>? _subscription;
  bool isRecording = false;

  Future<bool> start() async {
    if (isRecording) return true;
    final permission = await Permission.location.request();
    if (!permission.isGranted) return false;
    isRecording = true;
    _activePoints.clear();
    _subscription = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.best,
        distanceFilter: 5,
      ),
    ).listen((position) {
      _activePoints.add(TrackPoint(
        lat: position.latitude,
        lon: position.longitude,
        elevation: position.altitude,
        timestamp: position.timestamp,
      ));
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
      tracks.add(Track(
        name: 'Şopa ${tracks.length + 1}',
        points: List<TrackPoint>.from(_activePoints),
        startTime: _activePoints.first.timestamp,
        endTime: _activePoints.last.timestamp,
      ));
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
