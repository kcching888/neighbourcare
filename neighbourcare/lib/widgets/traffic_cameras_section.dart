import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../services/community_service.dart';
import '../services/traffic_camera_service.dart';

class TrafficCamerasSection extends StatefulWidget {
  final LatLng? center;

  const TrafficCamerasSection({super.key, this.center});

  @override
  State<TrafficCamerasSection> createState() => _TrafficCamerasSectionState();
}

class _TrafficCamerasSectionState extends State<TrafficCamerasSection> {
  final TrafficCameraService _cameraService = TrafficCameraService();
  final ScrollController _scrollController = ScrollController();

  late Future<List<TrafficCamera>> _camerasFuture;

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

    if (center == null ||
        camera.latitude == null ||
        camera.longitude == null) {
      return double.infinity;
    }

    return distanceKm(
      center.latitude,
      center.longitude,
      camera.latitude!,
      camera.longitude!,
    );
  }

  void _openCameraFullView(BuildContext context, TrafficCamera camera) {
    final label = camera.name.isEmpty ? 'Traffic camera' : camera.name;

    showDialog(
      context: context,
      barrierColor: Colors.black87,
      builder: (dialogContext) {
        return Dialog.fullscreen(
          backgroundColor: Colors.black,
          child: Stack(
            children: [
              Center(
                child: InteractiveViewer(
                  maxScale: 4.0,
                  child: Image.network(
                    camera.imageUrl,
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
              ),
              Positioned(
                top: 16,
                left: 16,
                right: 16,
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        label,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(
                        Icons.close,
                        color: Colors.white,
                        size: 30,
                      ),
                      onPressed: () => Navigator.of(dialogContext).pop(),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Live traffic cameras',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: const Color(0xFF092C4C),
              ),
        ),
        const SizedBox(height: 4),
        Text(
          'Current road-condition images from the City of Calgary. Tap an image to enlarge.',
          style: TextStyle(color: Colors.grey.shade700, fontSize: 13),
        ),
        const SizedBox(height: 12),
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
                'Camera error: ${snapshot.error}',
                style: const TextStyle(color: Colors.red),
              );
            }

            final cameras = List<TrafficCamera>.of(snapshot.data ?? []);

            if (cameras.isEmpty) {
              return const Text('No camera images returned.');
            }

            if (widget.center != null) {
              cameras.sort(
                (a, b) => _distanceFor(a).compareTo(_distanceFor(b)),
              );
            }

            return SizedBox(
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
                        itemCount: cameras.length,
                        separatorBuilder: (_, __) =>
                            const SizedBox(width: 12),
                        itemBuilder: (context, index) {
                          final camera = cameras[index];
                          final km = _distanceFor(camera);
                          final label = camera.name.isEmpty
                              ? 'Traffic camera'
                              : camera.name;
                          final title = km.isFinite
                              ? '$label · ${km.toStringAsFixed(1)} km'
                              : label;

                          return SizedBox(
                            width: 260,
                            child: Card(
                              clipBehavior: Clip.antiAlias,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: GestureDetector(
                                      onTap: () => _openCameraFullView(
                                          context, camera),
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
                                            child: Icon(Icons.videocam_off),
                                          );
                                        },
                                      ),
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.all(8),
                                    child: Text(
                                      title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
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
                        tooltip: 'Scroll left',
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
                        tooltip: 'Scroll right',
                        onPressed: () => _scrollBy(552),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ],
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
      color: Colors.white.withOpacity(0.9),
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