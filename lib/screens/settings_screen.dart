import 'package:flutter/material.dart';

import '../utils/localization.dart';

class SettingsScreen extends StatefulWidget {
  final bool terrainEnabled;
  final bool hillshadeEnabled;
  final bool threeDimensional;
  final bool metric;
  final ValueChanged<bool> onTerrainChanged;
  final ValueChanged<bool> onHillshadeChanged;
  final ValueChanged<bool> onThreeDimensionalChanged;
  final ValueChanged<bool> onMetricChanged;
  final ValueChanged<Locale> onLocaleChanged;

  const SettingsScreen({
    super.key,
    required this.terrainEnabled,
    required this.hillshadeEnabled,
    required this.threeDimensional,
    required this.metric,
    required this.onTerrainChanged,
    required this.onHillshadeChanged,
    required this.onThreeDimensionalChanged,
    required this.onMetricChanged,
    required this.onLocaleChanged,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  String _coordinateFormat = 'WGS84';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(KurdishText.t('settings'))),
      body: ListView(
        children: [
          SwitchListTile(
            title: Text(KurdishText.t('terrain')),
            subtitle: Text(KurdishText.t('terrain_desc')),
            value: widget.terrainEnabled,
            onChanged: widget.onTerrainChanged,
          ),
          SwitchListTile(
            title: Text(KurdishText.t('hillshade')),
            subtitle: Text(KurdishText.t('hillshade_desc')),
            value: widget.hillshadeEnabled,
            onChanged: widget.onHillshadeChanged,
          ),
          SwitchListTile(
            title: Text(KurdishText.t('three_dimensional')),
            subtitle: Text(KurdishText.t('terrain_desc')),
            value: widget.threeDimensional,
            onChanged: widget.onThreeDimensionalChanged,
          ),
          const Divider(),
          ListTile(
            title: Text(KurdishText.t('language')),
            trailing: DropdownButton<Locale>(
              value: Localizations.localeOf(context),
              onChanged: (locale) {
                if (locale != null) widget.onLocaleChanged(locale);
              },
              items: [
                DropdownMenuItem(
                  value: const Locale('kmr'),
                  child: Text(KurdishText.t('kurmanji')),
                ),
                DropdownMenuItem(
                  value: const Locale('ckb'),
                  child: Text(KurdishText.t('sorani')),
                ),
                DropdownMenuItem(
                  value: const Locale('en'),
                  child: Text(KurdishText.t('english')),
                ),
              ],
            ),
          ),
          ListTile(
            title: Text(KurdishText.t('units')),
            trailing: DropdownButton<String>(
              value: widget.metric ? 'metric' : 'imperial',
              onChanged: (value) {
                if (value != null) {
                  widget.onMetricChanged(value == 'metric');
                }
              },
              items: [
                DropdownMenuItem(
                  value: 'metric',
                  child: Text(KurdishText.t('metric')),
                ),
                DropdownMenuItem(
                  value: 'imperial',
                  child: Text(KurdishText.t('imperial')),
                ),
              ],
            ),
          ),
          ListTile(
            title: Text(KurdishText.t('coordinates')),
            trailing: DropdownButton<String>(
              value: _coordinateFormat,
              onChanged: (value) =>
                  setState(() => _coordinateFormat = value ?? 'WGS84'),
              items: const [
                DropdownMenuItem(value: 'WGS84', child: Text('WGS84')),
                DropdownMenuItem(value: 'UTM', child: Text('UTM')),
              ],
            ),
          ),
          ListTile(
            leading: const Icon(Icons.info_outline),
            title: Text(KurdishText.t('about')),
            subtitle: Text(KurdishText.t('about_description')),
          ),
        ],
      ),
    );
  }
}
