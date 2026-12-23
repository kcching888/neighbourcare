import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:provider/provider.dart';
import '../services/locale_provider.dart';
import '../services/font_size_provider.dart';
import '../services/user_preferences_service.dart';
import '../l10n/app_localizations.dart';

import '../services/traffic_service.dart';
import '../services/traffic_camera_service.dart';
import '../services/construction_service.dart';
import '../services/road_conditions_service.dart';
import '../widgets/sign_in_prompt.dart';
import '../widgets/traffic_cameras_section.dart';
import '../services/community_service.dart';

import '../widgets/top_banner_widget.dart';
import 'login_page.dart';

enum TrafficViewMode { list, map }

class TrafficPage extends StatefulWidget {
  const TrafficPage({super.key});

  @override
  State<TrafficPage> createState() => _TrafficPageState();
}

class _TrafficPageState extends State<TrafficPage> {
  final _trafficService = TrafficService();
  final _constructionService = ConstructionService();
  final _cameraService = TrafficCameraService();
  final _roadConditionsService = RoadConditionsService();
  final _communityService = CommunityService();

  late Future<List<TrafficIncident>> _trafficFuture;
  late Future<List<ConstructionDetour>> _constructionFuture;
  late Future<List<TrafficCamera>> _camerasFuture;
  late Future<List<RoadConditionSegment>> _roadConditionsFuture;

  TrafficViewMode _viewMode = TrafficViewMode.list;
  String _selectedFilter = 'All';
  bool _showRoadConditions = true;
  bool _incidentsExpanded = false;
  bool _prefsApplied = false;
  DateTime? _lastRefreshedAt;

  List<CommunityLocation> _communities = [];
  CommunityLocation? _community;

