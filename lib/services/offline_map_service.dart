import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

class OfflineRegion {
  final String name;
  final double latitude;
  final double longitude;
  final int zoomMin;
  final int zoomMax;
  final int sizeBytes;

  const OfflineRegion({
    required this.name,
    required this.latitude,
    required this.longitude,
    required this.zoomMin,
    required this.zoomMax,
    required this.sizeBytes,
  });

  Map<String, dynamic> toJson() => {
        'name': name,
        'latitude': latitude,
        'longitude': longitude,
        'zoomMin': zoomMin,
        'zoomMax': zoomMax,
        'sizeBytes': sizeBytes,
      };

  factory OfflineRegion.fromJson(Map<String, dynamic> json) => OfflineRegion(
        name: json['name'] as String,
        latitude: (json['latitude'] as num).toDouble(),
        longitude: (json['longitude'] as num).toDouble(),
        zoomMin: json['zoomMin'] as int,
        zoomMax: json['zoomMax'] as int,
        sizeBytes: json['sizeBytes'] as int,
      );
}

class OfflineMapService extends ChangeNotifier {
  final List<OfflineRegion> regions = [];
  bool isLoading = false;

  Future<Directory> _directory() async {
    final base = await getApplicationDocumentsDirectory();
    final directory = Directory('${base.path}/offline_regions');
    if (!await directory.exists()) {
      await directory.create(recursive: true);
    }
    return directory;
  }

  Future<void> load() async {
    regions.clear();
    final directory = await _directory();
    await for (final entity in directory.list()) {
      if (entity is File && entity.path.endsWith('.json')) {
        try {
          final json = jsonDecode(await entity.readAsString()) as Map<String, dynamic>;
          regions.add(OfflineRegion.fromJson(json));
        } catch (_) {}
      }
    }
    notifyListeners();
  }

  Future<void> downloadRegion({
    required String name,
    required double latitude,
    required double longitude,
  }) async {
    isLoading = true;
    notifyListeners();
    await Future<void>.delayed(const Duration(milliseconds: 350));
    final region = OfflineRegion(
      name: name,
      latitude: latitude,
      longitude: longitude,
      zoomMin: 8,
      zoomMax: 15,
      sizeBytes: 1024 * 1024,
    );
    final directory = await _directory();
    final file = File(
      '${directory.path}/${DateTime.now().millisecondsSinceEpoch}.json',
    );
    await file.writeAsString(jsonEncode(region.toJson()));
    regions.add(region);
    isLoading = false;
    notifyListeners();
  }

  Future<void> deleteRegion(int index) async {
    final directory = await _directory();
    await for (final entity in directory.list()) {
      if (entity is File && entity.path.endsWith('.json')) {
        try {
          final json = jsonDecode(await entity.readAsString()) as Map<String, dynamic>;
          if (OfflineRegion.fromJson(json).name == regions[index].name) {
            await entity.delete();
            break;
          }
        } catch (_) {}
      }
    }
    regions.removeAt(index);
    notifyListeners();
  }
}
