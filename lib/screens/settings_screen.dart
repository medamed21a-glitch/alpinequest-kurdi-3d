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
            trailing: PopupMenuButton<String>(
              tooltip: KurdishText.t('language'),
              onSelected: (code) {
                widget.onLocaleChanged(Locale(code));
              },
              itemBuilder: (context) => [
                PopupMenuItem(
                  value: 'kmr',
                  child: Text(KurdishText.t('kurmanji')),
                ),
                PopupMenuItem(
                  value: 'ckb',
                  child: Text(KurdishText.t('sorani')),
                ),
                PopupMenuItem(
                  value: 'en',
                  child: Text(KurdishText.t('english')),
                ),
              ],
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      KurdishText.t(
                        KurdishText.locale.languageCode == 'kmr'
                            ? 'kurmanji'
                            : KurdishText.locale.languageCode == 'ckb'
                            ? 'sorani'
                            : 'english',
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Icon(Icons.arrow_drop_down),
                  ],
                ),
              ),
            ),
          ),
          ListTile(
            title: Text(KurdishText.t('units')),
            trailing: PopupMenuButton<bool>(
              tooltip: KurdishText.t('units'),
              onSelected: widget.onMetricChanged,
              itemBuilder: (context) => [
                PopupMenuItem(value: true, child: Text(KurdishText.t('metric'))),
                PopupMenuItem(
                  value: false,
                  child: Text(KurdishText.t('imperial')),
                ),
              ],
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      KurdishText.t(widget.metric ? 'metric' : 'imperial'),
                    ),
                    const SizedBox(width: 4),
                    const Icon(Icons.arrow_drop_down),
                  ],
                ),
              ),
            ),
          ),
          ListTile(
            title: Text(KurdishText.t('coordinates')),
            trailing: PopupMenuButton<String>(
              tooltip: KurdishText.t('coordinates'),
              onSelected: (value) => setState(() => _coordinateFormat = value),
              itemBuilder: (context) => const [
                PopupMenuItem(value: 'WGS84', child: Text('WGS84')),
                PopupMenuItem(value: 'UTM', child: Text('UTM')),
              ],
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_coordinateFormat),
                    const SizedBox(width: 4),
                    const Icon(Icons.arrow_drop_down),
                  ],
                ),
              ),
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
