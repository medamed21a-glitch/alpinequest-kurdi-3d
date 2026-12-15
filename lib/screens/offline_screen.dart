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
            child: FilledButton.icon(
              onPressed: service.isLoading
                  ? null
                  : () => service.downloadRegion(
                        name: 'Hewlêr ${service.regions.length + 1}',
                        latitude: widget.latitude,
                        longitude: widget.longitude,
                      ),
              icon: const Icon(Icons.download),
              label: Text(
                service.isLoading
                    ? 'Daxistin...'
                    : KurdishText.t('download'),
              ),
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
                          '${(region.sizeBytes / 1048576).toStringAsFixed(1)} MB',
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
