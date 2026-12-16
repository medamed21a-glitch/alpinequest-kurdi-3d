import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show FontFeature;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../models/app_settings.dart';
import '../models/route.dart';
import '../models/track.dart';
import '../models/waypoint.dart';
import '../services/gpx_service.dart';
import '../services/location_service.dart';
import '../services/offline_map_service.dart';
import '../services/storage_service.dart';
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
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  late final WebViewController _controller;
  final LocationService _location = LocationService();
  final TrackRecorder _trackRecorder = TrackRecorder();
  final OfflineMapService _offline = OfflineMapService();
  final StorageService _storage = StorageService();
  final List<Waypoint> _waypoints = [];
  final List<Track> _tracks = [];
  final List<Waypoint> _routeDraft = [];
  final List<MapRoute> _routes = [];
  final List<Waypoint> _measurementPoints = [];
  bool _mapReady = false;
  bool _mapLoadFailed = false;
  bool _mapTileWarningShown = false;
  bool _terrainEnabled = true;
  bool _hillshadeEnabled = true;
  String _mapStyle = 'topographic';
  bool _showStyleOptions = false;
  bool _drawingRoute = false;
  bool _measuring = false;
  bool _threeDimensional = true;
  bool _metric = true;
  bool _followLocation = false;
  bool _storageWarningShown = false;
  Waypoint? _navigationTarget;
  double _mapZoom = 8;
  double _mapLatitude = 36.19;
  double _cameraPitch = 60;
  Waypoint? _inspectedPoint;
  double? _inspectedElevation;
  Timer? _saveTimer;
  Timer? _mapLoadTimer;
  Timer? _recordingUiTimer;
  Timer? _recordingSaveTimer;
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
      );
    _loadMap();
    _location.addListener(_onLocationChanged);
    _trackRecorder.addListener(_onMapDataChanged);
    unawaited(_restoreData());
    unawaited(_offline.load());
  }

  @override
  void dispose() {
    _location.removeListener(_onLocationChanged);
    _trackRecorder.removeListener(_onMapDataChanged);
    _saveTimer?.cancel();
    _mapLoadTimer?.cancel();
    _recordingUiTimer?.cancel();
    _recordingSaveTimer?.cancel();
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
    _followCurrentLocation();
  }

  void _loadMap() {
    _mapLoadTimer?.cancel();
    _mapLoadTimer = Timer(const Duration(seconds: 15), () {
      if (!mounted || _mapReady) return;
      setState(() => _mapLoadFailed = true);
    });
    unawaited(
      _controller.loadHtmlString(_mapHtml).catchError((Object error) {
        if (mounted) setState(() => _mapLoadFailed = true);
      }),
    );
  }

  void _retryMapLoad() {
    if (!mounted) return;
    setState(() {
      _mapReady = false;
      _mapLoadFailed = false;
    });
    _loadMap();
  }

  void _followCurrentLocation() {
    final position = _location.position;
    if (!_mapReady || !_followLocation || position == null) return;
    unawaited(
      _controller.runJavaScript(
        'window.followTo(${position.longitude}, ${position.latitude}, '
        '${_location.heading ?? 0}, ${_threeDimensional ? 60 : 0});',
      ),
    );
  }

  void _toggleFollow() {
    if (_followLocation) {
      setState(() => _followLocation = false);
      return;
    }
    unawaited(_locateMe());
  }

  void _togglePitch() {
    setState(() => _threeDimensional = !_threeDimensional);
    _syncMapOptions();
    _scheduleSave();
  }

  void _selectMapStyle(String style) {
    setState(() {
      _mapStyle = style;
      _showStyleOptions = false;
    });
    _syncMapOptions();
    _scheduleSave();
  }

  Future<void> _showLayers() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => SafeArea(
        child: SingleChildScrollView(
          child: LayerPanel(
            opacity: _opacity,
            contrast: _contrast,
            saturation: _saturation,
            terrainExaggeration: _terrainExaggeration,
            mapStyle: _mapStyle,
            onOpacityChanged: (value) {
              setState(() => _opacity = value);
              _syncMapOptions();
              _scheduleSave();
            },
            onContrastChanged: (value) {
              setState(() => _contrast = value);
              _syncMapOptions();
              _scheduleSave();
            },
            onSaturationChanged: (value) {
              setState(() => _saturation = value);
              _syncMapOptions();
              _scheduleSave();
            },
            onTerrainExaggerationChanged: (value) {
              setState(() => _terrainExaggeration = value);
              _syncMapOptions();
              _scheduleSave();
            },
            onMapStyleChanged: (value) {
              setState(() => _mapStyle = value);
              _syncMapOptions();
              _scheduleSave();
            },
          ),
        ),
      ),
    );
  }

  void _onMapDataChanged() {
    _recordingUiTimer ??= Timer(const Duration(seconds: 1), () {
      _recordingUiTimer = null;
      if (!mounted) return;
      setState(() {});
      _syncMapData();
    });
    _recordingSaveTimer ??= Timer(const Duration(seconds: 20), () {
      _recordingSaveTimer = null;
      _scheduleSave();
    });
  }

  void _onMapMessage(String message) {
    final event = jsonDecode(message) as Map<String, dynamic>;
    switch (event['type']) {
      case 'ready':
        _mapLoadTimer?.cancel();
        _mapLoadFailed = false;
        _mapReady = true;
        if (mounted) setState(() {});
        _syncMapOptions();
        _syncMapData();
        _syncLocation();
        _followCurrentLocation();
        break;
      case 'error':
        if (!_mapReady && mounted) {
          _mapLoadTimer?.cancel();
          setState(() => _mapLoadFailed = true);
        }
        break;
      case 'tileError':
        if (!_mapTileWarningShown && mounted) {
          _mapTileWarningShown = true;
          _showMessage(KurdishText.t('map_tiles_error'));
        }
        break;
      case 'view':
        _mapZoom = (event['zoom'] as num).toDouble();
        _mapLatitude = (event['latitude'] as num).toDouble();
        _cameraPitch = (event['pitch'] as num).toDouble();
        if (mounted) setState(() {});
        break;
      case 'inspect':
        _inspectedPoint = Waypoint(
          lat: (event['lat'] as num).toDouble(),
          lon: (event['lon'] as num).toDouble(),
          name: KurdishText.t('location'),
        );
        _inspectedElevation = (event['elevation'] as num?)?.toDouble();
        if (mounted) setState(() {});
        break;
      case 'mapPoint':
        final latitude = (event['lat'] as num).toDouble();
        final longitude = (event['lon'] as num).toDouble();
        final mode = event['mode'] as String? ?? _pickMode;
        if (mode == 'waypoint') {
          _pickMode = null;
          unawaited(_addWaypointAt(latitude, longitude));
        } else if (mode == 'route' && _drawingRoute) {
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
        } else if (mode == 'measure' && _measuring) {
          _measurementPoints.add(
            Waypoint(
              lat: latitude,
              lon: longitude,
              name: '${KurdishText.t('points')} ${_measurementPoints.length + 1}',
            ),
          );
          _syncMapData();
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

    try {
      final data = await GpxService.parseFile(File(result.first.path!));
      if (data.waypoints.isEmpty && data.tracks.isEmpty) {
        throw const FormatException('No supported map data was found.');
      }
      setState(() {
        _waypoints.addAll(data.waypoints);
        _tracks.addAll(data.tracks);
      });
      _syncMapData();
      _scheduleSave();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${data.waypoints.length} ${KurdishText.t('waypoints')} · '
            '${data.tracks.length} ${KurdishText.t('tracks')}',
          ),
        ),
      );
    } on FormatException {
      _showMessage(KurdishText.t('invalid_file'));
    } on FileSystemException {
      _showMessage(KurdishText.t('file_read_error'));
    }
  }

  Future<void> _exportFile() async {
    final format = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                KurdishText.t('export'),
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            for (final extension in ['gpx', 'kml', 'geojson', 'csv'])
              ListTile(
                leading: const Icon(Icons.insert_drive_file_outlined),
                title: Text(extension.toUpperCase()),
                onTap: () => Navigator.pop(context, extension),
              ),
          ],
        ),
      ),
    );
    if (format == null) return;

    final exportTracks = [
      ..._allTracks,
      ..._routes.map(
        (route) => Track(
          name: route.name,
          points: route.waypoints
              .map((point) => TrackPoint(lat: point.lat, lon: point.lon))
              .toList(),
        ),
      ),
    ];
    final content = switch (format) {
      'kml' => GpxService.toKml(_waypoints, tracks: exportTracks),
      'geojson' => GpxService.toGeoJson(_waypoints, exportTracks),
      'csv' => GpxService.toCsv(_waypoints),
      _ => GpxService.toGpx(_waypoints, exportTracks),
    };
    try {
      final saved = await FilePicker.saveFile(
        fileName: 'alpinequest.$format',
        bytes: Uint8List.fromList(utf8.encode(content)),
        mimeType: switch (format) {
          'kml' => 'application/vnd.google-earth.kml+xml',
          'geojson' => 'application/geo+json',
          'csv' => 'text/csv',
          _ => 'application/gpx+xml',
        },
      );
      if (saved != null) _showMessage(KurdishText.t('export_saved'));
    } on PlatformException {
      _showMessage(KurdishText.t('export_error'));
    } on FileSystemException {
      _showMessage(KurdishText.t('export_error'));
    }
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
    _scheduleSave();
  }

  void _beginWaypointPick() {
    if (!_mapReady) {
      _showMessage(KurdishText.t('map_unavailable'));
      return;
    }
    _drawingRoute = false;
    _measuring = false;
    _pickMode = 'waypoint';
    _setMapPickMode('waypoint');
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(KurdishText.t('tap_map_to_add'))));
    setState(() {});
  }

  void _toggleRouteDrawing() {
    if (!_mapReady) {
      _showMessage(KurdishText.t('map_unavailable'));
      return;
    }
    if (_drawingRoute) {
      _drawingRoute = false;
      _pickMode = null;
      _setMapPickMode(null);
      if (_routeDraft.length > 1) {
        _routes.add(
          MapRoute(
            name: '${KurdishText.t('routes')} ${_routes.length + 1}',
            waypoints: List<Waypoint>.from(_routeDraft),
          ),
        );
      }
      _routeDraft.clear();
      _syncMapData();
      _scheduleSave();
    } else {
      _measuring = false;
      _measurementPoints.clear();
      _drawingRoute = true;
      _pickMode = 'route';
      _setMapPickMode('route');
    }
    _syncMapData();
    setState(() {});
  }

  void _toggleMeasurement() {
    if (!_mapReady) {
      _showMessage(KurdishText.t('map_unavailable'));
      return;
    }
    if (_measuring) {
      _measuring = false;
      _pickMode = null;
      _setMapPickMode(null);
    } else {
      _drawingRoute = false;
      _routeDraft.clear();
      _measuring = true;
      _measurementPoints.clear();
      _pickMode = 'measure';
      _setMapPickMode('measure');
    }
    _syncMapData();
    setState(() {});
  }

  void _clearMeasurement() {
    _measurementPoints.clear();
    _syncMapData();
    setState(() {});
  }

  void _undoMeasurementPoint() {
    if (_measurementPoints.isEmpty) return;
    _measurementPoints.removeLast();
    _syncMapData();
    setState(() {});
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> _restoreData() async {
    try {
      final saved = await _storage.load();
      if (!mounted) return;
      setState(() {
        _waypoints
          ..clear()
          ..addAll(saved.waypoints);
        _routes
          ..clear()
          ..addAll(saved.routes);
        _tracks
          ..clear()
          ..addAll(saved.tracks);
        _metric = saved.settings.metric;
        _terrainEnabled = saved.settings.terrainEnabled;
        _hillshadeEnabled = saved.settings.hillshadeEnabled;
        _threeDimensional = saved.settings.threeDimensional;
        _mapStyle = saved.settings.mapStyle;
        _opacity = saved.settings.opacity;
        _contrast = saved.settings.contrast;
        _saturation = saved.settings.saturation;
        _terrainExaggeration = saved.settings.terrainExaggeration;
      });
      if (['kmr', 'ckb', 'en'].contains(saved.settings.localeCode)) {
        widget.onLocaleChanged(Locale(saved.settings.localeCode));
      }
      _syncMapOptions();
      _syncMapData();
    } on FormatException {
      _showMessage(KurdishText.t('storage_read_error'));
    } on FileSystemException {
      _showMessage(KurdishText.t('storage_read_error'));
    } on TypeError {
      _showMessage(KurdishText.t('storage_read_error'));
    }
  }

  void _scheduleSave() {
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 350), () {
      unawaited(_saveData());
    });
  }

  Future<void> _saveData() async {
    try {
      await _storage.save(
        StoredAppData(
          settings: AppSettings(
            localeCode: KurdishText.locale.languageCode,
            metric: _metric,
            terrainEnabled: _terrainEnabled,
            hillshadeEnabled: _hillshadeEnabled,
            threeDimensional: _threeDimensional,
            mapStyle: _mapStyle,
            opacity: _opacity,
            contrast: _contrast,
            saturation: _saturation,
            terrainExaggeration: _terrainExaggeration,
          ),
          waypoints: List.unmodifiable(_waypoints),
          routes: List.unmodifiable(_routes),
          tracks: List.unmodifiable([
            ..._tracks,
            ..._trackRecorder.tracks,
            if (_trackRecorder.currentTrack case final current?) current,
          ]),
        ),
      );
      _storageWarningShown = false;
    } on FileSystemException {
      if (!_storageWarningShown) {
        _storageWarningShown = true;
        _showMessage(KurdishText.t('storage_write_error'));
      }
    }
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
    _followLocation = true;
    if (mounted) setState(() {});
    if (_mapReady) {
      await _controller.runJavaScript(
        'window.followTo(${position.longitude}, ${position.latitude}, '
        '${_location.heading ?? 0}, ${_threeDimensional ? 60 : 0});',
      );
    }
  }

  Future<void> _openSettings() async {
    final scaffold = _scaffoldKey.currentState;
    if (scaffold?.isDrawerOpen ?? false) {
      scaffold!.closeDrawer();
      await Future<void>.delayed(const Duration(milliseconds: 300));
    }
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SettingsScreen(
          terrainEnabled: _terrainEnabled,
          hillshadeEnabled: _hillshadeEnabled,
          threeDimensional: _threeDimensional,
          metric: _metric,
          onTerrainChanged: (value) {
            setState(() => _terrainEnabled = value);
            _syncMapOptions();
            _scheduleSave();
          },
          onHillshadeChanged: (value) {
            setState(() => _hillshadeEnabled = value);
            _syncMapOptions();
            _scheduleSave();
          },
          onThreeDimensionalChanged: (value) {
            setState(() => _threeDimensional = value);
            _syncMapOptions();
            _scheduleSave();
          },
          onMetricChanged: (value) {
            setState(() => _metric = value);
            _scheduleSave();
          },
          onLocaleChanged: (locale) {
            widget.onLocaleChanged(locale);
            _scheduleSave();
          },
        ),
      ),
    );
  }

  Future<void> _openTools() async {
    final scaffold = _scaffoldKey.currentState;
    if (scaffold?.isDrawerOpen ?? false) {
      scaffold!.closeDrawer();
      await Future<void>.delayed(const Duration(milliseconds: 300));
    }
    if (!mounted) return;
    await _showTools();
  }

  Future<void> _showTools() async {
    await showModalBottomSheet<void>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.straighten),
              title: Text(KurdishText.t('measure')),
              onTap: () {
                Navigator.pop(context);
                _toggleMeasurement();
              },
            ),
            ListTile(
              leading: const Icon(Icons.search),
              title: Text(KurdishText.t('search_coordinates')),
              onTap: () {
                Navigator.pop(context);
                unawaited(_searchCoordinates());
              },
            ),
            ListTile(
              leading: const Icon(Icons.my_location),
              title: Text(KurdishText.t('current_location')),
              onTap: () {
                Navigator.pop(context);
                unawaited(_locateMe());
              },
            ),
            ListTile(
              leading: const Icon(Icons.content_copy),
              title: Text(KurdishText.t('copy_coordinates')),
              onTap: () {
                Navigator.pop(context);
                unawaited(_copyCoordinates());
              },
            ),
            ListTile(
              leading: const Icon(Icons.explore_outlined),
              title: Text(KurdishText.t('north')),
              onTap: () {
                Navigator.pop(context);
                if (!_mapReady) {
                  _showMessage(KurdishText.t('map_unavailable'));
                  return;
                }
                unawaited(_controller.runJavaScript('window.northUp();'));
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _searchCoordinates() async {
    final controller = TextEditingController();
    final value = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(KurdishText.t('search_coordinates')),
        content: TextField(
          controller: controller,
          keyboardType: const TextInputType.numberWithOptions(
            decimal: true,
            signed: true,
          ),
          decoration: const InputDecoration(hintText: '36.19, 44.01'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(KurdishText.t('cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: Text(KurdishText.t('search')),
          ),
        ],
      ),
    );
    final input = controller.text;
    controller.dispose();
    if (value == null) return;
    final coordinates = input
        .trim()
        .split(RegExp(r'[,;\s]+'))
        .map(double.tryParse)
        .whereType<double>()
        .toList();
    if (coordinates.length < 2 ||
        coordinates[0] < -90 ||
        coordinates[0] > 90 ||
        !coordinates[0].isFinite ||
        coordinates[1] < -180 ||
        coordinates[1] > 180 ||
        !coordinates[1].isFinite) {
      _showMessage(KurdishText.t('invalid_coordinates'));
      return;
    }
    if (!_mapReady) {
      _showMessage(KurdishText.t('map_unavailable'));
      return;
    }
    unawaited(
      _controller.runJavaScript(
        'window.flyTo(${coordinates[1]}, ${coordinates[0]}, 13);',
      ),
    );
  }

  String get _scaleLabel {
    final metersPerPixel =
        156543.03392 *
        math.cos(_mapLatitude * math.pi / 180) /
        math.pow(2, _mapZoom).toDouble();
    return _formatDistance(metersPerPixel * 80);
  }

  Widget _buildInspectionCard() {
    final point = _inspectedPoint!;
    final elevation = _inspectedElevation;
    return Card(
      child: ListTile(
        dense: true,
        leading: const Icon(Icons.terrain, color: Color(0xFF35C7A1)),
        title: Text(
          '${point.lat.toStringAsFixed(5)}, ${point.lon.toStringAsFixed(5)}',
        ),
        subtitle: Text(
          '${KurdishText.t('elevation')}: '
          '${elevation == null ? '—' : _formatRecordedElevation(elevation)} '
          '${_metric ? 'm' : 'ft'} · ${KurdishText.t('elevation_estimate')}',
        ),
        trailing: IconButton(
          tooltip: KurdishText.t('clear'),
          onPressed: () => setState(() => _inspectedPoint = null),
          icon: const Icon(Icons.close),
        ),
      ),
    );
  }

  Widget _buildNavigationCard() {
    final target = _navigationTarget!;
    final position = _location.position;
    final distance = position == null
        ? null
        : Geolocator.distanceBetween(
            position.latitude,
            position.longitude,
            target.lat,
            target.lon,
          );
    final bearing = position == null
        ? null
        : Geolocator.bearingBetween(
            position.latitude,
            position.longitude,
            target.lat,
            target.lon,
          );
    return Card(
      child: ListTile(
        dense: true,
        leading: const Icon(
          Icons.assistant_navigation,
          color: Color(0xFF35C7A1),
        ),
        title: Text('${KurdishText.t('target')}: ${target.name}'),
        subtitle: Text(
          distance == null
              ? '${target.lat.toStringAsFixed(5)}, ${target.lon.toStringAsFixed(5)}'
              : '${_formatDistance(distance)} · '
                    '${KurdishText.t('bearing')}: ${bearing!.round()}°',
        ),
        trailing: IconButton(
          tooltip: KurdishText.t('clear'),
          onPressed: () {
            _navigationTarget = null;
            _syncMapData();
            setState(() {});
          },
          icon: const Icon(Icons.close),
        ),
      ),
    );
  }

  void _syncMapOptions() {
    if (!_mapReady) return;
    final options = {
      'mapStyle': _mapStyle,
      'terrain': _terrainEnabled,
      'hillshade': _hillshadeEnabled,
      'opacity': _opacity,
      'contrast': _contrast,
      'saturation': _saturation,
      'exaggeration': _terrainExaggeration,
      'pitch': _threeDimensional ? 60 : 0,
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
        ..._routes.map((route) => route.waypoints),
        if (_routeDraft.length > 1) _routeDraft,
      ]),
      'measurements': _lineCollection([
        if (_measurementPoints.length > 1) _measurementPoints,
      ]),
      'navigation': _navigationCollection(),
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
    _syncNavigation();
  }

  Map<String, dynamic> _navigationCollection() {
    final position = _location.position;
    final target = _navigationTarget;
    if (position == null || target == null) {
      return _lineCollection(const []);
    }
    return _lineCollection([
      [
        Waypoint(lat: position.latitude, lon: position.longitude, name: ''),
        target,
      ],
    ]);
  }

  void _syncNavigation() {
    if (!_mapReady) return;
    final data = jsonEncode(_navigationCollection());
    unawaited(_controller.runJavaScript('window.setNavigation($data);'));
  }

  void _navigateToWaypoint(Waypoint waypoint) {
    _navigationTarget = waypoint;
    unawaited(
      _controller.runJavaScript(
        'window.flyTo(${waypoint.lon}, ${waypoint.lat}, 14);',
      ),
    );
    _syncMapData();
    if (mounted) setState(() {});
  }

  void _focusRoute(MapRoute route) {
    final coordinates = route.waypoints
        .map((point) => [point.lon, point.lat])
        .toList();
    unawaited(
      _controller.runJavaScript(
        'window.fitRoute(${jsonEncode(coordinates)});',
      ),
    );
  }

  void _deleteRoute(MapRoute route) {
    _routes.remove(route);
    _syncMapData();
    _scheduleSave();
    setState(() {});
  }

  void _deleteTrack(Track track) {
    if (!_tracks.remove(track)) {
      final index = _trackRecorder.tracks.indexOf(track);
      if (index >= 0) _trackRecorder.removeTrack(index);
    }
    _syncMapData();
    _scheduleSave();
    setState(() {});
  }

  void _playTrackPoint(TrackPoint point) {
    unawaited(
      _controller.runJavaScript(
        'window.flyTo(${point.lon}, ${point.lat}, 15);',
      ),
    );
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

  double _measurementAreaSquareMeters() {
    if (_measurementPoints.length < 3) return 0;
    var area = 0.0;
    for (var index = 0; index < _measurementPoints.length; index++) {
      final current = _measurementPoints[index];
      final next = _measurementPoints[(index + 1) % _measurementPoints.length];
      final latitude1 = current.lat * math.pi / 180;
      final latitude2 = next.lat * math.pi / 180;
      final longitudeDelta = (next.lon - current.lon) * math.pi / 180;
      area += longitudeDelta * (2 + math.sin(latitude1) + math.sin(latitude2));
    }
    return (area * 6371008.8 * 6371008.8 / 2).abs();
  }

  String _formatDistance(double meters) {
    if (_metric) {
      return meters < 1000
          ? '${meters.toStringAsFixed(0)} m'
          : '${(meters / 1000).toStringAsFixed(2)} km';
    }
    final feet = meters * 3.28084;
    return feet < 5280
        ? '${feet.toStringAsFixed(0)} ft'
        : '${(feet / 5280).toStringAsFixed(2)} mi';
  }

  String _formatDuration(Duration duration) {
    final hours = duration.inHours.toString().padLeft(2, '0');
    final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$hours:$minutes:$seconds';
  }

  Future<void> _toggleTrackRecording() async {
    if (_trackRecorder.isRecording) {
      if (_trackRecorder.isPaused) {
        if (!await _trackRecorder.resume()) {
          _showMessage(KurdishText.t('location_denied'));
        }
      } else {
        _trackRecorder.pause();
      }
    } else if (!await _trackRecorder.start()) {
      _showMessage(KurdishText.t('location_denied'));
    }
    if (mounted) setState(() {});
  }

  void _finishTrackRecording() {
    _trackRecorder.stop();
    _scheduleSave();
    if (mounted) setState(() {});
  }

  Future<void> _copyCoordinates() async {
    if (_location.position == null) await _locateMe();
    final position = _location.position;
    if (position == null || !mounted) return;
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
            'properties': {
              'name': point.name,
              'icon': point.icon,
              'color': point.color,
            },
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
      key: _scaffoldKey,
      appBar: AppBar(
        title: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.asset(
                'assets/app_logo.png',
                width: 38,
                height: 38,
                fit: BoxFit.cover,
              ),
            ),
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
                color: const Color(0xFF0F1419),
                child: Center(
                  child: _mapLoadFailed
                      ? Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.wifi_off,
                                size: 44,
                                color: Color(0xFFFFC46B),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                KurdishText.t('map_load_error'),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 16),
                              FilledButton.icon(
                                onPressed: _retryMapLoad,
                                icon: const Icon(Icons.refresh),
                                label: Text(KurdishText.t('retry')),
                              ),
                            ],
                          ),
                        )
                      : Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 82,
                              height: 82,
                              decoration: BoxDecoration(
                                color: const Color(0xFF1A212B),
                                borderRadius: BorderRadius.circular(26),
                                border: Border.all(
                                  color: const Color(0xFF2ECC71),
                                  width: 1.5,
                                ),
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(24),
                                child: Image.asset(
                                  'assets/app_logo.png',
                                  fit: BoxFit.cover,
                                ),
                              ),
                            ),
                            const SizedBox(height: 18),
                            Text(
                              KurdishText.t('app_name'),
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            const SizedBox(height: 12),
                            const SizedBox(
                              width: 140,
                              child: LinearProgressIndicator(),
                            ),
                            const SizedBox(height: 10),
                            Text(KurdishText.t('map_loading')),
                          ],
                        ),
                ),
              ),
            ),
          PositionedDirectional(
            top: _showStyleOptions ? 320 : 84,
            start: 12,
            end: 76,
            child: _buildLocationCard(),
          ),
          if (_navigationTarget != null)
            PositionedDirectional(
              top: _showStyleOptions ? 394 : 158,
              start: 12,
              end: 76,
              child: _buildNavigationCard(),
            ),
          if (_inspectedPoint != null && _navigationTarget == null)
            PositionedDirectional(
              top: _showStyleOptions ? 394 : 158,
              start: 12,
              end: 76,
              child: _buildInspectionCard(),
            ),
          PositionedDirectional(
            top: 12,
            start: 12,
            child: CompassWidget(
              heading: _location.heading,
              onTap: _mapReady
                  ? () => unawaited(
                      _controller.runJavaScript('window.northUp();'),
                    )
                  : null,
            ),
          ),
          PositionedDirectional(
            top: 12,
            end: 12,
            child: ActionChip(
              avatar: Icon(
                _mapStyle == 'satellite' || _mapStyle == 'hybrid'
                    ? Icons.satellite_alt
                    : Icons.map_outlined,
              ),
              label: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(KurdishText.t(_mapStyle)),
                  Icon(
                    _showStyleOptions
                        ? Icons.expand_less
                        : Icons.expand_more,
                    size: 18,
                  ),
                ],
              ),
              onPressed: () =>
                  setState(() => _showStyleOptions = !_showStyleOptions),
            ),
          ),
          if (_showStyleOptions)
            PositionedDirectional(
              top: 60,
              end: 12,
              child: Card(
                child: SizedBox(
                  width: 230,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Padding(
                        padding: const EdgeInsetsDirectional.fromSTEB(
                          16,
                          12,
                          16,
                          4,
                        ),
                        child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: Text(
                            KurdishText.t('map_style'),
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                        ),
                      ),
                      for (final style in const [
                        'topographic',
                        'satellite',
                        'hybrid',
                        'dark_map',
                      ])
                        ListTile(
                          dense: true,
                          leading: Icon(
                            style == 'satellite' || style == 'hybrid'
                                ? Icons.satellite_alt
                                : style == 'dark_map'
                                ? Icons.dark_mode
                                : Icons.map_outlined,
                          ),
                          title: Text(KurdishText.t(style)),
                          trailing: _mapStyle == style
                              ? const Icon(
                                  Icons.check_circle,
                                  color: Color(0xFF35C7A1),
                                )
                              : null,
                          onTap: () => _selectMapStyle(style),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          PositionedDirectional(
            top: _navigationTarget != null || _inspectedPoint != null
                ? (_showStyleOptions ? 490 : 254)
                : (_showStyleOptions ? 414 : 194),
            end: 12,
            child: Column(
              children: [
                TerrainToggle(
                  value: _terrainEnabled,
                  onChanged: (value) {
                    setState(() => _terrainEnabled = value);
                    _syncMapOptions();
                    _scheduleSave();
                  },
                ),
                IconButton.filledTonal(
                  tooltip: KurdishText.t(
                    _threeDimensional
                        ? 'two_dimensional'
                        : 'three_dimensional',
                  ),
                  onPressed: _togglePitch,
                  icon: Icon(
                    _threeDimensional ? Icons.view_in_ar : Icons.view_agenda,
                  ),
                ),
                IconButton.filledTonal(
                  tooltip: KurdishText.t(
                    _followLocation ? 'free_map' : 'follow_location',
                  ),
                  onPressed: _toggleFollow,
                  icon: Icon(
                    _followLocation ? Icons.gps_fixed : Icons.gps_not_fixed,
                  ),
                ),
                IconButton.filledTonal(
                  tooltip: KurdishText.t('zoom_in'),
                  onPressed: _mapReady
                      ? () => unawaited(
                          _controller.runJavaScript('window.zoomBy(1);'),
                        )
                      : null,
                  icon: const Icon(Icons.add),
                ),
                IconButton.filledTonal(
                  tooltip: KurdishText.t('zoom_out'),
                  onPressed: _mapReady
                      ? () => unawaited(
                          _controller.runJavaScript('window.zoomBy(-1);'),
                        )
                      : null,
                  icon: const Icon(Icons.remove),
                ),
              ],
            ),
          ),
          if (_drawingRoute || _measuring)
            PositionedDirectional(
              bottom: 108,
              start: 12,
              end: 12,
              child: _buildRouteSummary(),
            )
          else if (_trackRecorder.isRecording)
            PositionedDirectional(
              bottom: 108,
              start: 12,
              end: 12,
              child: _buildTrackStatus(),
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
                  Wrap(
                    spacing: 10,
                    children: [
                      Text(
                        position == null
                            ? KurdishText.t('gps_unavailable')
                            : '${KurdishText.t('gps_accuracy')}: '
                                  '${position.accuracy.toStringAsFixed(0)} m',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                      if (position != null && position.altitude.isFinite)
                        Text(
                          '${KurdishText.t('elevation')}: '
                          '${_metric ? position.altitude.toStringAsFixed(0) : (position.altitude * 3.28084).toStringAsFixed(0)} '
                          '${_metric ? 'm' : 'ft'}',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                        ),
                      Text(
                        '${KurdishText.t(_mapStyle)} · '
                        '${_cameraPitch.round()}° · '
                        '${KurdishText.t('scale')}: $_scaleLabel',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRouteSummary() {
    final points = _measuring ? _measurementPoints : _routeDraft;
    final distance = _routeDistanceMeters(points);
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.straighten, color: Color(0xFFFFC46B)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '${KurdishText.t(_measuring ? 'measure' : 'route_summary')}: '
                '${_formatDistance(distance)} · '
                '${points.length} ${KurdishText.t('points')}'
                '${_measuring && points.length >= 3 ? ' · ${KurdishText.t('area')}: ${_formatArea(_measurementAreaSquareMeters())}' : ''}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelLarge,
              ),
            ),
            if (_measuring && points.isNotEmpty)
              IconButton(
                tooltip: KurdishText.t('undo'),
                onPressed: _undoMeasurementPoint,
                icon: const Icon(Icons.undo),
              ),
            if (_measuring && points.isNotEmpty)
              IconButton(
                tooltip: KurdishText.t('clear'),
                onPressed: _clearMeasurement,
                icon: const Icon(Icons.delete_outline),
              ),
          ],
        ),
      ),
    );
  }

  String _formatArea(double squareMeters) {
    if (_metric) {
      return squareMeters >= 1000000
          ? '${(squareMeters / 1000000).toStringAsFixed(2)} km²'
          : '${squareMeters.toStringAsFixed(0)} m²';
    }
    return '${(squareMeters / 4046.856).toStringAsFixed(2)} ac';
  }

  Widget _buildTrackStatus() {
    final recorder = _trackRecorder;
    final speed = recorder.currentSpeed * (_metric ? 3.6 : 2.23694);
    final averageSpeed = recorder.averageSpeed * (_metric ? 3.6 : 2.23694);
    final speedUnit = _metric ? 'km/h' : 'mph';
    final gain = recorder.elevationGain * (_metric ? 1 : 3.28084);
    final elevationUnit = _metric ? 'm' : 'ft';
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 4,
          children: [
            _stat('${KurdishText.t('duration')}: ${_formatDuration(recorder.duration)}'),
            _stat('${KurdishText.t('distance')}: ${_formatDistance(recorder.distanceMeters)}'),
            _stat('${KurdishText.t('speed')}: ${speed.toStringAsFixed(1)} $speedUnit'),
            _stat('${KurdishText.t('average_speed')}: ${averageSpeed.toStringAsFixed(1)} $speedUnit'),
            _stat('${KurdishText.t('elevation_gain')}: ${gain.toStringAsFixed(0)} $elevationUnit'),
            _stat(
              '${KurdishText.t('minimum_elevation')}: '
              '${_formatRecordedElevation(recorder.minimumElevation)} $elevationUnit',
            ),
            _stat(
              '${KurdishText.t('maximum_elevation')}: '
              '${_formatRecordedElevation(recorder.maximumElevation)} $elevationUnit',
            ),
          ],
        ),
      ),
    );
  }

  String _formatRecordedElevation(double? elevation) => elevation == null
      ? '—'
      : (elevation * (_metric ? 1 : 3.28084)).toStringAsFixed(0);

  Widget _stat(String value) => Text(
    value,
    style: Theme.of(context).textTheme.labelMedium?.copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    ),
  );

  Widget _buildToolBar() {
    return Card(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
            _toolButton(
              icon: Icons.layers_outlined,
              label: KurdishText.t('layers'),
              onPressed: _showLayers,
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
              icon: _measuring ? Icons.straighten : Icons.square_foot,
              label: KurdishText.t(_measuring ? 'finish_measurement' : 'measure'),
              onPressed: _toggleMeasurement,
              selected: _measuring,
            ),
            _toolButton(
              icon: _trackRecorder.isRecording
                  ? (_trackRecorder.isPaused
                        ? Icons.play_circle_outline
                        : Icons.pause_circle_outline)
                  : Icons.fiber_manual_record,
              label: KurdishText.t(
                !_trackRecorder.isRecording
                    ? 'record_track'
                    : _trackRecorder.isPaused
                    ? 'resume_recording'
                    : 'pause_recording',
              ),
              onPressed: _toggleTrackRecording,
              selected: _trackRecorder.isRecording,
            ),
            if (_trackRecorder.isRecording)
              _toolButton(
                icon: Icons.stop_circle_outlined,
                label: KurdishText.t('finish_recording'),
                onPressed: _finishTrackRecording,
                selected: true,
              ),
            _toolButton(
              icon: Icons.file_open_outlined,
              label: KurdishText.t('import_gpx'),
              onPressed: _importFile,
            ),
            _toolButton(
              icon: Icons.search,
              label: KurdishText.t('search_coordinates'),
              onPressed: _searchCoordinates,
            ),
            ],
          ),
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
    return SizedBox(
      width: 72,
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
            ListTile(
              leading: const Icon(Icons.layers_outlined),
              title: Text(KurdishText.t('map_style')),
            ),
            for (final style in const [
              'topographic',
              'satellite',
              'hybrid',
              'dark_map',
            ])
              ListTile(
                dense: true,
                leading: Icon(
                  style == 'satellite' || style == 'hybrid'
                      ? Icons.satellite_alt
                      : style == 'dark_map'
                      ? Icons.dark_mode
                      : Icons.map_outlined,
                ),
                title: Text(KurdishText.t(style)),
                trailing: _mapStyle == style
                    ? const Icon(Icons.check_circle, color: Color(0xFF35C7A1))
                    : null,
                onTap: () {
                  _selectMapStyle(style);
                  _scaffoldKey.currentState?.closeDrawer();
                },
              ),
            ListTile(
              leading: const Icon(Icons.place),
              title: Text(KurdishText.t('waypoints')),
              onTap: () async {
                _scaffoldKey.currentState?.closeDrawer();
                await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => WaypointsScreen(
                      waypoints: _waypoints,
                      onNavigate: _navigateToWaypoint,
                    ),
                  ),
                );
                if (mounted) {
                  setState(() {});
                  _syncMapData();
                  _scheduleSave();
                }
              },
            ),
            ListTile(
              leading: const Icon(Icons.timeline),
              title: Text(KurdishText.t('routes_tracks')),
              onTap: () async {
                _scaffoldKey.currentState?.closeDrawer();
                await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => TracksScreen(
                      tracks: _allTracks,
                      routes: _routes,
                      onPlaybackPoint: _playTrackPoint,
                      onRouteSelected: _focusRoute,
                      onRouteDeleted: _deleteRoute,
                      onTrackDeleted: _deleteTrack,
                    ),
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.build_outlined),
              title: Text(KurdishText.t('tools')),
              onTap: _openTools,
            ),
            ListTile(
              leading: const Icon(Icons.cloud_off),
              title: Text(KurdishText.t('offline')),
              onTap: () async {
                _scaffoldKey.currentState?.closeDrawer();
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
              onTap: _openSettings,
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
  <link href="https://unpkg.com/maplibre-gl@5.6.2/dist/maplibre-gl.css"
        rel="stylesheet"
        onerror="this.onerror=null;this.href='https://cdn.jsdelivr.net/npm/maplibre-gl@5.6.2/dist/maplibre-gl.css';">
  <style>
    html, body, #map { width: 100%; height: 100%; margin: 0; padding: 0; background: #18212b; }
    .maplibregl-ctrl-attrib { font-size: 9px; }
    .pick-cursor { cursor: crosshair !important; }
  </style>
</head>
<body>
<div id="map"></div>
<script>
window.onerror = function() {
  try { MapBridge.postMessage(JSON.stringify({type:'error'})); } catch (_) {}
  return false;
};
</script>
<script src="https://unpkg.com/maplibre-gl@5.6.2/dist/maplibre-gl.js"
        onerror="this.onerror=null;this.src='https://cdn.jsdelivr.net/npm/maplibre-gl@5.6.2/dist/maplibre-gl.js';"></script>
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
      dark:{type:'raster',tiles:['https://basemaps.cartocdn.com/dark_all/{z}/{x}/{y}.png'],tileSize:256,attribution:'© OpenStreetMap contributors © CARTO'},
      dem:{type:'raster-dem',tiles:['https://s3.amazonaws.com/elevation-tiles-prod/terrarium/{z}/{x}/{y}.png'],tileSize:256,encoding:'terrarium',maxzoom:15}
    },
    layers:[
      {id:'topo-layer',type:'raster',source:'topo'},
      {id:'satellite-layer',type:'raster',source:'satellite',layout:{visibility:'none'}},
      {id:'dark-layer',type:'raster',source:'dark',layout:{visibility:'none'}}
    ]
  }
});
let pickMode = null;
let mapOptions = {terrain:true,hillshade:true,mapStyle:'topographic',opacity:1,contrast:0.5,saturation:0.5,exaggeration:1.5,pitch:60};

