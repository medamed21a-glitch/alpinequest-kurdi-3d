import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_compass/flutter_compass.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';

class LocationService extends ChangeNotifier {
  Position? position;
  double? heading;
  StreamSubscription<Position>? _positionSubscription;
  StreamSubscription<CompassEvent>? _headingSubscription;

  Future<bool> requestPermissions() async {
    var permission = await Permission.location.request();
    if (permission.isDenied) {
      permission = await Permission.locationWhenInUse.request();
    }
    if (permission.isGranted) {
      await Geolocator.requestPermission();
      return true;
    }
    return false;
  }

  Future<void> start() async {
    final granted = await requestPermissions();
    if (!granted) return;

    _positionSubscription = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.best,
        distanceFilter: 2,
      ),
    ).listen((value) {
      position = value;
      notifyListeners();
    });

    _headingSubscription = FlutterCompass.events?.listen((event) {
      heading = event.heading;
      notifyListeners();
    });
  }

  @override
  void dispose() {
    _positionSubscription?.cancel();
    _headingSubscription?.cancel();
    super.dispose();
  }
}
