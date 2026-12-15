import 'package:flutter/material.dart';

import '../models/waypoint.dart';
import '../utils/localization.dart';

class WaypointsScreen extends StatefulWidget {
  final List<Waypoint> waypoints;
  final ValueChanged<Waypoint> onNavigate;

  const WaypointsScreen({
    super.key,
    required this.waypoints,
    required this.onNavigate,
  });

  @override
  State<WaypointsScreen> createState() => _WaypointsScreenState();
}

class _WaypointsScreenState extends State<WaypointsScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _search = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _edit(int index) async {
    final nameController = TextEditingController(
      text: widget.waypoints[index].name,
    );
    final descriptionController = TextEditingController(
      text: widget.waypoints[index].description,
    );
    var icon = widget.waypoints[index].icon;
    var color = widget.waypoints[index].color;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(KurdishText.t('edit')),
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
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: icon,
              decoration: InputDecoration(
                labelText: KurdishText.t('waypoint_icon'),
              ),
              items: [
                _iconOption('place'),
                _iconOption('camp'),
                _iconOption('water'),
                _iconOption('peak'),
                _iconOption('danger'),
              ],
              onChanged: (value) {
                if (value != null) icon = value;
              },
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              value: color,
              decoration: InputDecoration(
                labelText: KurdishText.t('waypoint_color'),
              ),
              items: [
                _colorOption('#E74C3C', 'red'),
                _colorOption('#2ECC71', 'green'),
                _colorOption('#3498DB', 'blue'),
                _colorOption('#F39C12', 'orange'),
                _colorOption('#9B59B6', 'purple'),
              ],
              onChanged: (value) {
                if (value != null) color = value;
              },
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
            child: Text(KurdishText.t('edit')),
          ),
        ],
      ),
    );
    if (confirmed != true) {
      nameController.dispose();
      descriptionController.dispose();
      return;
    }
    final name = nameController.text;
    final description = descriptionController.text;
    nameController.dispose();
    descriptionController.dispose();
    setState(() {
      widget.waypoints[index] = widget.waypoints[index].copyWith(
        name: name,
        description: description,
        icon: icon,
        color: color,
      );
    });
  }

  DropdownMenuItem<String> _iconOption(String value) => DropdownMenuItem(
    value: value,
    child: Row(
      children: [
        Icon(_iconFor(value)),
        const SizedBox(width: 8),
        Text(KurdishText.t('icon_$value')),
      ],
    ),
  );

  DropdownMenuItem<String> _colorOption(String value, String label) =>
      DropdownMenuItem(
        value: value,
        child: Row(
          children: [
            Icon(Icons.circle, color: _colorFromHex(value)),
            const SizedBox(width: 8),
            Text(KurdishText.t(label)),
          ],
        ),
      );

  Color _colorFromHex(String value) =>
      Color(int.parse(value.substring(1), radix: 16) | 0xFF000000);

  IconData _iconFor(String icon) => switch (icon) {
    'camp' => Icons.cabin,
    'water' => Icons.water_drop,
    'peak' => Icons.landscape,
    'danger' => Icons.warning_amber,
    _ => Icons.place,
  };

  @override
  Widget build(BuildContext context) {
    final visibleWaypoints = widget.waypoints.indexed
        .where(
          (entry) =>
              entry.$2.name.toLowerCase().contains(_search.toLowerCase()),
        )
        .toList();
    return Scaffold(
      appBar: AppBar(title: Text(KurdishText.t('waypoints'))),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                hintText: KurdishText.t('search'),
                border: const OutlineInputBorder(),
              ),
              onChanged: (value) => setState(() => _search = value),
            ),
          ),
          Expanded(
            child: visibleWaypoints.isEmpty
                ? Center(child: Text(KurdishText.t('no_items')))
                : ListView.builder(
                    itemCount: visibleWaypoints.length,
                    itemBuilder: (context, index) {
                      final sourceIndex = visibleWaypoints[index].$1;
                      final waypoint = visibleWaypoints[index].$2;
                      return Card(
                        margin: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 5,
                        ),
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: _colorFromHex(waypoint.color),
                            child: Icon(
                              _iconFor(waypoint.icon),
                              color: Colors.white,
                            ),
                          ),
                          title: Text(waypoint.name),
                          subtitle: Text(
                            '${waypoint.lat.toStringAsFixed(5)}, '
                            '${waypoint.lon.toStringAsFixed(5)}',
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: KurdishText.t('navigation'),
                                icon: const Icon(Icons.assistant_navigation),
                                onPressed: () {
                                  widget.onNavigate(waypoint);
                                  Navigator.pop(context);
                                },
                              ),
                              IconButton(
                                tooltip: KurdishText.t('edit'),
                                icon: const Icon(Icons.edit),
                                onPressed: () => _edit(sourceIndex),
                              ),
                              IconButton(
                                tooltip: KurdishText.t('delete'),
                                icon: const Icon(Icons.delete),
                                onPressed: () {
                                  setState(
                                    () => widget.waypoints.removeAt(sourceIndex),
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