map.on('load', () => {
  map.addLayer({id:'hillshade-layer',type:'hillshade',source:'dem',layout:{visibility:'visible'},paint:{'hillshade-exaggeration':0.55}});
  map.addSource('waypoints', {type:'geojson',data:empty});
  map.addLayer({id:'waypoint-points',type:'circle',source:'waypoints',paint:{'circle-radius':7,'circle-color':['coalesce',['get','color'],'#E74C3C'],'circle-stroke-width':2,'circle-stroke-color':'#ffffff'}});
  map.addLayer({id:'waypoint-labels',type:'symbol',source:'waypoints',layout:{'text-field':['get','name'],'text-size':12,'text-offset':[0,1.2],'text-anchor':'top'},paint:{'text-color':'#ffffff','text-halo-color':'#222222','text-halo-width':1.5}});
  map.addSource('tracks', {type:'geojson',data:empty});
  map.addLayer({id:'track-lines',type:'line',source:'tracks',paint:{'line-color':'#19e68c','line-width':4,'line-opacity':0.9}});
  map.addSource('routes', {type:'geojson',data:empty});
  map.addLayer({id:'route-lines',type:'line',source:'routes',paint:{'line-color':'#ffb020','line-width':4,'line-dasharray':[2,1]}});
  map.addSource('measurements', {type:'geojson',data:empty});
  map.addLayer({id:'measurement-lines',type:'line',source:'measurements',paint:{'line-color':'#b27cff','line-width':3,'line-dasharray':[1,1]}});
  map.addSource('navigation', {type:'geojson',data:empty});
  map.addLayer({id:'navigation-line',type:'line',source:'navigation',paint:{'line-color':'#00d084','line-width':3,'line-dasharray':[2,2]}});
  map.addSource('user-location', {type:'geojson',data:empty});
  map.addLayer({id:'user-accuracy',type:'circle',source:'user-location',paint:{'circle-radius':['interpolate',['linear'],['zoom'],8,8,16,24],'circle-color':'#2e8bff','circle-opacity':0.18}});
  map.addLayer({id:'user-dot',type:'circle',source:'user-location',paint:{'circle-radius':7,'circle-color':'#1687ff','circle-stroke-width':2,'circle-stroke-color':'#ffffff'}});
  window.setMapOptions(mapOptions);
  MapBridge.postMessage(JSON.stringify({type:'ready'}));
});
map.on('moveend', () => {
  const center = map.getCenter();
  MapBridge.postMessage(JSON.stringify({
    type:'view',
    latitude:center.lat,
    zoom:map.getZoom(),
    pitch:map.getPitch()
  }));
});
map.on('error', event => {
  if (event.sourceId) {
    try { MapBridge.postMessage(JSON.stringify({type:'tileError'})); } catch (_) {}
  }
});
map.on('click', event => {
  if (!pickMode) {
    let elevation = null;
    try { elevation = map.queryTerrainElevation(event.lngLat); } catch (_) {}
    MapBridge.postMessage(JSON.stringify({
      type:'inspect',
      lat:event.lngLat.lat,
      lon:event.lngLat.lng,
      elevation:elevation
    }));
    return;
  }
  MapBridge.postMessage(JSON.stringify({type:'mapPoint',lat:event.lngLat.lat,lon:event.lngLat.lng,mode:pickMode}));
  if (pickMode === 'waypoint') pickMode = null;
});
map.on('contextmenu', event => {
  event.preventDefault();
  MapBridge.postMessage(JSON.stringify({type:'mapPoint',lat:event.lngLat.lat,lon:event.lngLat.lng,mode:'waypoint'}));
});
window.setPickMode = mode => {
  pickMode = mode;
  map.getCanvas().classList.toggle('pick-cursor', !!mode);
};
window.setMapData = data => {
  if (!map.isStyleLoaded()) return;
  for (const [id, value] of [['waypoints',data.waypoints],['tracks',data.tracks],['routes',data.routes],['measurements',data.measurements],['navigation',data.navigation]]) {
    const source = map.getSource(id);
    if (source) source.setData(value || empty);
  }
};
window.setNavigation = data => {
  if (!map.isStyleLoaded()) return;
  const source = map.getSource('navigation');
  if (source) source.setData(data || empty);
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
  const style = mapOptions.mapStyle || 'topographic';
  map.setLayoutProperty('satellite-layer','visibility',style==='satellite'||style==='hybrid'?'visible':'none');
  map.setLayoutProperty('topo-layer','visibility',style==='topographic'||style==='hybrid'?'visible':'none');
  map.setLayoutProperty('dark-layer','visibility',style==='dark_map'?'visible':'none');
  map.setLayoutProperty('hillshade-layer','visibility',mapOptions.hillshade && mapOptions.terrain?'visible':'none');
  map.setPaintProperty('topo-layer','raster-opacity',mapOptions.opacity*(style==='hybrid'?0.68:1));
  map.setPaintProperty('satellite-layer','raster-opacity',mapOptions.opacity);
  map.setPaintProperty('dark-layer','raster-opacity',mapOptions.opacity);
  map.setPaintProperty('topo-layer','raster-contrast',(mapOptions.contrast-0.5)*2);
  map.setPaintProperty('satellite-layer','raster-contrast',(mapOptions.contrast-0.5)*2);
  map.setPaintProperty('topo-layer','raster-saturation',(mapOptions.saturation-0.5)*2);
  map.setPaintProperty('satellite-layer','raster-saturation',(mapOptions.saturation-0.5)*2);
  map.setTerrain(mapOptions.terrain?{source:'dem',exaggeration:mapOptions.exaggeration}:null);
  map.setPitch(mapOptions.pitch);
};
window.flyTo = (longitude,latitude,zoom) => map.flyTo({center:[longitude,latitude],zoom:zoom,pitch:map.getPitch(),duration:900});
window.fitRoute = coordinates => {
  if (!coordinates || coordinates.length === 0) return;
  if (coordinates.length === 1) {
    map.flyTo({center:coordinates[0],zoom:14,duration:800});
    return;
  }
  const bounds = coordinates.reduce((result, coordinate) => result.extend(coordinate), new maplibregl.LngLatBounds(coordinates[0], coordinates[0]));
  map.fitBounds(bounds,{padding:64,duration:800,maxZoom:15});
};
window.followTo = (longitude,latitude,heading,pitch) => map.easeTo({center:[longitude,latitude],bearing:heading||0,pitch:pitch,duration:700});
window.northUp = () => map.easeTo({bearing:0,duration:500});
window.zoomBy = delta => map.zoomTo(map.getZoom()+delta,{duration:250});
</script>
</body>
</html>
''';
}
