import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:vmap/vmap.dart';

import '../models/track.dart';
import '../models/waypoint.dart';
import '../services/gpx_service.dart';
import '../services/location_service.dart';
import '../services/offline_map_service.dart';
import '../services/track_recorder.dart';
import '../utils/localization.dart';
import '../widgets/compass_widget.dart';
import '../widgets/layer_panel.dart';
import '../widgets/terrain_toggle.dart';
import 'offline_screen.dart';
import 'settings_screen.dart';
import 'tracks_screen.dart';
import 'waypoints_screen.dart';

class MapScreen extends StatefulWidget {
  final ValueChanged<Locale> onLocaleChanged;

  const MapScreen({super.key, required this.onLocaleChanged});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  late final VmapController _controller;
  final LocationService _location = LocationService();
  final TrackRecorder _trackRecorder = TrackRecorder();
  final OfflineMapService _offline = OfflineMapService();
  final List<Waypoint> _waypoints = [];
  final List<Track> _tracks = [];
  bool _terrainEnabled = true;
  bool _hillshadeEnabled = true;
  bool _satellite = false;
  bool _showLayerPanel = false;
  double _opacity = 1;
  double _contrast = 1;
  double _saturation = 1;

  @override
  void initState() {
    super.initState();
    _controller = VmapController(
      const VmapCamera(
        center: LatLng(36.19, 44.01),
        zoom: 8,
        pitch: 60,
        bearing: -20,
      ),
    );
    _location.start();
    _offline.load();
  }

  @override
  void dispose() {
    _location.dispose();
    _trackRecorder.dispose();
    _offline.dispose();
    super.dispose();
  }

