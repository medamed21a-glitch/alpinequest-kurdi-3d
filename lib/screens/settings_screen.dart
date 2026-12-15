import 'package:flutter/material.dart';

class SettingsScreen extends StatelessWidget {
  final bool terrainEnabled;
  final ValueChanged<bool> onTerrainChanged;

  const SettingsScreen({
    super.key,
    required this.terrainEnabled,
    required this.onTerrainChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Eyar'),
        backgroundColor: const Color(0xFF1E1E1E),
      ),
      body: ListView(
        children: [
          SwitchListTile(
            title: const Text('3D Erd (Terrain)'),
            subtitle: const Text('Çiya û bilindahiyan nîşan bide'),
            value: terrainEnabled,
            onChanged: onTerrainChanged,
          ),
          const ListTile(
            title: Text('Ziman'),
            subtitle: Text('Kurdî (Sorani)'),
          ),
        ],
      ),
    );
  }
}