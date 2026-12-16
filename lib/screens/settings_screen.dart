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
  late bool _terrainEnabled;
  late bool _hillshadeEnabled;
  late bool _threeDimensional;
  late bool _metric;
  late String _localeCode;

  @override
  void initState() {
    super.initState();
    _terrainEnabled = widget.terrainEnabled;
    _hillshadeEnabled = widget.hillshadeEnabled;
    _threeDimensional = widget.threeDimensional;
    _metric = widget.metric;
    _localeCode = KurdishText.locale.languageCode;
  }

  Future<String?> _choose(String title, String selected, List<String> options) {
    return showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        contentPadding: const EdgeInsets.symmetric(vertical: 8),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final option in options)
              ListTile(
                title: Text(option),
                trailing: option == selected
                    ? const Icon(Icons.check_circle, color: Color(0xFF35C7A1))
                    : null,
                onTap: () => Navigator.pop(dialogContext, option),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _selectLanguage() async {
    final selected = _localeCode;
    final names = {
      'kmr': KurdishText.t('kurmanji'),
      'ckb': KurdishText.t('sorani'),
      'en': KurdishText.t('english'),
    };
    final result = await _choose(
      KurdishText.t('language'),
      names[selected] ?? names['kmr']!,
      names.values.toList(),
    );
    if (result == null || !mounted) return;
    final code = names.entries
        .firstWhere((entry) => entry.value == result)
        .key;
    setState(() => _localeCode = code);
    widget.onLocaleChanged(Locale(code));
  }

  Future<void> _selectUnits() async {
    final metric = KurdishText.t('metric');
    final imperial = KurdishText.t('imperial');
    final result = await _choose(
      KurdishText.t('units'),
      KurdishText.t(_metric ? 'metric' : 'imperial'),
      [metric, imperial],
    );
    if (result == null || !mounted) return;
    final useMetric = result == metric;
    setState(() => _metric = useMetric);
    widget.onMetricChanged(useMetric);
  }

  Future<void> _selectCoordinates() async {
    final result = await _choose(
      KurdishText.t('coordinates'),
      _coordinateFormat,
      const ['WGS84', 'UTM'],
    );
    if (result != null && mounted) {
      setState(() => _coordinateFormat = result);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(KurdishText.t('settings'))),
      body: ListView(
        children: [
          SwitchListTile(
            title: Text(KurdishText.t('terrain')),
            subtitle: Text(KurdishText.t('terrain_desc')),
            value: _terrainEnabled,
            onChanged: (value) {
              setState(() => _terrainEnabled = value);
              widget.onTerrainChanged(value);
            },
          ),
          SwitchListTile(
            title: Text(KurdishText.t('hillshade')),
            subtitle: Text(KurdishText.t('hillshade_desc')),
            value: _hillshadeEnabled,
            onChanged: (value) {
              setState(() => _hillshadeEnabled = value);
              widget.onHillshadeChanged(value);
            },
          ),
          SwitchListTile(
            title: Text(KurdishText.t('three_dimensional')),
            subtitle: Text(KurdishText.t('terrain_desc')),
            value: _threeDimensional,
            onChanged: (value) {
              setState(() => _threeDimensional = value);
              widget.onThreeDimensionalChanged(value);
            },
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.translate),
            title: Text(KurdishText.t('language')),
            subtitle: Text(
              KurdishText.t(
                _localeCode == 'kmr'
                ? 'kurmanji'
                : _localeCode == 'ckb'
                ? 'sorani'
                : 'english',
              ),
            ),
            trailing: const Icon(Icons.expand_more),
            onTap: _selectLanguage,
          ),
          ListTile(
            leading: const Icon(Icons.straighten),
            title: Text(KurdishText.t('units')),
            subtitle: Text(KurdishText.t(_metric ? 'metric' : 'imperial')),
            trailing: const Icon(Icons.expand_more),
            onTap: _selectUnits,
          ),
          ListTile(
            leading: const Icon(Icons.grid_3x3),
            title: Text(KurdishText.t('coordinates')),
            subtitle: Text(_coordinateFormat),
            trailing: const Icon(Icons.expand_more),
            onTap: _selectCoordinates,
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
