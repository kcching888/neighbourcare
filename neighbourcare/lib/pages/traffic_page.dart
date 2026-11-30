import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:provider/provider.dart';
import '../services/locale_provider.dart';
import '../services/font_size_provider.dart';
import '../l10n/app_localizations.dart';

import '../services/traffic_service.dart';
import '../services/traffic_camera_service.dart';
import '../services/construction_service.dart';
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
  final _constructionService = ConstructionService();
  final _cameraService = TrafficCameraService();
  final _communityService = CommunityService();

  late Future<List<TrafficIncident>> _trafficFuture;
  late Future<List<ConstructionDetour>> _constructionFuture;
  late Future<List<TrafficCamera>> _camerasFuture;

  TrafficViewMode _viewMode = TrafficViewMode.list;
  String _selectedFilter = 'All';
  DateTime? _lastRefreshedAt;

  List<CommunityLocation> _communities = [];
  CommunityLocation? _community;

  @override
  void initState() {
    super.initState();
    _trafficFuture = _trafficService.fetchCurrentIncidents();
    _constructionFuture = _constructionService.fetchDetours();
    _camerasFuture = _cameraService.fetchCameras();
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
      _constructionFuture = _constructionService.fetchDetours();
      _camerasFuture = _cameraService.fetchCameras();
      _lastRefreshedAt = DateTime.now();
    });

    await _trafficFuture;
    await _constructionFuture;
    await _camerasFuture;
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

  double? _detourDistanceKm(ConstructionDetour detour) {
    final community = _community;

    if (community == null ||
        detour.latitude == null ||
        detour.longitude == null) {
      return null;
    }

    return distanceKm(
      community.latitude,
      community.longitude,
      detour.latitude!,
      detour.longitude!,
    );
  }

  double? _cameraDistanceKm(TrafficCamera camera) {
    final community = _community;

    if (community == null ||
        camera.latitude == null ||
        camera.longitude == null) {
      return null;
    }

    return distanceKm(
      community.latitude,
      community.longitude,
      camera.latitude!,
      camera.longitude!,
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
        builder: (context, incidentSnapshot) {
          if (incidentSnapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          }

          if (incidentSnapshot.hasError) {
            return _TrafficErrorState(onRetry: _refresh);
          }

          final incidents = incidentSnapshot.data ?? [];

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

          return FutureBuilder<List<ConstructionDetour>>(
            future: _constructionFuture,
            builder: (context, constructionSnapshot) {
              final constructionDetours = constructionSnapshot.data ?? [];

              if (_community != null) {
                constructionDetours.sort((a, b) {
                  final distanceA = _detourDistanceKm(a) ?? double.infinity;
                  final distanceB = _detourDistanceKm(b) ?? double.infinity;
                  return distanceA.compareTo(distanceB);
                });
              }

              return FutureBuilder<List<TrafficCamera>>(
                future: _camerasFuture,
                builder: (context, cameraSnapshot) {
                  final cameras = cameraSnapshot.data ?? [];

                  if (_community != null) {
                    cameras.sort((a, b) {
                      final distanceA = _cameraDistanceKm(a) ?? double.infinity;
                      final distanceB = _cameraDistanceKm(b) ?? double.infinity;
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

                        if (_viewMode == TrafficViewMode.map)
                          _TrafficMap(
                            incidents: filteredIncidents,
                            detours: constructionDetours,
                            cameras: cameras,
                            formatDateTime: _formatDateTime,
                          )
                        else if (filteredIncidents.isEmpty)
                          const _TrafficEmptyState()
                        else
                          ...filteredIncidents.map(
                            (incident) => _TrafficIncidentCard(
                              incident: incident,
                              formatDateTime: _formatDateTime,
                              distanceFromCommunity: _incidentDistanceKm(incident),
                            ),
                          ),

                        const SizedBox(height: 20),

                        // --- CONSTRUCTION DETOURS ---
                        _ConstructionSection(
                          detours: constructionDetours,
                          isLoading: constructionSnapshot.connectionState ==
                              ConnectionState.waiting,
                          error: constructionSnapshot.error,
                          distanceFor: _detourDistanceKm,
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
              );
            },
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

  Future<void> _openDirections(BuildContext context) async {
    final latitude = incident.latitude;
    final longitude = incident.longitude;

    if (latitude == null || longitude == null) return;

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
    final location = incident.incidentInfo.isEmpty
        ? AppLocalizations.of(context)!.locationUnavailable
        : incident.incidentInfo;

    final description = incident.description.isEmpty
        ? AppLocalizations.of(context)!.trafficIncidentReported
        : incident.description;

    final distanceText = distanceFromCommunity == null
        ? ''
        : ' · ${distanceFromCommunity!.toStringAsFixed(1)} km away';

    final hasLocation =
        incident.latitude != null && incident.longitude != null;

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
              if (hasLocation) ...[
                const SizedBox(height: 4),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => _openDirections(context),
                    icon: const Icon(Icons.directions),
                    label: Text(
                      AppLocalizations.of(context)!.getDirections,
                    ),
                  ),
                ),
              ],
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
  final List<ConstructionDetour> detours;
  final List<TrafficCamera> cameras;
  final String Function(DateTime?) formatDateTime;

  const _TrafficMap({
    required this.incidents,
    required this.detours,
    required this.cameras,
    required this.formatDateTime,
  });

  Future<void> _openDirections(
    BuildContext context, {
    required double latitude,
    required double longitude,
  }) async {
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

    final mappableDetours = detours
        .where(
          (detour) =>
              detour.latitude != null && detour.longitude != null,
        )
        .toList();

    final mappableCameras = cameras
        .where(
          (camera) =>
              camera.latitude != null && camera.longitude != null,
        )
        .toList();

    if (mappableIncidents.isEmpty &&
        mappableDetours.isEmpty &&
        mappableCameras.isEmpty) {
      return const _TrafficEmptyState();
    }

    const calgaryCentre = LatLng(51.0447, -114.0719);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 16,
          runSpacing: 4,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.location_on,
                  size: 18,
                  color: Color(0xFFB54708),
                ),
                const SizedBox(width: 4),
                Text(
                  'Traffic incident (${mappableIncidents.length})',
                  style: const TextStyle(fontSize: 12),
                ),
              ],
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.construction,
                  size: 18,
                  color: Color(0xFF8A5A00),
                ),
                const SizedBox(width: 4),
                Text(
                  'Construction / detour (${mappableDetours.length})',
                  style: const TextStyle(fontSize: 12),
                ),
              ],
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.videocam,
                  size: 18,
                  color: Color(0xFF1565C0),
                ),
                const SizedBox(width: 4),
                Text(
                  'Traffic camera (${mappableCameras.length})',
                  style: const TextStyle(fontSize: 12),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 8),
        SizedBox(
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

                // --- TRAFFIC CAMERA MARKERS ---
                MarkerLayer(
                  markers: mappableCameras.map((camera) {
                    return Marker(
                      point: LatLng(
                        camera.latitude!,
                        camera.longitude!,
                      ),
                      width: 28,
                      height: 28,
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
                                      camera.name.isEmpty
                                          ? 'Traffic camera'
                                          : camera.name,
                                      style: Theme.of(sheetContext)
                                          .textTheme
                                          .titleLarge,
                                    ),
                                    if (camera.quadrant.isNotEmpty)
                                      Text('${camera.quadrant} Calgary'),
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(8),
                                      child: Image.network(
                                        camera.imageUrl,
                                        webHtmlElementStrategy:
                                            WebHtmlElementStrategy.prefer,
                                        width: double.infinity,
                                        height: 180,
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, error, __) {
                                          return const SizedBox(
                                            height: 120,
                                            child: Center(
                                              child: Icon(Icons.videocam_off),
                                            ),
                                          );
                                        },
                                      ),
                                    ),
                                    FilledButton.icon(
                                      onPressed: () {
                                        _openDirections(
                                          context,
                                          latitude: camera.latitude!,
                                          longitude: camera.longitude!,
                                        );
                                      },
                                      icon: const Icon(Icons.directions),
                                      label: const Text('Get directions'),
                                    ),
                                  ],
                                ),
                              );
                            },
                          );
                        },
                        child: const Icon(
                          Icons.videocam,
                          size: 24,
                          color: Color(0xFF1565C0),
                        ),
                      ),
                    );
                  }).toList(),
                ),

                // --- CONSTRUCTION DETOUR MARKERS ---
                MarkerLayer(
                  markers: mappableDetours.map((detour) {
                    return Marker(
                      point: LatLng(
                        detour.latitude!,
                        detour.longitude!,
                      ),
                      width: 28,
                      height: 28,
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
                                      detour.title.isEmpty
                                          ? 'Construction detour'
                                          : detour.title,
                                      style: Theme.of(sheetContext)
                                          .textTheme
                                          .titleLarge,
                                    ),
                                    if (detour.description.isNotEmpty)
                                      Text(detour.description),
                                    if (detour.startDateTime != null ||
                                        detour.endDateTime != null)
                                      Text(
                                        '${detour.startDateTime == null ? '' : 'Starts ${formatDateTime(detour.startDateTime)}'}'
                                        '${detour.endDateTime == null ? '' : ' · Until ${formatDateTime(detour.endDateTime)}'}',
                                      ),
                                    FilledButton.icon(
                                      onPressed: () {
                                        _openDirections(
                                          context,
                                          latitude: detour.latitude!,
                                          longitude: detour.longitude!,
                                        );
                                      },
                                      icon: const Icon(Icons.directions),
                                      label: const Text('Get directions'),
                                    ),
                                  ],
                                ),
                              );
                            },
                          );
                        },
                        child: const Icon(
                          Icons.construction,
                          size: 24,
                          color: Color(0xFF8A5A00),
                        ),
                      ),
                    );
                  }).toList(),
                ),

                // --- TRAFFIC INCIDENT MARKERS ---
                MarkerLayer(
                  markers: mappableIncidents.map((incident) {
                    return Marker(
                      point: LatLng(
                        incident.latitude!,
                        incident.longitude!,
                      ),
                      width: 28,
                      height: 28,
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
                                        _openDirections(
                                          context,
                                          latitude: incident.latitude!,
                                          longitude: incident.longitude!,
                                        );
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
                          size: 24,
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
        ),
      ],
    );
  }
}