  Future<void> _importFile() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['gpx', 'kml', 'kmz', 'geojson', 'csv'],
    );
    if (result == null || result.files.single.path == null) return;

    final data = await GpxService.parseFile(File(result.files.single.path!));
    setState(() {
      _waypoints.addAll(data.waypoints);
      _tracks.addAll(data.tracks);
    });
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('${data.waypoints.length} ${KurdishText.t('waypoints')}')),
    );
  }

  Future<void> _exportFile() async {
    final directory = await getApplicationDocumentsDirectory();
    final file = File('${directory.path}/alpinequest_xal_sop.gpx');
    await file.writeAsString(GpxService.toGpx(_waypoints, _tracks));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(file.path)),
    );
  }

  Future<void> _addWaypoint() async {
    final nameController = TextEditingController(text: 'Xal ${_waypoints.length + 1}');
    final descriptionController = TextEditingController();
    final position = _location.position;
    final lat = position?.latitude ?? 36.19;
    final lon = position?.longitude ?? 44.01;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(KurdishText.t('add')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameController,
              decoration: InputDecoration(labelText: KurdishText.t('name')),
            ),
            TextField(
              controller: descriptionController,
              decoration: InputDecoration(labelText: KurdishText.t('description')),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Betal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(KurdishText.t('add')),
          ),
        ],
      ),
    );
    final name = nameController.text;
    final description = descriptionController.text;
    nameController.dispose();
    descriptionController.dispose();
    if (confirmed != true) return;

    setState(() {
      _waypoints.add(Waypoint(
        lat: lat,
        lon: lon,
        name: name,
        description: description,
      ));
    });
  }

  Future<void> _openSettings() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SettingsScreen(
          terrainEnabled: _terrainEnabled,
          hillshadeEnabled: _hillshadeEnabled,
          onTerrainChanged: (value) => setState(() => _terrainEnabled = value),
          onHillshadeChanged: (value) => setState(() => _hillshadeEnabled = value),
          onLocaleChanged: widget.onLocaleChanged,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final allTracks = <Track>[
      ..._tracks,
      ..._trackRecorder.tracks,
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(KurdishText.t('app_name')),
        actions: [
          IconButton(
            tooltip: KurdishText.t('import_gpx'),
            icon: const Icon(Icons.upload_file),
            onPressed: _importFile,
          ),
          IconButton(
            tooltip: KurdishText.t('export'),
            icon: const Icon(Icons.download),
            onPressed: _exportFile,
          ),
          IconButton(
            tooltip: KurdishText.t('settings'),
            icon: const Icon(Icons.settings),
            onPressed: _openSettings,
          ),
        ],
      ),
      drawer: _buildDrawer(),
      body: Stack(
        children: [
          Vmap(
            controller: _controller,
            style: _satellite
                ? const VmapStyle.url(
                    'https://tiles.openfreemap.org/styles/liberty',
                  )
                : VmapStyle.dark,
            maxPitch: 85,
            overlay: VmapOverlay(
              sources: {
                if (_terrainEnabled)
                  'dem': {
                    'type': 'raster-dem',
                    'tiles': [
                      'https://s3.amazonaws.com/elevation-tiles-prod/terrarium/{z}/{x}/{y}.png',
                    ],
                    'encoding': 'terrarium',
                    'maxzoom': 15,
                  },
                if (_hillshadeEnabled && _terrainEnabled)
                  'hillshade': {
                    'type': 'raster-dem',
                    'tiles': [
                      'https://s3.amazonaws.com/elevation-tiles-prod/terrarium/{z}/{x}/{y}.png',
                    ],
                    'encoding': 'terrarium',
                    'maxzoom': 15,
                  },
                if (allTracks.isNotEmpty)
                  'tracks': {
                    'type': 'geojson',
                    'data': _tracksToGeoJson(allTracks),
                  },
              },
              terrain: _terrainEnabled
                  ? {'source': 'dem', 'exaggeration': 1.5}
                  : null,
              layers: [
                if (_hillshadeEnabled && _terrainEnabled)
                  {
                    'id': 'hillshade',
                    'type': 'hillshade',
                    'source': 'hillshade',
                    'paint': {
                      'hillshade-exaggeration': 0.6,
                    },
                  },
                if (allTracks.isNotEmpty)
                  {
                    'id': 'tracks-line',
                    'type': 'line',
                    'source': 'tracks',
                    'paint': {
                      'line-color': '#00FF66',
                      'line-width': 3,
                    },
                  },
              ],
            ),
            markers: _waypoints
                .map((waypoint) => VmapMarker(
                      point: LatLng(waypoint.lat, waypoint.lon),
                      name: waypoint.name,
                      width: 32,
                      height: 32,
                      child: const Icon(Icons.place, color: Colors.red, size: 32),
                    ))
                .toList(),
          ),
          Positioned(
            top: 12,
            left: 12,
            child: CompassWidget(heading: _location.heading),
          ),
          Positioned(
            top: 12,
            right: 12,
            child: TerrainToggle(
              value: _terrainEnabled,
              onChanged: (value) => setState(() => _terrainEnabled = value),
            ),
          ),
          if (_showLayerPanel)
            Positioned(
              bottom: 90,
              left: 12,
              right: 12,
              child: LayerPanel(
                opacity: _opacity,
                contrast: _contrast,
                saturation: _saturation,
                onOpacityChanged: (value) => setState(() => _opacity = value),
                onContrastChanged: (value) => setState(() => _contrast = value),
                onSaturationChanged: (value) => setState(() => _saturation = value),
              ),
            ),
          Positioned(
            bottom: 18,
            left: 12,
            right: 12,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                FloatingActionButton.small(
                  heroTag: 'layers',
                  tooltip: KurdishText.t('layers'),
                  onPressed: () =>
                      setState(() => _showLayerPanel = !_showLayerPanel),
                  child: const Icon(Icons.layers),
                ),
                FloatingActionButton(
                  heroTag: 'add',
                  tooltip: KurdishText.t('add'),
                  onPressed: _addWaypoint,
                  child: const Icon(Icons.add_location_alt),
                ),
                FloatingActionButton.small(
                  heroTag: 'record',
                  tooltip: _trackRecorder.isRecording
                      ? KurdishText.t('stop_recording')
                      : KurdishText.t('start_recording'),
                  onPressed: () async {
                    if (_trackRecorder.isRecording) {
                      _trackRecorder.stop();
                    } else {
                      await _trackRecorder.start();
                    }
                    setState(() {});
                  },
                  backgroundColor:
                      _trackRecorder.isRecording ? Colors.red : null,
                  child: Icon(
                    _trackRecorder.isRecording
                        ? Icons.stop
                        : Icons.fiber_manual_record,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Drawer _buildDrawer() {
    return Drawer(
      child: SafeArea(
        child: ListView(
          children: [
            DrawerHeader(
              child: Text(
                KurdishText.t('app_name'),
                style: Theme.of(context).textTheme.headlineSmall,
              ),
            ),
            SwitchListTile(
              title: Text(KurdishText.t('satellite')),
              value: _satellite,
              onChanged: (value) => setState(() => _satellite = value),
            ),
            ListTile(
              leading: const Icon(Icons.place),
              title: Text(KurdishText.t('waypoints')),
              onTap: () async {
                Navigator.pop(context);
                await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => WaypointsScreen(waypoints: _waypoints),
                  ),
                );
                setState(() {});
              },
            ),
            ListTile(
              leading: const Icon(Icons.timeline),
              title: Text(KurdishText.t('tracks')),
              onTap: () async {
                Navigator.pop(context);
                await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => TracksScreen(
                      tracks: [..._tracks, ..._trackRecorder.tracks],
                    ),
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.cloud_off),
              title: Text(KurdishText.t('offline')),
              onTap: () async {
                Navigator.pop(context);
                await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => OfflineScreen(
                      service: _offline,
                      latitude: _location.position?.latitude ?? 36.19,
                      longitude: _location.position?.longitude ?? 44.01,
                    ),
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.settings),
              title: Text(KurdishText.t('settings')),
              onTap: () {
                Navigator.pop(context);
                _openSettings();
              },
            ),
          ],
        ),
      ),
    );
  }

  Map<String, dynamic> _tracksToGeoJson(List<Track> tracks) {
    return {
      'type': 'FeatureCollection',
      'features': tracks
          .map((track) => {
                'type': 'Feature',
                'properties': {'name': track.name},
                'geometry': {
                  'type': 'LineString',
                  'coordinates':
                      track.points.map((point) => [point.lon, point.lat]).toList(),
                },
              })
          .toList(),
    };
  }
}
