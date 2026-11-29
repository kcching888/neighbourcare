import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/community_service.dart';
import '../services/construction_service.dart';

class ConstructionSection extends StatefulWidget {
  final LatLng? center;
  final String? communityName;

  const ConstructionSection({
    super.key,
    this.center,
    this.communityName,
  });

  @override
  State<ConstructionSection> createState() => _ConstructionSectionState();
}

class _ConstructionSectionState extends State<ConstructionSection> {
  static const int _collapsedCount = 5;

  final ConstructionService _service = ConstructionService();

  late Future<List<ConstructionDetour>> _future;
  bool _showAll = false;

  @override
  void initState() {
    super.initState();
    _future = _service.fetchDetours();
  }

  double _distanceFor(ConstructionDetour detour) {
    final center = widget.center;

    if (center == null || detour.latitude == null || detour.longitude == null) {
      return double.infinity;
    }

    return distanceKm(
      center.latitude,
      center.longitude,
      detour.latitude!,
      detour.longitude!,
    );
  }

  String _dateLabel(ConstructionDetour detour) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];

    String format(DateTime value) {
      final local = value.toLocal();
      return '${months[local.month - 1]} ${local.day}';
    }

    final start = detour.startDateTime;
    final end = detour.endDateTime;

    if (start != null && start.isAfter(DateTime.now())) {
      return end == null
          ? 'Starts ${format(start)}'
          : 'Starts ${format(start)} · until ${format(end)}';
    }

    if (end != null) {
      return 'Until ${format(end)}';
    }

    return 'End date not listed';
  }

  Future<void> _openCityMap() async {
    await launchUrl(
      Uri.parse('https://maps.calgary.ca/TrafficInformation/'),
      mode: LaunchMode.externalApplication,
      webOnlyWindowName: '_blank',
    );
  }

  @override
  Widget build(BuildContext context) {
    final communityName = widget.communityName;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Construction & detours',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: const Color(0xFF092C4C),
              ),
        ),
        const SizedBox(height: 4),
        Text(
          communityName == null
              ? 'Scheduled closures from the City of Calgary.'
              : 'Scheduled closures, nearest to $communityName first.',
          style: TextStyle(color: Colors.grey.shade700, fontSize: 13),
        ),
        const SizedBox(height: 12),
        FutureBuilder<List<ConstructionDetour>>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              );
            }

            if (snapshot.hasError) {
              return SelectableText(
                'Construction error: ${snapshot.error}',
                style: const TextStyle(color: Colors.red),
              );
            }

            final detours = List<ConstructionDetour>.of(snapshot.data ?? []);

            if (detours.isEmpty) {
              return const Text('No construction detours listed right now.');
            }

            if (widget.center != null) {
              detours.sort(
                (a, b) => _distanceFor(a).compareTo(_distanceFor(b)),
              );
            }

            final visible =
                _showAll ? detours : detours.take(_collapsedCount).toList();

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ...visible.map((detour) {
                  final km = _distanceFor(detour);

                  return Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    child: ListTile(
                      contentPadding: const EdgeInsets.all(16),
                      leading: const CircleAvatar(
                        backgroundColor: Color(0xFFFFF4D6),
                        child: Icon(
                          Icons.construction,
                          color: Color(0xFF8A5A00),
                        ),
                      ),
                      title: Text(
                        detour.title.isEmpty
                            ? 'Construction detour'
                            : detour.title,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (detour.description.isNotEmpty)
                              Text(detour.description),
                            const SizedBox(height: 8),
                            Text(
                              km.isFinite
                                  ? '${_dateLabel(detour)} · ${km.toStringAsFixed(1)} km away'
                                  : _dateLabel(detour),
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey.shade600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
                Row(
                  children: [
                    if (detours.length > _collapsedCount)
                      TextButton(
                        onPressed: () {
                          setState(() {
                            _showAll = !_showAll;
                          });
                        },
                        child: Text(
                          _showAll
                              ? 'Show fewer'
                              : 'Show all (${detours.length})',
                        ),
                      ),
                    TextButton.icon(
                      onPressed: _openCityMap,
                      icon: const Icon(Icons.open_in_new, size: 18),
                      label: const Text('City traffic map'),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}