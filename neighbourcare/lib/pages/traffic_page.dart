import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:provider/provider.dart';
import '../services/locale_provider.dart';
import '../services/font_size_provider.dart';
import '../l10n/app_localizations.dart';

import '../services/traffic_service.dart';
import '../widgets/construction_section.dart';
import '../widgets/traffic_cameras_section.dart';
import '../services/community_service.dart';

import '../widgets/top_banner_widget.dart';
import 'login_page.dart';

enum TrafficViewMode {
  list,
  map,
}

class TrafficPage extends StatefulWidget {
  const TrafficPage({super.key});

  @override
  State<TrafficPage> createState() => _TrafficPageState();
}

class _TrafficPageState extends State<TrafficPage> {
  final _trafficService = TrafficService();
  final _communityService = CommunityService();

  late Future<List<TrafficIncident>> _trafficFuture;
  TrafficViewMode _viewMode = TrafficViewMode.list;
  String _selectedFilter = 'All';
  DateTime? _lastRefreshedAt;

  List<CommunityLocation> _communities = [];
  CommunityLocation? _community;

  @override
  void initState() {
    super.initState();
    _trafficFuture = _trafficService.fetchCurrentIncidents();
    _lastRefreshedAt = DateTime.now();
    _loadCommunities();
  }

  Future<void> _loadCommunities() async {
    try {
      final communities = await _communityService.fetchCommunities();
      final savedCode = await CommunityPreference.load();

      if (!mounted) return;

      setState(() {
        _communities = communities;
        _community =
            communities.where((c) => c.code == savedCode).firstOrNull;
      });
    } catch (_) {
      // Community choice is optional; the page still works without it.
    }
  }

  Future<void> _refresh() async {
    setState(() {
      _trafficFuture = _trafficService.fetchCurrentIncidents();
      _lastRefreshedAt = DateTime.now();
    });

    await _trafficFuture;
  }

