import 'dart:convert';

import 'package:http/http.dart' as http;

class TrafficCamera {
  final String id;
  final String name;
  final String imageUrl;
  final String quadrant;
  final double? latitude;
  final double? longitude;

  const TrafficCamera({
    required this.id,
    required this.name,
    required this.imageUrl,
    required this.quadrant,
    this.latitude,
    this.longitude,
  });

  factory TrafficCamera.fromJson(Map<String, dynamic> json) {
    final cameraUrl = json['camera_url'];

    String imageUrl = '';
    String description = '';

    if (cameraUrl is Map<String, dynamic>) {
      imageUrl = (cameraUrl['url'] as String? ?? '').trim();
      description = (cameraUrl['description'] as String? ?? '').trim();
    } else if (cameraUrl is String) {
      imageUrl = cameraUrl.trim();
    }

    double? latitude;
    double? longitude;

    final point = json['point'];
    if (point is Map<String, dynamic>) {
      final coordinates = point['coordinates'];
      if (coordinates is List && coordinates.length >= 2) {
        longitude = double.tryParse(coordinates[0].toString());
        latitude = double.tryParse(coordinates[1].toString());
      }
    }

    final location = (json['camera_location'] as String? ?? '').trim();

    return TrafficCamera(
      id: imageUrl.isNotEmpty ? imageUrl : description,
      name: location.isNotEmpty ? location : description,
      imageUrl: imageUrl,
      quadrant: (json['quadrant'] as String? ?? '').trim(),
      latitude: latitude,
      longitude: longitude,
    );
  }
}

class TrafficCameraService {
  static final Uri _endpoint = Uri.https(
    'data.calgary.ca',
    '/resource/k7p9-kppz.json',
    {
      r'$limit': '500',
    },
  );

  Future<List<TrafficCamera>> fetchCameras() async {
    final response = await http.get(_endpoint);

    if (response.statusCode != 200) {
      throw Exception(
        'Could not load Calgary traffic cameras '
        '(HTTP ${response.statusCode}).',
      );
    }

    final decoded = jsonDecode(response.body);

    if (decoded is! List) {
      throw const FormatException('Unexpected traffic camera data format.');
    }

    return decoded
        .whereType<Map<String, dynamic>>()
        .map(TrafficCamera.fromJson)
        .where((camera) => camera.imageUrl.isNotEmpty)
        .toList();
  }
}