import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../services/community_service.dart';
import '../services/traffic_camera_service.dart';
import '../services/user_preferences_service.dart';
import 'sign_in_prompt.dart';

class TrafficCamerasSection extends StatefulWidget {
  final LatLng? center;

  const TrafficCamerasSection({super.key, this.center});

  @override
  State<TrafficCamerasSection> createState() => _TrafficCamerasSectionState();
}

class _RoadFilterSpec {
  final String label;
  final List<String> keywords;

  const _RoadFilterSpec(this.label, this.keywords);

  bool matches(TrafficCamera camera) {
    final lower = camera.name.toLowerCase();
    for (final keyword in keywords) {
      if (lower.contains(keyword)) return true;
    }
    return false;
  }
}

const List<String> _quadrantFilters = ['All', 'NW', 'NE', 'SW', 'SE'];

const List<_RoadFilterSpec> _mainRoadFilters = [
  _RoadFilterSpec('Deerfoot Tr', ['deerfoot']),
  _RoadFilterSpec('Stoney Tr', ['stoney', 'hwy 201', '201']),
  _RoadFilterSpec('Crowchild Tr', ['crowchild']),
  _RoadFilterSpec('Glenmore Tr', ['glenmore']),
  _RoadFilterSpec('Bow Tr', ['bow tr', 'bow trail']),
  _RoadFilterSpec('Macleod Tr', ['macleod']),
  _RoadFilterSpec('Memorial Dr', ['memorial']),
  _RoadFilterSpec('16 Ave', ['16 ave', '16th ave', 'trans-canada', 'hwy 1']),
  _RoadFilterSpec('Sarcee Tr', ['sarcee']),
  _RoadFilterSpec('Shaganappi Tr', ['shaganappi']),
  _RoadFilterSpec('Barlow Tr', ['barlow']),
  _RoadFilterSpec('Blackfoot Tr', ['blackfoot']),
  _RoadFilterSpec('John Laurie Blvd', ['john laurie']),
  _RoadFilterSpec('Country Hills Blvd', ['country hills']),
  _RoadFilterSpec('McKnight Blvd', ['mcknight']),
  _RoadFilterSpec('Anderson Rd', ['anderson']),
  _RoadFilterSpec('Southland Dr', ['southland']),
  _RoadFilterSpec('Metis Tr', ['metis']),
  _RoadFilterSpec('Airport Tr', ['airport tr', 'airport trail']),
];

class _TrafficCamerasSectionState extends State<TrafficCamerasSection> {
  final TrafficCameraService _cameraService = TrafficCameraService();
  final ScrollController _scrollController = ScrollController();

  late Future<List<TrafficCamera>> _camerasFuture;
  String _selectedQuadrant = 'All';
  String _selectedRoad = 'All roads';
  bool _pinnedOnly = false;
  bool _prefsApplied = false;

  @override
  void initState() {
    super.initState();
    _camerasFuture = _cameraService.fetchCameras();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _resetScroll() {
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(0);
    }
  }

  void _scrollBy(double offset) {
    if (!_scrollController.hasClients) return;

    final position = _scrollController.position;
    final target = (position.pixels + offset)
        .clamp(position.minScrollExtent, position.maxScrollExtent)
        .toDouble();

    _scrollController.animateTo(
      target,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
    );
  }

  double _distanceFor(TrafficCamera camera) {
    final center = widget.center;

    if (center == null || camera.latitude == null || camera.longitude == null) {
      return double.infinity;
    }

    return distanceKm(
      center.latitude,
      center.longitude,
      camera.latitude!,
      camera.longitude!,
    );
  }

  String _quadrantOf(TrafficCamera camera) {
    final q = camera.quadrant.trim().toUpperCase();
    if (q == 'NW' || q == 'NE' || q == 'SW' || q == 'SE') {
      return q;
    }
    final match = RegExp(
      r'\b(NW|NE|SW|SE)\b',
    ).firstMatch(camera.name.toUpperCase());
    if (match != null) {
      return match.group(1)!;
    }
    if (camera.latitude != null && camera.longitude != null) {
      final ns = camera.latitude! >= 51.0486 ? 'N' : 'S';
      final ew = camera.longitude! >= -114.0625 ? 'E' : 'W';
      return '$ns$ew';
    }
    return '';
  }