  @override
  void initState() {
    super.initState();
    _trafficFuture = _trafficService.fetchCurrentIncidents();
    _constructionFuture = _constructionService.fetchDetours();
    _camerasFuture = _cameraService.fetchCameras();
    _roadConditionsFuture = _roadConditionsService.fetchRoadConditions();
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
        _community = communities.where((c) => c.code == savedCode).firstOrNull;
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
      _roadConditionsFuture = _roadConditionsService.fetchRoadConditions();
      _lastRefreshedAt = DateTime.now();
    });

    await _trafficFuture;
    await _constructionFuture;
    await _camerasFuture;
    await _roadConditionsFuture;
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
          content: Text(
            AppLocalizations.of(context)!.couldNotOpenTrafficReport,
          ),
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
    final fontSizeProvider = Provider.of<FontSizeProvider>(
      context,
      listen: false,
    );
    final prefs = context.watch<UserPreferencesService>();

    if (!_prefsApplied && prefs.isSignedIn && !prefs.isLoading) {
      _prefsApplied = true;
      _viewMode = prefs.trafficDefaultViewMode == 'map'
          ? TrafficViewMode.map
          : TrafficViewMode.list;
      _showRoadConditions = prefs.trafficShowRoadConditions;
    }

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
          Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (_) => const LoginPage()));
        },
      ),
      body: FutureBuilder<List<TrafficIncident>>(
        future: _trafficFuture,
        builder: (context, incidentSnapshot) {
          if (incidentSnapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (incidentSnapshot.hasError) {
            return _TrafficErrorState(onRetry: _refresh);
          }

          final incidents = incidentSnapshot.data ?? [];

          final incidentTypes =
              incidents
                  .map((incident) => incident.incidentInfo.trim())
                  .where((type) => type.isNotEmpty)
                  .toSet()
                  .toList()
                ..sort();

          final filterOptions = ['All', ...incidentTypes];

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
                                AppLocalizations.of(
                                  context,
                                )!.calgaryCommunityHubTraffic,
                                style: Theme.of(context).textTheme.titleLarge
                                    ?.copyWith(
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
                            label: Text(t.myCommunity),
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
                              t.showingNearestTo(_community!.name),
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
                                  label: Text(
                                    AppLocalizations.of(context)!.listLabel,
                                  ),
                                ),
                                ButtonSegment<TrafficViewMode>(
                                  value: TrafficViewMode.map,
                                  icon: const Icon(Icons.map),
                                  label: Text(
                                    AppLocalizations.of(context)!.mapLabel,
                                  ),
                                ),
                              ],
                              selected: {_viewMode},
                              onSelectionChanged:
                                  (Set<TrafficViewMode> newSelection) {
                                    final next = newSelection.first;
                                    setState(() {
                                      _viewMode = next;
                                    });
                                    if (prefs.isSignedIn) {
                                      prefs.updateTraffic({
                                        'defaultViewMode':
                                            next == TrafficViewMode.map
                                            ? 'map'
                                            : 'list',
                                      });
                                    }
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
                                  label: Text(filter == 'All' ? t.all : filter),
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

                        if (_viewMode == TrafficViewMode.map) ...[
                          FutureBuilder<List<RoadConditionSegment>>(
                            future: _roadConditionsFuture,
                            builder: (context, roadSnapshot) {
                              return _TrafficMap(
                                incidents: filteredIncidents,
                                detours: constructionDetours,
                                cameras: cameras,
                                roadConditions: roadSnapshot.data ?? const [],
                                showRoadConditions: _showRoadConditions,
                                onToggleRoadConditions: (value) {
                                  setState(() {
                                    _showRoadConditions = value;
                                  });
                                  if (prefs.isSignedIn) {
                                    prefs.updateTraffic({
                                      'showRoadConditions': value,
                                    });
                                  }
                                },
                                formatDateTime: _formatDateTime,
                              );
                            },
                          ),
                          const SizedBox(height: 20),
                          TrafficCamerasSection(center: _community?.center),
                        ] else ...[
                          TrafficCamerasSection(center: _community?.center),
                          const SizedBox(height: 20),
                          Card(
                            clipBehavior: Clip.antiAlias,
                            child: Column(
                              children: [
                                InkWell(
                                  onTap: () {
                                    setState(() {
                                      _incidentsExpanded = !_incidentsExpanded;
                                    });
                                  },
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 14,
                                    ),
                                    child: Row(
                                      children: [
                                        const Icon(
                                          Icons.warning_amber_rounded,
                                          color: Color(0xFFB54708),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Text(
                                            t.trafficIncidentsCount(
                                              filteredIncidents.length
                                                  .toString(),
                                            ),
                                            style: Theme.of(context)
                                                .textTheme
                                                .titleMedium
                                                ?.copyWith(
                                                  fontWeight: FontWeight.bold,
                                                  color: const Color(
                                                    0xFF092C4C,
                                                  ),
                                                ),
                                          ),
                                        ),
                                        Text(
                                          _incidentsExpanded
                                              ? t.hideLabel
                                              : t.showLabel,
                                          style: const TextStyle(
                                            color: Color(0xFF0C7A6C),
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        Icon(
                                          _incidentsExpanded
                                              ? Icons.expand_less
                                              : Icons.expand_more,
                                          color: const Color(0xFF0C7A6C),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                if (_incidentsExpanded) ...[
                                  const Divider(height: 1),
                                  Padding(
                                    padding: const EdgeInsets.all(12),
                                    child: filteredIncidents.isEmpty
                                        ? const _TrafficEmptyState()
                                        : Column(
                                            children: filteredIncidents
                                                .map(
                                                  (incident) =>
                                                      _TrafficIncidentCard(
                                                        incident: incident,
                                                        formatDateTime:
                                                            _formatDateTime,
                                                        distanceFromCommunity:
                                                            _incidentDistanceKm(
                                                              incident,
                                                            ),
                                                      ),
                                                )
                                                .toList(),
                                          ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],

                        const SizedBox(height: 20),

                        // --- CONSTRUCTION DETOURS ---
                        _ConstructionSection(
                          detours: constructionDetours,
                          isLoading:
                              constructionSnapshot.connectionState ==
                              ConnectionState.waiting,
                          error: constructionSnapshot.error,
                          distanceFor: _detourDistanceKm,
                        ),

                        const SizedBox(height: 8),
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  AppLocalizations.of(
                                    context,
                                  )!.officialSourceLabel,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  AppLocalizations.of(
                                    context,
                                  )!.trafficDetailsWarning,
                                  style: TextStyle(color: Colors.grey.shade700),
                                ),
                                const SizedBox(height: 8),
                                TextButton.icon(
                                  onPressed: _openOfficialReport,
                                  icon: const Icon(Icons.open_in_new),
                                  label: Text(
                                    AppLocalizations.of(
                                      context,
                                    )!.openCityTrafficReport,
                                  ),
                                ),
                                Text(
                                  AppLocalizations.of(
                                    context,
                                  )!.sourceCalgaryOpenData,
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
    final t = AppLocalizations.of(context)!;
    final location = incident.incidentInfo.isEmpty
        ? t.locationUnavailable
        : incident.incidentInfo;

    final description = incident.description.isEmpty
        ? t.trafficIncidentReported
        : incident.description;

    final distanceText = distanceFromCommunity == null
        ? ''
        : ' · ${t.distanceKmAway(distanceFromCommunity!.toStringAsFixed(1))}';

    final hasLocation = incident.latitude != null && incident.longitude != null;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        contentPadding: const EdgeInsets.all(16),
        leading: const CircleAvatar(
          backgroundColor: Color(0xFFFFF0E5),
          child: Icon(Icons.warning_amber_rounded, color: Color(0xFFB54708)),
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
                '${incident.quadrant.isEmpty ? t.calgary : t.quadrantCalgary(incident.quadrant)}'
                ' · ${t.sourceUpdated(incident.source, formatDateTime(incident.modifiedDateTime))}'
                '$distanceText',
                style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
              ),
              if (hasLocation) ...[
                const SizedBox(height: 4),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => _openDirections(context),
                    icon: const Icon(Icons.directions),
                    label: Text(AppLocalizations.of(context)!.getDirections),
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

  const _TrafficErrorState({required this.onRetry});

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
  static const String _cartoApiKey = String.fromEnvironment(
    'CARTO_BASEMAPS_API_KEY',
  );

  final List<TrafficIncident> incidents;
  final List<ConstructionDetour> detours;
  final List<TrafficCamera> cameras;
  final List<RoadConditionSegment> roadConditions;
  final bool showRoadConditions;
  final ValueChanged<bool> onToggleRoadConditions;
  final String Function(DateTime?) formatDateTime;

  const _TrafficMap({
    required this.incidents,
    required this.detours,
    required this.cameras,
    required this.roadConditions,
    required this.showRoadConditions,
    required this.onToggleRoadConditions,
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
    final t = AppLocalizations.of(context)!;
    final mappableIncidents = incidents
        .where(
          (incident) => incident.latitude != null && incident.longitude != null,
        )
        .toList();

    final mappableDetours = detours
        .where((detour) => detour.latitude != null && detour.longitude != null)
        .toList();

    final mappableCameras = cameras
        .where((camera) => camera.latitude != null && camera.longitude != null)
        .toList();

    final visibleRoadConditions = showRoadConditions
        ? roadConditions
        : const <RoadConditionSegment>[];

    if (mappableIncidents.isEmpty &&
        mappableDetours.isEmpty &&
        mappableCameras.isEmpty &&
        visibleRoadConditions.isEmpty) {
      return const _TrafficEmptyState();
    }

    const calgaryCentre = LatLng(51.0447, -114.0719);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            FilterChip(
              avatar: const Icon(Icons.ac_unit, size: 16),
              label: Text(
                roadConditions.isEmpty
                    ? t.roadConditions
                    : '${t.roadConditions} (${roadConditions.length})',
                style: const TextStyle(fontSize: 12),
              ),
              selected: showRoadConditions,
              onSelected: onToggleRoadConditions,
              visualDensity: VisualDensity.compact,
            ),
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
                  t.trafficIncidentCount(mappableIncidents.length.toString()),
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
                  t.constructionDetourCount(mappableDetours.length.toString()),
                  style: const TextStyle(fontSize: 12),
                ),
              ],
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.videocam, size: 18, color: Color(0xFF1565C0)),
                const SizedBox(width: 4),
                Text(
                  t.trafficCameraCount(mappableCameras.length.toString()),
                  style: const TextStyle(fontSize: 12),
                ),
              ],
            ),
          ],
        ),
        if (showRoadConditions) ...[
          const SizedBox(height: 6),
          if (roadConditions.isNotEmpty)
            Wrap(
              spacing: 12,
              runSpacing: 4,
              children: [
                _RoadLegendItem(
                  color: const Color(0xFF2E7D32),
                  label: t.roadBare,
                ),
                _RoadLegendItem(
                  color: const Color(0xFFF9A825),
                  label: t.roadPartlyCovered,
                ),
                _RoadLegendItem(
                  color: const Color(0xFF1976D2),
                  label: t.roadSnowCovered,
                ),
                _RoadLegendItem(
                  color: const Color(0xFF8E24AA),
                  label: t.roadIcy,
                ),
                _RoadLegendItem(
                  color: const Color(0xFFC62828),
                  label: t.roadClosed,
                ),
                if (roadConditions.any(
                  (segment) => segment.level == RoadConditionLevel.unknown,
                ))
                  _RoadLegendItem(
                    color: const Color(0xFF546E7A),
                    label: t.roadNotReported,
                  ),
              ],
            )
          else if (!RoadConditionsService.isConfigured)
            Text(
              t.roadConditionsAddKeyHint,
              style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
            )
          else
            Text(
              t.roadConditionsCorsHint,
              style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
            ),
        ],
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
                  urlTemplate: showRoadConditions && _cartoApiKey.isNotEmpty
                      ? 'https://{s}.basemaps.cartocdn.com/light_all/{z}/{x}/{y}.png?key=$_cartoApiKey'
                      : 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  subdomains: showRoadConditions && _cartoApiKey.isNotEmpty
                      ? const ['a', 'b', 'c', 'd']
                      : const [],
                  userAgentPackageName: 'ca.neighbourcare.app',
                ),

                // --- ROAD CONDITIONS POLYLINE LAYER (511 ALBERTA) ---
                if (visibleRoadConditions.isNotEmpty)
                  PolylineLayer(
                    polylines: [
                      for (final segment in visibleRoadConditions)
                        for (final line in segment.polylines)
                          Polyline(
                            points: line,
                            color: segment.color.withValues(alpha: 0.85),
                            strokeWidth: 5,
                          ),
                    ],
                  ),

                // --- ROAD CONDITION TAP MARKERS ---
                if (visibleRoadConditions.isNotEmpty)
                  MarkerLayer(
                    markers: visibleRoadConditions
                        .where((segment) => segment.midpoint != null)
                        .map((segment) {
                          return Marker(
                            point: segment.midpoint!,
                            width: 18,
                            height: 18,
                            child: GestureDetector(
                              onTap: () {
                                showModalBottomSheet<void>(
                                  context: context,
                                  showDragHandle: true,
                                  builder: (sheetContext) {
                                    return Padding(
                                      padding: const EdgeInsets.all(20),
                                      child: Wrap(
                                        runSpacing: 10,
                                        children: [
                                          Text(
                                            segment.roadwayName.isEmpty
                                                ? t.highwayRoadCondition
                                                : segment.roadwayName,
                                            style: Theme.of(
                                              sheetContext,
                                            ).textTheme.titleLarge,
                                          ),
                                          if (segment
                                              .locationDescription
                                              .isNotEmpty)
                                            Text(segment.locationDescription),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 4,
                                            ),
                                            decoration: BoxDecoration(
                                              color: segment.color.withValues(
                                                alpha: 0.16,
                                              ),
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                              border: Border.all(
                                                color: segment.color,
                                              ),
                                            ),
                                            child: Text(
                                              segment.primaryCondition,
                                              style: TextStyle(
                                                color: segment.color,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                          if (segment
                                              .secondaryConditions
                                              .isNotEmpty)
                                            Text(
                                              t.additionalPrefix(
                                                segment.secondaryConditions
                                                    .join(', '),
                                              ),
                                            ),
                                          if (segment.visibility.isNotEmpty)
                                            Text(
                                              t.visibilityPrefix(
                                                segment.visibility,
                                              ),
                                            ),
                                          Text(
                                            t.sourceUpdated(
                                              '511 Alberta',
                                              formatDateTime(
                                                segment.lastUpdated,
                                              ),
                                            ),
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: Colors.grey.shade600,
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  },
                                );
                              },
                              child: Container(
                                decoration: BoxDecoration(
                                  color: segment.color,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white,
                                    width: 1.5,
                                  ),
                                ),
                              ),
                            ),
                          );
                        })
                        .toList(),
                  ),

                // --- TRAFFIC CAMERA MARKERS ---
                MarkerLayer(
                  markers: mappableCameras.map((camera) {
                    return Marker(
                      point: LatLng(camera.latitude!, camera.longitude!),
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
                                          ? t.trafficCameraFallback
                                          : camera.name,
                                      style: Theme.of(
                                        sheetContext,
                                      ).textTheme.titleLarge,
                                    ),
                                    if (camera.quadrant.isNotEmpty)
                                      Text(t.quadrantCalgary(camera.quadrant)),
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
                                      label: Text(t.getDirections),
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
                      point: LatLng(detour.latitude!, detour.longitude!),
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
                                          ? t.constructionDetourFallback
                                          : detour.title,
                                      style: Theme.of(
                                        sheetContext,
                                      ).textTheme.titleLarge,
                                    ),
                                    if (detour.description.isNotEmpty)
                                      Text(detour.description),
                                    if (detour.startDateTime != null ||
                                        detour.endDateTime != null)
                                      Text(
                                        '${detour.startDateTime == null ? '' : t.startsDate(formatDateTime(detour.startDateTime))}'
                                        '${detour.endDateTime == null ? '' : ' · ${t.untilDate(formatDateTime(detour.endDateTime))}'}',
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
                                      label: Text(t.getDirections),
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
                      point: LatLng(incident.latitude!, incident.longitude!),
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
                                          ? AppLocalizations.of(
                                              context,
                                            )!.trafficIncidentFallback
                                          : incident.incidentInfo,
                                      style: Theme.of(
                                        sheetContext,
                                      ).textTheme.titleLarge,
                                    ),
                                    Text(
                                      incident.description.isEmpty
                                          ? AppLocalizations.of(
                                              context,
                                            )!.trafficIncidentReported
                                          : incident.description,
                                    ),
                                    Text(
                                      AppLocalizations.of(
                                        context,
                                      )!.updatedPrefix(
                                        formatDateTime(
                                          incident.modifiedDateTime,
                                        ),
                                      ),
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
                                      label: Text(
                                        AppLocalizations.of(
                                          context,
                                        )!.getDirections,
                                      ),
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

                Align(
                  alignment: Alignment.bottomRight,
                  child: Padding(
                    padding: const EdgeInsets.all(6),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.85),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        child: Text(
                          showRoadConditions && _cartoApiKey.isNotEmpty
                              ? '© OpenStreetMap · © CARTO'
                              : '© OpenStreetMap contributors',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11,
                            color: Colors.black87,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ConstructionSection extends StatefulWidget {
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

  @override
  State<_ConstructionSection> createState() => _ConstructionSectionState();
}

class _ConstructionSectionState extends State<_ConstructionSection> {
  bool _expanded = false;

  String _dateLabel(AppLocalizations t, ConstructionDetour detour) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];

    String format(DateTime value) {
      final local = value.toLocal();
      return '${months[local.month - 1]} ${local.day}';
    }

    final start = detour.startDateTime;
    final end = detour.endDateTime;

    if (start != null && start.isAfter(DateTime.now())) {
      return end == null
          ? t.startsDate(format(start))
          : '${t.startsDate(format(start))} · ${t.untilDate(format(end))}';
    }

    if (end != null) {
      return t.untilDate(format(end));
    }

    return t.endDateNotListed;
  }

  Future<void> _openDirections(
    BuildContext context,
    ConstructionDetour detour,
  ) async {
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
    final t = AppLocalizations.of(context)!;
    final detours = widget.detours;
    final isLoading = widget.isLoading;
    final error = widget.error;
    final distanceFor = widget.distanceFor;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: () {
              setState(() {
                _expanded = !_expanded;
              });
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  const Icon(Icons.construction, color: Color(0xFF8A5A00)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          t.constructionAndDetoursCount(
                            detours.length.toString(),
                          ),
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(
                                fontWeight: FontWeight.bold,
                                color: const Color(0xFF092C4C),
                              ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          t.constructionSubtitle,
                          style: TextStyle(
                            color: Colors.grey.shade700,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    _expanded ? t.hideLabel : t.showLabel,
                    style: const TextStyle(
                      color: Color(0xFF0C7A6C),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    _expanded ? Icons.expand_less : Icons.expand_more,
                    color: const Color(0xFF0C7A6C),
                  ),
                ],
              ),
            ),
          ),
          if (_expanded) ...[
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.all(12),
              child: isLoading
                  ? const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  : error != null
                  ? SelectableText(
                      t.constructionError(error.toString()),
                      style: const TextStyle(color: Colors.red),
                    )
                  : detours.isEmpty
                  ? Text(t.noConstructionDetours)
                  : Column(
                      children: detours.take(5).map((detour) {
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
                                  ? t.constructionDetourFallback
                                  : detour.title,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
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
                                        ? _dateLabel(t, detour)
                                        : '${_dateLabel(t, detour)} · ${t.distanceKmAway(km.toStringAsFixed(1))}',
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
                                        onPressed: () =>
                                            _openDirections(context, detour),
                                        icon: const Icon(Icons.directions),
                                        label: Text(
                                          AppLocalizations.of(
                                            context,
                                          )!.getDirections,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
            ),
          ],
        ],
      ),
    );
  }
}

class _RoadLegendItem extends StatelessWidget {
  final Color color;
  final String label;

  const _RoadLegendItem({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 14,
          height: 4,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 4),
        Text(label, style: const TextStyle(fontSize: 12)),
      ],
    );
  }
}
