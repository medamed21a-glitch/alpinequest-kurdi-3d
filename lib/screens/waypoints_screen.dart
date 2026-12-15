import 'package:flutter/material.dart';

import '../models/waypoint.dart';
import '../utils/localization.dart';

class WaypointsScreen extends StatefulWidget {
  final List<Waypoint> waypoints;

  const WaypointsScreen({super.key, required this.waypoints});

  @override
  State<WaypointsScreen> createState() => _WaypointsScreenState();
}

class _WaypointsScreenState extends State<WaypointsScreen> {
  Future<void> _edit(int index) async {
    final nameController = TextEditingController(
      text: widget.waypoints[index].name,
    );
    final descriptionController = TextEditingController(
      text: widget.waypoints[index].description,
    );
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
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(KurdishText.t('waypoints'))),
      body: widget.waypoints.isEmpty
          ? Center(child: Text(KurdishText.t('no_items')))
          : ListView.builder(
              itemCount: widget.waypoints.length,
              itemBuilder: (context, index) {
                final waypoint = widget.waypoints[index];
                return ListTile(
                  leading: const Icon(Icons.place),
                  title: Text(waypoint.name),
                  subtitle: Text(
                    '${waypoint.lat.toStringAsFixed(5)}, '
                    '${waypoint.lon.toStringAsFixed(5)}',
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: KurdishText.t('edit'),
                        icon: const Icon(Icons.edit),
                        onPressed: () => _edit(index),
                      ),
                      IconButton(
                        tooltip: KurdishText.t('delete'),
                        icon: const Icon(Icons.delete),
                        onPressed: () {
                          setState(() => widget.waypoints.removeAt(index));
                        },
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }
}