  void _openCameraFullView(
    BuildContext context,
    List<TrafficCamera> cameras,
    int initialIndex,
  ) {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black87,
      builder: (dialogContext) {
        return _CameraFullscreenViewer(
          cameras: cameras,
          initialIndex: initialIndex,
          distanceFor: _distanceFor,
          quadrantOf: _quadrantOf,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final prefs = context.watch<UserPreferencesService>();
    final pinnedIds = prefs.trafficPinnedCameraIds.toSet();

    if (!_prefsApplied && prefs.isSignedIn && !prefs.isLoading) {
      _prefsApplied = true;
      final savedQ = prefs.trafficDefaultQuadrant;
      if (_quadrantFilters.contains(savedQ)) {
        _selectedQuadrant = savedQ;
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          t.liveTrafficCameras,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
            color: const Color(0xFF092C4C),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          t.liveTrafficCamerasDesc,
          style: TextStyle(color: Colors.grey.shade700, fontSize: 13),
        ),
        const SizedBox(height: 10),
        FutureBuilder<List<TrafficCamera>>(
          future: _camerasFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const SizedBox(
                height: 210,
                child: Center(child: CircularProgressIndicator()),
              );
            }

            if (snapshot.hasError) {
              return SelectableText(
                t.cameraError(snapshot.error.toString()),
                style: const TextStyle(color: Colors.red),
              );
            }

            final allCameras = List<TrafficCamera>.of(snapshot.data ?? []);

            if (allCameras.isEmpty) {
              return Text(t.noCameraImagesReturned);
            }

            if (widget.center != null) {
              allCameras.sort(
                (a, b) => _distanceFor(a).compareTo(_distanceFor(b)),
              );
            }

            // Count per quadrant for filter badges.
            final quadrantCounts = <String, int>{
              'All': allCameras.length,
              'NW': 0,
              'NE': 0,
              'SW': 0,
              'SE': 0,
            };
            for (final cam in allCameras) {
              final q = _quadrantOf(cam);
              if (quadrantCounts.containsKey(q)) {
                quadrantCounts[q] = quadrantCounts[q]! + 1;
              }
            }

            final quadrantCameras = _selectedQuadrant == 'All'
                ? allCameras
                : allCameras
                      .where((cam) => _quadrantOf(cam) == _selectedQuadrant)
                      .toList();

            // Build available main-road filters for the selected quadrant.
            final availableRoads = <(_RoadFilterSpec, int)>[];
            for (final spec in _mainRoadFilters) {
              final count = quadrantCameras
                  .where((cam) => spec.matches(cam))
                  .length;
              if (count > 0) {
                availableRoads.add((spec, count));
              }
            }

            final activeRoadSpec = availableRoads
                .where((entry) => entry.$1.label == _selectedRoad)
                .map((entry) => entry.$1)
                .firstOrNull;
            final effectiveSelectedRoad = activeRoadSpec != null
                ? _selectedRoad
                : 'All roads';

            final filteredCameras = _pinnedOnly
                ? allCameras.where((cam) => pinnedIds.contains(cam.id)).toList()
                : (activeRoadSpec == null
                      ? quadrantCameras
                      : quadrantCameras
                            .where((cam) => activeRoadSpec.matches(cam))
                            .toList());

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Quadrant + Pinned filter row
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: FilterChip(
                          avatar: Icon(
                            prefs.isSignedIn ? Icons.star : Icons.lock_outline,
                            size: 16,
                            color: _pinnedOnly ? Colors.amber.shade800 : null,
                          ),
                          label: Text(
                            t.pinnedCount(pinnedIds.length.toString()),
                          ),
                          selected: _pinnedOnly,
                          selectedColor: const Color(0xFFFFF0C2),
                          visualDensity: VisualDensity.compact,
                          onSelected: (value) {
                            if (!prefs.isSignedIn) {
                              promptSignInForPersonalization(
                                context,
                                featureName: t.pinnedTrafficCamerasFeature,
                              );
                              return;
                            }
                            setState(() => _pinnedOnly = value);
                            _resetScroll();
                          },
                        ),
                      ),
                      ..._quadrantFilters.map((quadrant) {
                        final count = quadrantCounts[quadrant] ?? 0;
                        final label = quadrant == 'All' ? t.all : quadrant;
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text('$label ($count)'),
                            selected:
                                !_pinnedOnly && _selectedQuadrant == quadrant,
                            visualDensity: VisualDensity.compact,
                            onSelected: (_) {
                              setState(() {
                                _pinnedOnly = false;
                                _selectedQuadrant = quadrant;
                                _selectedRoad = 'All roads';
                              });
                              if (prefs.isSignedIn) {
                                prefs.updateTraffic({
                                  'defaultQuadrant': quadrant,
                                });
                              }
                              _resetScroll();
                            },
                          ),
                        );
                      }),
                    ],
                  ),
                ),
                if (availableRoads.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  // Main road filter row
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(
                              '${t.allRoads} (${quadrantCameras.length})',
                            ),
                            selected: effectiveSelectedRoad == 'All roads',
                            visualDensity: VisualDensity.compact,
                            onSelected: (_) {
                              setState(() => _selectedRoad = 'All roads');
                              _resetScroll();
                            },
                          ),
                        ),
                        ...availableRoads.map((entry) {
                          final spec = entry.$1;
                          final count = entry.$2;
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text('${spec.label} ($count)'),
                              selected: effectiveSelectedRoad == spec.label,
                              visualDensity: VisualDensity.compact,
                              onSelected: (_) {
                                setState(() => _selectedRoad = spec.label);
                                _resetScroll();
                              },
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                if (filteredCameras.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Text(t.noCamerasMatchFilter),
                  )
                else
                  SizedBox(
                    height: 210,
                    child: Stack(
                      children: [
                        ScrollConfiguration(
                          behavior: ScrollConfiguration.of(context).copyWith(
                            dragDevices: {
                              PointerDeviceKind.touch,
                              PointerDeviceKind.mouse,
                              PointerDeviceKind.trackpad,
                            },
                          ),
                          child: Scrollbar(
                            controller: _scrollController,
                            thumbVisibility: true,
                            child: ListView.separated(
                              controller: _scrollController,
                              scrollDirection: Axis.horizontal,
                              padding: const EdgeInsets.only(bottom: 16),
                              itemCount: filteredCameras.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(width: 12),
                              itemBuilder: (context, index) {
                                final camera = filteredCameras[index];
                                final km = _distanceFor(camera);
                                final label = camera.name.isEmpty
                                    ? t.trafficCameraFallback
                                    : camera.name;
                                final title = km.isFinite
                                    ? '$label · ${km.toStringAsFixed(1)} km'
                                    : label;

                                return SizedBox(
                                  width: 260,
                                  child: Card(
                                    clipBehavior: Clip.antiAlias,
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Expanded(
                                          child: GestureDetector(
                                            onTap: () => _openCameraFullView(
                                              context,
                                              filteredCameras,
                                              index,
                                            ),
                                            child: Image.network(
                                              camera.imageUrl,
                                              webHtmlElementStrategy:
                                                  WebHtmlElementStrategy.prefer,
                                              width: double.infinity,
                                              fit: BoxFit.cover,
                                              errorBuilder: (_, error, __) {
                                                debugPrint(
                                                  'Camera image failed: '
                                                  '${camera.imageUrl} -> $error',
                                                );
                                                return const Center(
                                                  child: Icon(
                                                    Icons.videocam_off,
                                                  ),
                                                );
                                              },
                                            ),
                                          ),
                                        ),
                                        Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 4,
                                          ),
                                          child: Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  title,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                              ),
                                              IconButton(
                                                padding: EdgeInsets.zero,
                                                constraints:
                                                    const BoxConstraints(
                                                      minWidth: 32,
                                                      minHeight: 32,
                                                    ),
                                                tooltip:
                                                    pinnedIds.contains(
                                                      camera.id,
                                                    )
                                                    ? t.unpinCamera
                                                    : t.pinCamera,
                                                icon: Icon(
                                                  pinnedIds.contains(camera.id)
                                                      ? Icons.star
                                                      : Icons.star_border,
                                                  size: 20,
                                                  color:
                                                      pinnedIds.contains(
                                                        camera.id,
                                                      )
                                                      ? Colors.amber.shade700
                                                      : Colors.grey.shade600,
                                                ),
                                                onPressed: () {
                                                  if (!prefs.isSignedIn) {
                                                    promptSignInForPersonalization(
                                                      context,
                                                      featureName: t
                                                          .pinnedTrafficCamerasFeature,
                                                    );
                                                    return;
                                                  }
                                                  final next = List<String>.of(
                                                    pinnedIds,
                                                  );
                                                  if (next.contains(
                                                    camera.id,
                                                  )) {
                                                    next.remove(camera.id);
                                                  } else {
                                                    next.add(camera.id);
                                                  }
                                                  prefs.updateTraffic({
                                                    'pinnedCameraIds': next,
                                                  });
                                                },
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                        Positioned(
                          left: 4,
                          top: 0,
                          bottom: 16,
                          child: Center(
                            child: _ScrollArrowButton(
                              icon: Icons.chevron_left,
                              tooltip: t.scrollLeft,
                              onPressed: () => _scrollBy(-552),
                            ),
                          ),
                        ),
                        Positioned(
                          right: 4,
                          top: 0,
                          bottom: 16,
                          child: Center(
                            child: _ScrollArrowButton(
                              icon: Icons.chevron_right,
                              tooltip: t.scrollRight,
                              onPressed: () => _scrollBy(552),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _CameraFullscreenViewer extends StatefulWidget {
  final List<TrafficCamera> cameras;
  final int initialIndex;
  final double Function(TrafficCamera) distanceFor;
  final String Function(TrafficCamera) quadrantOf;

  const _CameraFullscreenViewer({
    required this.cameras,
    required this.initialIndex,
    required this.distanceFor,
    required this.quadrantOf,
  });

  @override
  State<_CameraFullscreenViewer> createState() =>
      _CameraFullscreenViewerState();
}

class _CameraFullscreenViewerState extends State<_CameraFullscreenViewer> {
  late final PageController _pageController;
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _pageController = PageController(initialPage: widget.initialIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _goTo(int index) {
    if (index < 0 || index >= widget.cameras.length) return;
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final camera = widget.cameras[_currentIndex];
    final label = camera.name.isEmpty ? t.trafficCameraFallback : camera.name;
    final quadrant = widget.quadrantOf(camera);
    final km = widget.distanceFor(camera);
    final subtitleParts = <String>[
      if (quadrant.isNotEmpty) t.quadrantCalgary(quadrant),
      if (km.isFinite) t.distanceKmAway(km.toStringAsFixed(1)),
    ];

    return Dialog.fullscreen(
      backgroundColor: Colors.black,
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
              _goTo(_currentIndex - 1),
          const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
              _goTo(_currentIndex + 1),
          const SingleActivator(LogicalKeyboardKey.escape): () =>
              Navigator.of(context).pop(),
        },
        child: Focus(
          autofocus: true,
          child: Stack(
            children: [
              ScrollConfiguration(
                behavior: ScrollConfiguration.of(context).copyWith(
                  dragDevices: {
                    PointerDeviceKind.touch,
                    PointerDeviceKind.mouse,
                    PointerDeviceKind.trackpad,
                  },
                ),
                child: PageView.builder(
                  controller: _pageController,
                  itemCount: widget.cameras.length,
                  onPageChanged: (index) {
                    setState(() => _currentIndex = index);
                  },
                  itemBuilder: (context, index) {
                    final item = widget.cameras[index];
                    return Center(
                      child: InteractiveViewer(
                        maxScale: 4.0,
                        child: Image.network(
                          item.imageUrl,
                          webHtmlElementStrategy: WebHtmlElementStrategy.prefer,
                          fit: BoxFit.contain,
                          errorBuilder: (_, error, __) {
                            return const Center(
                              child: Icon(
                                Icons.videocam_off,
                                color: Colors.white,
                                size: 48,
                              ),
                            );
                          },
                        ),
                      ),
                    );
                  },
                ),
              ),
              // Top bar with title, counter, and close button
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(16, 16, 12, 12),
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Colors.black87, Colors.transparent],
                    ),
                  ),
                  child: SafeArea(
                    bottom: false,
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                label,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              if (subtitleParts.isNotEmpty)
                                Text(
                                  subtitleParts.join(' · '),
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 13,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            '${_currentIndex + 1} / ${widget.cameras.length}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        IconButton(
                          icon: const Icon(
                            Icons.close,
                            color: Colors.white,
                            size: 30,
                          ),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              // Left arrow button
              if (_currentIndex > 0)
                Positioned(
                  left: 12,
                  top: 0,
                  bottom: 0,
                  child: Center(
                    child: Material(
                      color: Colors.black54,
                      shape: const CircleBorder(),
                      child: IconButton(
                        icon: const Icon(
                          Icons.chevron_left,
                          color: Colors.white,
                          size: 34,
                        ),
                        tooltip: t.previousCamera,
                        onPressed: () => _goTo(_currentIndex - 1),
                      ),
                    ),
                  ),
                ),
              // Right arrow button
              if (_currentIndex < widget.cameras.length - 1)
                Positioned(
                  right: 12,
                  top: 0,
                  bottom: 0,
                  child: Center(
                    child: Material(
                      color: Colors.black54,
                      shape: const CircleBorder(),
                      child: IconButton(
                        icon: const Icon(
                          Icons.chevron_right,
                          color: Colors.white,
                          size: 34,
                        ),
                        tooltip: t.nextCamera,
                        onPressed: () => _goTo(_currentIndex + 1),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ScrollArrowButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  const _ScrollArrowButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.9),
      shape: const CircleBorder(),
      elevation: 3,
      child: IconButton(
        icon: Icon(icon),
        tooltip: tooltip,
        color: const Color(0xFF092C4C),
        onPressed: onPressed,
      ),
    );
  }
}