  Future<void> _openOfficialReport() async {
    final url = Uri.parse(
      'https://www.calgary.ca/roads/conditions/traffic.html',
    );

    final opened = await launchUrl(
      url,
      mode: LaunchMode.externalApplication,
      webOnlyWindowName: '_blank',
    );

    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context)!.couldNotOpenTrafficReport),
        ),
      );
    }
  }

  String _formatDateTime(DateTime? value) {
    if (value == null) {
      return AppLocalizations.of(context)!.updateTimeUnavailable;
    }

    final local = value.toLocal();
    final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
    final minute = local.minute.toString().padLeft(2, '0');
    final period = local.hour >= 12 ? 'PM' : 'AM';

    return '${local.month}/${local.day}/${local.year} '
        '$hour:$minute $period';
  }

  double? _incidentDistanceKm(TrafficIncident incident) {
    final community = _community;

    if (community == null ||
        incident.latitude == null ||
        incident.longitude == null) {
      return null;
    }

    return distanceKm(
      community.latitude,
      community.longitude,
      incident.latitude!,
      incident.longitude!,
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final localeProvider = Provider.of<LocaleProvider>(context, listen: false);
    final fontSizeProvider = Provider.of<FontSizeProvider>(context, listen: false);

    return Scaffold(
      appBar: TopBannerWidget(
        title: t.trafficRoadConditions,
        fontScale: fontSizeProvider.scaleFactor,
        onLanguageChanged: (locale) {
          localeProvider.setLocale(locale);
        },
        onFontScaleChanged: (scale) {
          fontSizeProvider.setScaleFactor(scale);
        },
        onRefresh: _refresh,
        onSignInPressed: () {
          Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const LoginPage()),
          );
        },
      ),
      body: FutureBuilder<List<TrafficIncident>>(
        future: _trafficFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          }

          if (snapshot.hasError) {
            return _TrafficErrorState(onRetry: _refresh);
          }

          final incidents = snapshot.data ?? [];

          final incidentTypes = incidents
              .map((incident) => incident.incidentInfo.trim())
              .where((type) => type.isNotEmpty)
              .toSet()
              .toList()
            ..sort();

          final filterOptions = [
            'All',
            ...incidentTypes,
          ];

          final filteredIncidents = _selectedFilter == 'All'
              ? List<TrafficIncident>.of(incidents)
              : incidents
                  .where(
                    (incident) => incident.incidentInfo == _selectedFilter,
                  )
                  .toList();

          if (_community != null) {
            filteredIncidents.sort((a, b) {
              final distanceA = _incidentDistanceKm(a) ?? double.infinity;
              final distanceB = _incidentDistanceKm(b) ?? double.infinity;
              return distanceA.compareTo(distanceB);
            });
          }

          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0C7A6C).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: const Color(0xFF0C7A6C).withOpacity(0.3),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppLocalizations.of(context)!.calgaryCommunityHubTraffic,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: const Color(0xFF0C7A6C),
                            ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${AppLocalizations.of(context)!.currentIncidentsShown(filteredIncidents.length)} '
                        '${_lastRefreshedAt == null ? AppLocalizations.of(context)!.loadingTrafficUpdates : AppLocalizations.of(context)!.lastRefreshedPrefix(_formatDateTime(_lastRefreshedAt))}',
                        style: TextStyle(
                          color: Colors.grey.shade700,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // --- COMMUNITY PICKER ---
                if (_communities.isNotEmpty) ...[
                  DropdownMenu<CommunityLocation>(
                    width: 320,
                    label: const Text('My community'),
                    leadingIcon: const Icon(Icons.home_outlined),
                    enableFilter: true,
                    requestFocusOnTap: true,
                    initialSelection: _community,
                    dropdownMenuEntries: _communities
                        .map(
                          (c) => DropdownMenuEntry<CommunityLocation>(
                            value: c,
                            label: c.name,
                          ),
                        )
                        .toList(),
                    onSelected: (value) {
                      if (value == null) return;
                      CommunityPreference.save(value.code);
                      setState(() => _community = value);
                    },
                  ),
                  if (_community != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Showing nearest to ${_community!.name} first',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade700,
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                ],

                // --- VIEW TOGGLE ROW ---
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      AppLocalizations.of(context)!.viewModeLabel,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    SegmentedButton<TrafficViewMode>(
                      segments: [
                        ButtonSegment<TrafficViewMode>(
                          value: TrafficViewMode.list,
                          icon: const Icon(Icons.view_list),
                          label: Text(AppLocalizations.of(context)!.listLabel),
                        ),
                        ButtonSegment<TrafficViewMode>(
                          value: TrafficViewMode.map,
                          icon: const Icon(Icons.map),
                          label: Text(AppLocalizations.of(context)!.mapLabel),
                        ),
                      ],
                      selected: {_viewMode},
                      onSelectionChanged: (Set<TrafficViewMode> newSelection) {
                        setState(() {
                          _viewMode = newSelection.first;
                        });
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: filterOptions.map((filter) {
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(filter),
                          selected: _selectedFilter == filter,
                          onSelected: (_) {
                            setState(() {
                              _selectedFilter = filter;
                            });
                          },
                        ),
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 16),
                if (filteredIncidents.isEmpty)
                  const _TrafficEmptyState()
                else if (_viewMode == TrafficViewMode.map)
                  _TrafficMap(
                    incidents: filteredIncidents,
                    formatDateTime: _formatDateTime,
                  )
                else
                  ...filteredIncidents.map(
                    (incident) => _TrafficIncidentCard(
                      incident: incident,
                      formatDateTime: _formatDateTime,
                      distanceFromCommunity: _incidentDistanceKm(incident),
                    ),
                  ),
                const SizedBox(height: 20),
                ConstructionSection(
                  center: _community?.center,
                  communityName: _community?.name,
                ),
                const SizedBox(height: 20),
                TrafficCamerasSection(center: _community?.center),
                const SizedBox(height: 8),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppLocalizations.of(context)!.officialSourceLabel,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          AppLocalizations.of(context)!.trafficDetailsWarning,
                          style: TextStyle(color: Colors.grey.shade700),
                        ),
                        const SizedBox(height: 8),
                        TextButton.icon(
                          onPressed: _openOfficialReport,
                          icon: const Icon(Icons.open_in_new),
                          label: Text(AppLocalizations.of(context)!.openCityTrafficReport),
                        ),
                        Text(
                          AppLocalizations.of(context)!.sourceCalgaryOpenData,
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _TrafficIncidentCard extends StatelessWidget {
  final TrafficIncident incident;
  final String Function(DateTime?) formatDateTime;
  final double? distanceFromCommunity;

  const _TrafficIncidentCard({
    required this.incident,
    required this.formatDateTime,
    this.distanceFromCommunity,
  });

  @override
  Widget build(BuildContext context) {
    final location = incident.incidentInfo.isEmpty
        ? AppLocalizations.of(context)!.locationUnavailable
        : incident.incidentInfo;

    final description = incident.description.isEmpty
        ? AppLocalizations.of(context)!.trafficIncidentReported
        : incident.description;

    final distanceText = distanceFromCommunity == null
        ? ''
        : ' · ${distanceFromCommunity!.toStringAsFixed(1)} km away';

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        contentPadding: const EdgeInsets.all(16),
        leading: const CircleAvatar(
          backgroundColor: Color(0xFFFFF0E5),
          child: Icon(
            Icons.warning_amber_rounded,
            color: Color(0xFFB54708),
          ),
        ),
        title: Text(
          location,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(description),
              const SizedBox(height: 8),
              Text(
                '${incident.quadrant.isEmpty ? 'Calgary' : '${incident.quadrant} Calgary'}'
                ' · Updated ${formatDateTime(incident.modifiedDateTime)}'
                '$distanceText',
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
  }
}

class _TrafficEmptyState extends StatelessWidget {
  const _TrafficEmptyState();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48),
      child: Column(
        children: [
          const Icon(
            Icons.check_circle_outline,
            size: 52,
            color: Color(0xFF0C7A6C),
          ),
          const SizedBox(height: 12),
          Text(
            AppLocalizations.of(context)!.noCurrentTrafficIncidents,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _TrafficErrorState extends StatelessWidget {
  final Future<void> Function() onRetry;

  const _TrafficErrorState({
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.cloud_off_outlined,
              size: 52,
              color: Color(0xFF0C7A6C),
            ),
            const SizedBox(height: 16),
            Text(
              AppLocalizations.of(context)!.trafficUpdatesUnavailable,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: onRetry,
              child: Text(AppLocalizations.of(context)!.tryAgainButton),
            ),
          ],
        ),
      ),
    );
  }
}

class _TrafficMap extends StatelessWidget {
  final List<TrafficIncident> incidents;
  final String Function(DateTime?) formatDateTime;

  const _TrafficMap({
    required this.incidents,
    required this.formatDateTime,
  });

  Future<void> _openDirections(
    BuildContext context,
    TrafficIncident incident,
  ) async {
    final latitude = incident.latitude!;
    final longitude = incident.longitude!;

    final uri = Uri.parse(
      'https://www.google.com/maps/dir/?api=1'
      '&destination=$latitude,$longitude'
      '&travelmode=driving',
    );

    final opened = await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
      webOnlyWindowName: '_blank',
    );

    if (!opened && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context)!.couldNotOpenDirections),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final mappableIncidents = incidents
        .where(
          (incident) =>
              incident.latitude != null && incident.longitude != null,
        )
        .toList();

    if (mappableIncidents.isEmpty) {
      return const _TrafficEmptyState();
    }

    const calgaryCentre = LatLng(51.0447, -114.0719);

    return SizedBox(
      height: 460,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: FlutterMap(
          options: const MapOptions(
            initialCenter: calgaryCentre,
            initialZoom: 10.5,
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'ca.neighbourcare.app',
            ),
            MarkerLayer(
              markers: mappableIncidents.map((incident) {
                return Marker(
                  point: LatLng(
                    incident.latitude!,
                    incident.longitude!,
                  ),
                  width: 44,
                  height: 44,
                  child: GestureDetector(
                    onTap: () {
                      showModalBottomSheet(
                        context: context,
                        showDragHandle: true,
                        builder: (sheetContext) {
                          return Padding(
                            padding: const EdgeInsets.all(20),
                            child: Wrap(
                              runSpacing: 12,
                              children: [
                                Text(
                                  incident.incidentInfo.isEmpty
                                      ? AppLocalizations.of(context)!.trafficIncidentFallback
                                      : incident.incidentInfo,
                                  style: Theme.of(sheetContext)
                                      .textTheme
                                      .titleLarge,
                                ),
                                Text(
                                  incident.description.isEmpty
                                      ? AppLocalizations.of(context)!.trafficIncidentReported
                                      : incident.description,
                                ),
                                Text(
                                  AppLocalizations.of(context)!.updatedPrefix(formatDateTime(incident.modifiedDateTime)),
                                ),
                                FilledButton.icon(
                                  onPressed: () {
                                    _openDirections(context, incident);
                                  },
                                  icon: const Icon(Icons.directions),
                                  label: Text(AppLocalizations.of(context)!.getDirections),
                                ),
                              ],
                            ),
                          );
                        },
                      );
                    },
                    child: const Icon(
                      Icons.location_on,
                      size: 40,
                      color: Color(0xFFB54708),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SimpleAttributionWidget(
              source: Text('© OpenStreetMap contributors'),
            ),
          ],
        ),
      ),
    );
  }
}