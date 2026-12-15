import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:path_provider/path_provider.dart';
import 'package:webview_flutter/webview_flutter.dart';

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
  late final WebViewController _controller;
  final LocationService _location = LocationService();
  final TrackRecorder _trackRecorder = TrackRecorder();
  final OfflineMapService _offline = OfflineMapService();
  final List<Waypoint> _waypoints = [];
  final List<Track> _tracks = [];
  final List<Waypoint> _routeDraft = [];
  final List<List<Waypoint>> _routes = [];
  bool _mapReady = false;
  bool _terrainEnabled = true;
  bool _hillshadeEnabled = true;
  bool _satellite = false;
  bool _showLayerPanel = false;
  bool _drawingRoute = false;
  String? _pickMode;
  double _opacity = 1;
  double _contrast = 0.5;
  double _saturation = 0.5;
  double _terrainExaggeration = 1.5;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFF18212B))
      ..addJavaScriptChannel(
        'MapBridge',
        onMessageReceived: (message) => _onMapMessage(message.message),
      )
      ..loadHtmlString(_mapHtml);
    _location.addListener(_onLocationChanged);
    _trackRecorder.addListener(_onMapDataChanged);
    unawaited(_location.start());
    unawaited(_offline.load());
  }

  @override
  void dispose() {
    _location.removeListener(_onLocationChanged);
    _trackRecorder.removeListener(_onMapDataChanged);
    _location.dispose();
    _trackRecorder.dispose();
    _offline.dispose();
    super.dispose();
  }

  List<Track> get _allTracks => [
    ..._tracks,
    ..._trackRecorder.tracks,
    if (_trackRecorder.currentTrack case final track?) track,
  ];

  void _onLocationChanged() {
    if (mounted) setState(() {});
    _syncLocation();
  }

  void _onMapDataChanged() {
    if (mounted) setState(() {});
    _syncMapData();
  }

  void _onMapMessage(String message) {
    final event = jsonDecode(message) as Map<String, dynamic>;
    switch (event['type']) {
      case 'ready':
        _mapReady = true;
        _syncMapOptions();
        _syncMapData();
        _syncLocation();
        break;
      case 'mapPoint':
        final latitude = (event['lat'] as num).toDouble();
        final longitude = (event['lon'] as num).toDouble();
        if (_pickMode == 'waypoint') {
          _pickMode = null;
          unawaited(_addWaypointAt(latitude, longitude));
        } else if (_pickMode == 'route' && _drawingRoute) {
          _routeDraft.add(
            Waypoint(
              lat: latitude,
              lon: longitude,
              name: '${KurdishText.t('waypoints')} ${_routeDraft.length + 1}',
            ),
          );
          _syncMapData();
          _setMapPickMode('route');
          if (mounted) setState(() {});
        }
        break;
    }
  }

  Future<void> _importFile() async {
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['gpx', 'kml', 'geojson', 'csv'],
    );
    if (result.isEmpty || result.first.path == null) return;

    final data = await GpxService.parseFile(File(result.first.path!));
    setState(() {
      _waypoints.addAll(data.waypoints);
      _tracks.addAll(data.tracks);
    });
    _syncMapData();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '${data.waypoints.length} ${KurdishText.t('waypoints')} '
          '، ${data.tracks.length} ${KurdishText.t('tracks')}',
        ),
      ),
    );
  }

  Future<void> _exportFile() async {
    final directory = await getApplicationDocumentsDirectory();
    final file = File('${directory.path}/alpinequest_xal_sop.gpx');
    await file.writeAsString(GpxService.toGpx(_waypoints, _allTracks));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('${KurdishText.t('export')}: ${file.path}')),
    );
  }

  Future<void> _addWaypointAt(double latitude, double longitude) async {
    final nameController = TextEditingController(
      text: '${KurdishText.t('waypoints')} ${_waypoints.length + 1}',
    );
    final descriptionController = TextEditingController();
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
              decoration: InputDecoration(
                labelText: KurdishText.t('description'),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '${latitude.toStringAsFixed(5)}, ${longitude.toStringAsFixed(5)}',
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(KurdishText.t('cancel')),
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
      _waypoints.add(
        Waypoint(
          lat: latitude,
          lon: longitude,
          name: name,
          description: description,
        ),
      );
    });
    _syncMapData();
  }

  void _beginWaypointPick() {
    _pickMode = 'waypoint';
    _setMapPickMode('waypoint');
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(KurdishText.t('tap_map_to_add'))));
  }

  void _toggleRouteDrawing() {
    if (_drawingRoute) {
      _drawingRoute = false;
      _pickMode = null;
      _setMapPickMode(null);
      if (_routeDraft.length > 1) {
        _routes.add(List<Waypoint>.from(_routeDraft));
      }
      _routeDraft.clear();
      _syncMapData();
    } else {
      _drawingRoute = true;
      _pickMode = 'route';
      _setMapPickMode('route');
    }
    setState(() {});
  }

  Future<void> _locateMe() async {
    if (_location.position == null) {
      final started = await _location.start();
      if (!started) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(KurdishText.t('location_denied'))),
          );
        }
        return;
      }
    }
    final position =
        _location.position ?? await Geolocator.getCurrentPosition();
    await _controller.runJavaScript(
      'window.flyTo(${position.longitude}, ${position.latitude}, 15);',
    );
  }

  Future<void> _openSettings() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SettingsScreen(
          terrainEnabled: _terrainEnabled,
          hillshadeEnabled: _hillshadeEnabled,
          onTerrainChanged: (value) {
            setState(() => _terrainEnabled = value);
            _syncMapOptions();
          },
          onHillshadeChanged: (value) {
            setState(() => _hillshadeEnabled = value);
            _syncMapOptions();
          },
          onLocaleChanged: widget.onLocaleChanged,
        ),
      ),
    );
  }

  void _syncMapOptions() {
    if (!_mapReady) return;
    final options = {
      'satellite': _satellite,
      'terrain': _terrainEnabled,
      'hillshade': _hillshadeEnabled,
      'opacity': _opacity,
      'contrast': _contrast,
      'saturation': _saturation,
      'exaggeration': _terrainExaggeration,
    };
    unawaited(
      _controller.runJavaScript(
        'window.setMapOptions(${jsonEncode(options)});',
      ),
    );
  }

  void _syncMapData() {
    if (!_mapReady) return;
    final data = {
      'waypoints': _pointCollection(_waypoints),
      'tracks': _lineCollection(
        _allTracks.map(
          (track) => track.points.map(
            (point) =>
                Waypoint(lat: point.lat, lon: point.lon, name: track.name),
          ),
        ),
      ),
      'routes': _lineCollection([
        ..._routes,
        if (_routeDraft.length > 1) _routeDraft,
      ]),
    };
    unawaited(
      _controller.runJavaScript('window.setMapData(${jsonEncode(data)});'),
    );
  }

  void _syncLocation() {
    if (!_mapReady) return;
    final position = _location.position;
    final location = position == null
        ? 'null'
        : jsonEncode({
            'latitude': position.latitude,
            'longitude': position.longitude,
            'accuracy': position.accuracy,
            'heading': _location.heading,
          });
    unawaited(_controller.runJavaScript('window.setLocation($location);'));
  }

  void _setMapPickMode(String? mode) {
    if (!_mapReady) return;
    unawaited(
      _controller.runJavaScript('window.setPickMode(${jsonEncode(mode)});'),
    );
  }

  double _routeDistanceMeters(List<Waypoint> points) {
    var distance = 0.0;
    for (var index = 1; index < points.length; index++) {
      final previous = points[index - 1];
      final current = points[index];
      final latitudeDelta = (current.lat - previous.lat) * math.pi / 180;
      final longitudeDelta = (current.lon - previous.lon) * math.pi / 180;
      final latitude1 = previous.lat * math.pi / 180;
      final latitude2 = current.lat * math.pi / 180;
      final haversine =
          math.sin(latitudeDelta / 2) * math.sin(latitudeDelta / 2) +
          math.cos(latitude1) *
              math.cos(latitude2) *
              math.sin(longitudeDelta / 2) *
              math.sin(longitudeDelta / 2);
      distance +=
          6371000 *
          2 *
          math.atan2(math.sqrt(haversine), math.sqrt(1 - haversine));
    }
    return distance;
  }

  Future<void> _copyCoordinates() async {
    final position = _location.position;
    if (position == null) return;
    await Clipboard.setData(
      ClipboardData(
        text:
            '${position.latitude.toStringAsFixed(6)}, '
            '${position.longitude.toStringAsFixed(6)}',
      ),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(KurdishText.t('coordinates_copied'))),
    );
  }

  Map<String, dynamic> _pointCollection(List<Waypoint> points) => {
    'type': 'FeatureCollection',
    'features': points
        .map(
          (point) => {
            'type': 'Feature',
            'properties': {'name': point.name},
            'geometry': {
              'type': 'Point',
              'coordinates': [point.lon, point.lat],
            },
          },
        )
        .toList(),
  };

  Map<String, dynamic> _lineCollection(Iterable<Iterable<Waypoint>> lines) => {
    'type': 'FeatureCollection',
    'features': lines
        .where((line) => line.length > 1)
        .map(
          (line) => {
            'type': 'Feature',
            'geometry': {
              'type': 'LineString',
              'coordinates': line
                  .map((point) => [point.lon, point.lat])
                  .toList(),
            },
          },
        )
        .toList(),
  };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const Icon(Icons.landscape, color: Color(0xFF35C7A1)),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                KurdishText.t('app_name'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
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
          WebViewWidget(controller: _controller),
          if (!_mapReady)
            Positioned.fill(
              child: ColoredBox(
                color: const Color(0xFF18212B),
                child: Center(child: Text(KurdishText.t('map_loading'))),
              ),
            ),
          PositionedDirectional(
            top: 84,
            start: 12,
            end: 12,
            child: _buildLocationCard(),
          ),
          PositionedDirectional(
            top: 12,
            start: 12,
            child: CompassWidget(heading: _location.heading),
          ),
          PositionedDirectional(
            top: 12,
            end: 12,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                ActionChip(
                  avatar: Icon(
                    _satellite ? Icons.satellite_alt : Icons.map_outlined,
                  ),
                  label: Text(
                    KurdishText.t(_satellite ? 'satellite' : 'topographic'),
                  ),
                  onPressed: () {
                    setState(() => _satellite = !_satellite);
                    _syncMapOptions();
                  },
                ),
                TerrainToggle(
                  value: _terrainEnabled,
                  onChanged: (value) {
                    setState(() => _terrainEnabled = value);
                    _syncMapOptions();
                  },
                ),
              ],
            ),
          ),
          if (_showLayerPanel)
            PositionedDirectional(
              bottom: 112,
              start: 12,
              end: 12,
              child: LayerPanel(
                opacity: _opacity,
                contrast: _contrast,
                saturation: _saturation,
                terrainExaggeration: _terrainExaggeration,
                onOpacityChanged: (value) {
                  setState(() => _opacity = value);
                  _syncMapOptions();
                },
                onContrastChanged: (value) {
                  setState(() => _contrast = value);
                  _syncMapOptions();
                },
                onSaturationChanged: (value) {
                  setState(() => _saturation = value);
                  _syncMapOptions();
                },
                onTerrainExaggerationChanged: (value) {
                  setState(() => _terrainExaggeration = value);
                  _syncMapOptions();
                },
              ),
            ),
          if (_drawingRoute)
            PositionedDirectional(
              bottom: 108,
              start: 12,
              child: _buildRouteSummary(),
            ),
          PositionedDirectional(
            bottom: 12,
            start: 12,
            end: 12,
            child: _buildToolBar(),
          ),
        ],
      ),
    );
  }

  Widget _buildLocationCard() {
    final position = _location.position;
    return Card(
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(16, 11, 8, 11),
        child: Row(
          children: [
            Icon(
              position == null ? Icons.gps_not_fixed : Icons.gps_fixed,
              color: position == null
                  ? Theme.of(context).colorScheme.outline
                  : const Color(0xFF35C7A1),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    position == null
                        ? KurdishText.t('location_searching')
                        : '${position.latitude.toStringAsFixed(5)}, '
                              '${position.longitude.toStringAsFixed(5)}',
                    style: Theme.of(context).textTheme.titleSmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    position == null
                        ? KurdishText.t('gps_unavailable')
                        : '${KurdishText.t('gps_accuracy')}: '
                              '${position.accuracy.toStringAsFixed(0)} m',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: KurdishText.t('current_location'),
              onPressed: _locateMe,
              icon: const Icon(Icons.my_location),
            ),
            IconButton(
              tooltip: KurdishText.t('copy_coordinates'),
              onPressed: position == null ? null : _copyCoordinates,
              icon: const Icon(Icons.content_copy),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRouteSummary() {
    final distance = _routeDistanceMeters(_routeDraft);
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.straighten, color: Color(0xFFFFC46B)),
            const SizedBox(width: 8),
            Text(
              '${KurdishText.t('route_summary')}: '
              '${(distance / 1000).toStringAsFixed(2)} km · '
              '${_routeDraft.length} ${KurdishText.t('points')}',
              style: Theme.of(context).textTheme.labelLarge,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildToolBar() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            _toolButton(
              icon: Icons.layers_outlined,
              label: KurdishText.t('layers'),
              onPressed: () =>
                  setState(() => _showLayerPanel = !_showLayerPanel),
              selected: _showLayerPanel,
            ),
            _toolButton(
              icon: Icons.add_location_alt_outlined,
              label: KurdishText.t('add'),
              onPressed: _beginWaypointPick,
            ),
            _toolButton(
              icon: _drawingRoute ? Icons.check : Icons.route_outlined,
              label: KurdishText.t(
                _drawingRoute ? 'finish_route' : 'draw_route',
              ),
              onPressed: _toggleRouteDrawing,
              selected: _drawingRoute,
            ),
            _toolButton(
              icon: _trackRecorder.isRecording
                  ? Icons.stop_circle_outlined
                  : Icons.fiber_manual_record,
              label: KurdishText.t(
                _trackRecorder.isRecording
                    ? 'stop_recording'
                    : 'record_track',
              ),
              onPressed: () async {
                if (_trackRecorder.isRecording) {
                  _trackRecorder.stop();
                } else if (!await _trackRecorder.start() && mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(KurdishText.t('location_denied'))),
                  );
                }
                if (mounted) setState(() {});
              },
              selected: _trackRecorder.isRecording,
            ),
            _toolButton(
              icon: Icons.file_open_outlined,
              label: KurdishText.t('import_gpx'),
              onPressed: _importFile,
            ),
          ],
        ),
      ),
    );
  }

  Widget _toolButton({
    required IconData icon,
    required String label,
    required VoidCallback onPressed,
    bool selected = false,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    return Expanded(
      child: Semantics(
        button: true,
        label: label,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onPressed,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 5),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  color: selected
                      ? colorScheme.primary
                      : colorScheme.onSurfaceVariant,
                ),
                const SizedBox(height: 4),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: selected
                        ? colorScheme.primary
                        : colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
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
              onChanged: (value) {
                setState(() => _satellite = value);
                _syncMapOptions();
              },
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
                if (mounted) {
                  setState(() {});
                  _syncMapData();
                }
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
                    builder: (_) => TracksScreen(tracks: _allTracks),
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

  static const String _mapHtml = r'''
<!DOCTYPE html>
<html>
<head>
  <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no">
  <link href="https://unpkg.com/maplibre-gl@5.6.2/dist/maplibre-gl.css" rel="stylesheet">
  <style>
    html, body, #map { width: 100%; height: 100%; margin: 0; padding: 0; background: #18212b; }
    .maplibregl-ctrl-attrib { font-size: 9px; }
    .pick-cursor { cursor: crosshair !important; }
  </style>
</head>
<body>
<div id="map"></div>
<script src="https://unpkg.com/maplibre-gl@5.6.2/dist/maplibre-gl.js"></script>
<script>
const empty = {type:'FeatureCollection', features:[]};
const map = new maplibregl.Map({
  container:'map',
  center:[44.01,36.19],
  zoom:8,
  pitch:60,
  bearing:-20,
  maxPitch:85,
  style:{
    version:8,
    sources:{
      topo:{type:'raster',tiles:['https://a.tile.opentopomap.org/{z}/{x}/{y}.png'],tileSize:256,attribution:'© OpenStreetMap contributors, SRTM | OpenTopoMap'},
      satellite:{type:'raster',tiles:['https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}'],tileSize:256,attribution:'Tiles © Esri'},
      dem:{type:'raster-dem',tiles:['https://s3.amazonaws.com/elevation-tiles-prod/terrarium/{z}/{x}/{y}.png'],tileSize:256,encoding:'terrarium',maxzoom:15}
    },
    layers:[
      {id:'topo-layer',type:'raster',source:'topo'},
      {id:'satellite-layer',type:'raster',source:'satellite',layout:{visibility:'none'}}
    ]
  }
});
map.addControl(new maplibregl.NavigationControl({visualizePitch:true}), 'top-right');
let pickMode = null;
let mapOptions = {terrain:true,hillshade:true,satellite:false,opacity:1,contrast:0.5,saturation:0.5,exaggeration:1.5};

map.on('load', () => {
  map.addLayer({id:'hillshade-layer',type:'hillshade',source:'dem',layout:{visibility:'visible'},paint:{'hillshade-exaggeration':0.55}});
  map.addSource('waypoints', {type:'geojson',data:empty});
  map.addLayer({id:'waypoint-points',type:'circle',source:'waypoints',paint:{'circle-radius':7,'circle-color':'#ed4242','circle-stroke-width':2,'circle-stroke-color':'#ffffff'}});
  map.addLayer({id:'waypoint-labels',type:'symbol',source:'waypoints',layout:{'text-field':['get','name'],'text-size':12,'text-offset':[0,1.2],'text-anchor':'top'},paint:{'text-color':'#ffffff','text-halo-color':'#222222','text-halo-width':1.5}});
  map.addSource('tracks', {type:'geojson',data:empty});
  map.addLayer({id:'track-lines',type:'line',source:'tracks',paint:{'line-color':'#19e68c','line-width':4,'line-opacity':0.9}});
  map.addSource('routes', {type:'geojson',data:empty});
  map.addLayer({id:'route-lines',type:'line',source:'routes',paint:{'line-color':'#ffb020','line-width':4,'line-dasharray':[2,1]}});
  map.addSource('user-location', {type:'geojson',data:empty});
  map.addLayer({id:'user-accuracy',type:'circle',source:'user-location',paint:{'circle-radius':['interpolate',['linear'],['zoom'],8,8,16,24],'circle-color':'#2e8bff','circle-opacity':0.18}});
  map.addLayer({id:'user-dot',type:'circle',source:'user-location',paint:{'circle-radius':7,'circle-color':'#1687ff','circle-stroke-width':2,'circle-stroke-color':'#ffffff'}});
  window.setMapOptions(mapOptions);
  MapBridge.postMessage(JSON.stringify({type:'ready'}));
});
map.on('click', event => {
  if (!pickMode) return;
  MapBridge.postMessage(JSON.stringify({type:'mapPoint',lat:event.lngLat.lat,lon:event.lngLat.lng,mode:pickMode}));
  if (pickMode === 'waypoint') pickMode = null;
});
window.setPickMode = mode => {
  pickMode = mode;
  map.getCanvas().classList.toggle('pick-cursor', !!mode);
};
window.setMapData = data => {
  if (!map.isStyleLoaded()) return;
  for (const [id, value] of [['waypoints',data.waypoints],['tracks',data.tracks],['routes',data.routes]]) {
    const source = map.getSource(id);
    if (source) source.setData(value || empty);
  }
};
window.setLocation = location => {
  if (!map.isStyleLoaded()) return;
  const source = map.getSource('user-location');
  if (!source) return;
  source.setData(location ? {type:'FeatureCollection',features:[{type:'Feature',properties:{accuracy:location.accuracy},geometry:{type:'Point',coordinates:[location.longitude,location.latitude]}}]} : empty);
};
window.setMapOptions = options => {
  mapOptions = {...mapOptions,...options};
  if (!map.isStyleLoaded()) return;
  map.setLayoutProperty('satellite-layer','visibility',mapOptions.satellite?'visible':'none');
  map.setLayoutProperty('topo-layer','visibility',mapOptions.satellite?'none':'visible');
  map.setLayoutProperty('hillshade-layer','visibility',mapOptions.hillshade && mapOptions.terrain?'visible':'none');
  map.setPaintProperty('topo-layer','raster-opacity',mapOptions.opacity);
  map.setPaintProperty('satellite-layer','raster-opacity',mapOptions.opacity);
  map.setPaintProperty('topo-layer','raster-contrast',(mapOptions.contrast-0.5)*2);
  map.setPaintProperty('satellite-layer','raster-contrast',(mapOptions.contrast-0.5)*2);
  map.setPaintProperty('topo-layer','raster-saturation',(mapOptions.saturation-0.5)*2);
  map.setPaintProperty('satellite-layer','raster-saturation',(mapOptions.saturation-0.5)*2);
  map.setTerrain(mapOptions.terrain?{source:'dem',exaggeration:mapOptions.exaggeration}:null);
};
window.flyTo = (longitude,latitude,zoom) => map.flyTo({center:[longitude,latitude],zoom:zoom,pitch:60,duration:900});
</script>
</body>
</html>
''';
}
