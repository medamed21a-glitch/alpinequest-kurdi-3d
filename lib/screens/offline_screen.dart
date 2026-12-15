import 'package:flutter/material.dart';

import '../services/offline_map_service.dart';
import '../utils/localization.dart';

class OfflineScreen extends StatefulWidget {
  final OfflineMapService service;
  final double latitude;
  final double longitude;

  const OfflineScreen({
    super.key,
    required this.service,
    required this.latitude,
    required this.longitude,
  });

  @override
  State<OfflineScreen> createState() => _OfflineScreenState();
}

class _OfflineScreenState extends State<OfflineScreen> {
  @override
  void initState() {
    super.initState();
    widget.service.addListener(_onChanged);
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.service.removeListener(_onChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final service = widget.service;
    return Scaffold(
      appBar: AppBar(title: Text(KurdishText.t('offline_regions'))),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FilledButton.icon(
                  onPressed: service.isLoading
                      ? null
                      : () => service.saveRegion(
                          name: 'Hewlêr ${service.regions.length + 1}',
                          latitude: widget.latitude,
                          longitude: widget.longitude,
                        ),
                  icon: const Icon(Icons.save),
                  label: Text(KurdishText.t('save_region')),
                ),
                const SizedBox(height: 8),
                Text(
                  KurdishText.t('offline_limit'),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          Expanded(
            child: service.regions.isEmpty
                ? Center(child: Text(KurdishText.t('no_items')))
                : ListView.builder(
                    itemCount: service.regions.length,
                    itemBuilder: (context, index) {
                      final region = service.regions[index];
                      return ListTile(
                        leading: const Icon(Icons.map),
                        title: Text(region.name),
                        subtitle: Text(
                          'Z${region.zoomMin}-${region.zoomMax} • '
                          '${region.latitude.toStringAsFixed(4)}, '
                          '${region.longitude.toStringAsFixed(4)}',
                        ),
                        trailing: IconButton(
                          tooltip: KurdishText.t('delete'),
                          icon: const Icon(Icons.delete),
                          onPressed: () => service.deleteRegion(index),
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
