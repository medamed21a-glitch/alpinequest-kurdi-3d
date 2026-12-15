import 'dart:io';
import 'package:flutter/material.dart';
import 'package:vmap/vmap.dart';
import 'package:file_picker/file_picker.dart';
import '../services/gpx_service.dart';
import '../models/waypoint.dart';
import '../models/track.dart';
import 'settings_screen.dart';

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  late final VmapController _controller;
  List<Waypoint> _waypoints = [];
  List<Track> _tracks = [];
  bool _terrainEnabled = true;

  @override
  void initState() {
    super.initState();
    _controller = VmapController(
      const VmapCamera(
        center: LatLng(36.19, 44.01), // Hewlêr / Erbil
        zoom: 8,
        pitch: 60,
        bearing: -20,
      ),
    );
  }

  Future<void> _importGpx() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['gpx', 'kml'],
    );
    if (result == null) return;

    final file = File(result.files.single.path!);
    final data = await GpxService.parseFile(file);

    setState(() {
      _waypoints = data.waypoints;
      _tracks = data.tracks;
    });
  }

  Future<void> _openSettings() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SettingsScreen(
          terrainEnabled: _terrainEnabled,
          onTerrainChanged: (value) {
            setState(() => _terrainEnabled = value);
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('AlpineQuest Kurdî 3D'),
        backgroundColor: const Color(0xFF1E1E1E),
        actions: [
          IconButton(
            icon: const Icon(Icons.upload_file),
            onPressed: _importGpx,
            tooltip: 'GPX/KML Barkirin',
          ),
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: _openSettings,
            tooltip: 'Eyar',
          ),
        ],
      ),
      body: Vmap(
        controller: _controller,
        style: VmapStyle.dark,
        maxPitch: 85,
        overlay: VmapOverlay(
          sources: {
            if (_terrainEnabled) 'dem': {
              'type': 'raster-dem',
              'tiles': [
                'https://s3.amazonaws.com/elevation-tiles-prod/terrarium/{z}/{x}/{y}.png'
              ],
              'encoding': 'terrarium',
              'maxzoom': 15,
            },
            if (_tracks.isNotEmpty) 'tracks': {
              'type': 'geojson',
              'data': _tracksToGeoJson(_tracks),
            },
          },
          terrain: _terrainEnabled
              ? {'source': 'dem', 'exaggeration': 1.5}
              : null,
          layers: [
            if (_tracks.isNotEmpty) {
              'id': 'tracks-line',
              'type': 'line',
              'source': 'tracks',
              'paint': {
                'line-color': '#00FF00',
                'line-width': 3,
              },
            },
          ],
        ),
        markers: _waypoints.map((w) => VmapMarker(
          point: LatLng(w.lat, w.lon),
          name: w.name,
          width: 32,
          height: 32,
          child: const Icon(Icons.place, color: Colors.red, size: 32),
        )).toList(),
      ),
    );
  }

  Map<String, dynamic> _tracksToGeoJson(List<Track> tracks) {
    return {
      'type': 'FeatureCollection',
      'features': tracks.map((t) => {
        'type': 'Feature',
        'geometry': {
          'type': 'LineString',
          'coordinates': t.points.map((p) => [p.lon, p.lat]).toList(),
        },
      }).toList(),
    };
  }
}