class _ConstructionSection extends StatelessWidget {
  final List<ConstructionDetour> detours;
  final bool isLoading;
  final Object? error;
  final double? Function(ConstructionDetour) distanceFor;

  const _ConstructionSection({
    required this.detours,
    required this.isLoading,
    required this.error,
    required this.distanceFor,
  });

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

  Future<void> _openDirections(BuildContext context, ConstructionDetour detour) async {
    final latitude = detour.latitude;
    final longitude = detour.longitude;

    if (latitude == null || longitude == null) return;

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
          'Scheduled closures from the City of Calgary, updated twice daily.',
          style: TextStyle(color: Colors.grey.shade700, fontSize: 13),
        ),
        const SizedBox(height: 12),

        if (isLoading)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (error != null)
          SelectableText(
            'Construction error: $error',
            style: const TextStyle(color: Colors.red),
          )
        else if (detours.isEmpty)
          const Text('No construction detours listed right now.')
        else
          ...detours.take(5).map((detour) {
            final km = distanceFor(detour);
            final hasLocation =
                detour.latitude != null && detour.longitude != null;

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
                        km == null
                            ? _dateLabel(detour)
                            : '${_dateLabel(detour)} · ${km.toStringAsFixed(1)} km away',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade600,
                        ),
                      ),
                      if (hasLocation) ...[
                        const SizedBox(height: 4),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            onPressed: () => _openDirections(context, detour),
                            icon: const Icon(Icons.directions),
                            label: Text(
                              AppLocalizations.of(context)!.getDirections,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            );
          }),
      ],
    );
  }
}