import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

enum RoadConditionLevel { bare, partlyCovered, covered, icy, closed, unknown }

class RoadConditionSegment {
  final String roadwayName;
  final String locationDescription;
  final String primaryCondition;
  final List<String> secondaryConditions;
  final String visibility;
  final DateTime? lastUpdated;
  final List<List<LatLng>> polylines;

  const RoadConditionSegment({
    required this.roadwayName,
    required this.locationDescription,
    required this.primaryCondition,
    required this.secondaryConditions,
    required this.visibility,
    required this.lastUpdated,
    required this.polylines,
  });

  RoadConditionLevel get level {
    final text = primaryCondition.toLowerCase();
    if (text.contains('closed') ||
        text.contains('not recommended') ||
        text.contains('travel not rec') ||
        text.contains('impassable')) {
      return RoadConditionLevel.closed;
    }
    if (text.contains('icy') ||
        text.contains('ice') ||
        text.contains('freezing') ||
        text.contains('frz')) {
      return RoadConditionLevel.icy;
    }
    if (text.contains('partly') ||
        text.contains('ptly') ||
        text.contains('slush') ||
        text.contains('partial') ||
        text.contains('patchy') ||
        text.contains('fair')) {
      return RoadConditionLevel.partlyCovered;
    }
    if (text.contains('covered') ||
        text.contains('cvd') ||
        text.contains('snow') ||
        text.contains('snw') ||
        text.contains('packed') ||
        text.contains('pkd') ||
        text.contains('drifting') ||
        text.contains('blowing') ||
        text.contains('poor')) {
      return RoadConditionLevel.covered;
    }
    if (text.contains('bare') ||
        text.contains('dry') ||
        text.contains('wet') ||
        text.contains('good') ||
        text.contains('clear') ||
        text.contains('normal')) {
      return RoadConditionLevel.bare;
    }
    return RoadConditionLevel.unknown;
  }

  Color get color {
    switch (level) {
      case RoadConditionLevel.bare:
        return const Color(0xFF2E7D32); // Green
      case RoadConditionLevel.partlyCovered:
        return const Color(0xFFF9A825); // Amber
      case RoadConditionLevel.covered:
        return const Color(0xFF1976D2); // Blue (Snow covered)
      case RoadConditionLevel.icy:
        return const Color(0xFF8E24AA); // Purple (Icy)
      case RoadConditionLevel.closed:
        return const Color(0xFFC62828); // Red (Closed)
      case RoadConditionLevel.unknown:
        return const Color(0xFF546E7A); // Slate grey
    }
  }

  LatLng? get midpoint {
    for (final line in polylines) {
      if (line.isNotEmpty) {
        return line[line.length ~/ 2];
      }
    }
    return null;
  }

  factory RoadConditionSegment.from511Json(Map<String, dynamic> json) {
    final rawConditionValue =
        json['Primary Condition'] ??
        json['PrimaryCondition'] ??
        json['Condition'] ??
        json['RoadCondition'] ??
        json['OverallCondition'];

    final String rawPrimary;
    if (rawConditionValue is List) {
      rawPrimary = rawConditionValue
          .map((e) => e?.toString().trim() ?? '')
          .where((e) => e.isNotEmpty)
          .join(', ');
    } else {
      rawPrimary = (rawConditionValue ?? '').toString().trim();
    }

    final rawSecondary =
        json['Secondary Conditions'] ?? json['SecondaryConditions'];
    final secondary = rawSecondary is List
        ? rawSecondary
              .map((e) => e.toString().trim())
              .where((e) => e.isNotEmpty)
              .toList()
        : <String>[];

    final rawPolylines = json['EncodedPolyline'];
    final encodedStrings = <String>[];
    if (rawPolylines is List) {
      for (final item in rawPolylines) {
        final s = item?.toString().trim() ?? '';
        if (s.isNotEmpty) encodedStrings.add(s);
      }
    } else if (rawPolylines is String && rawPolylines.trim().isNotEmpty) {
      encodedStrings.add(rawPolylines.trim());
    }

    final decodedLines = encodedStrings
        .map(RoadConditionsService.decodePolyline)
        .where(
          (line) =>
              line.length >= 2 &&
              line.every(
                (p) =>
                    p.latitude >= 48.5 &&
                    p.latitude <= 60.5 &&
                    p.longitude >= -120.5 &&
                    p.longitude <= -109.5,
              ),
        )
        .toList();

    return RoadConditionSegment(
      roadwayName: (json['RoadwayName'] ?? '').toString().trim(),
      locationDescription: (json['LocationDescription'] ?? '')
          .toString()
          .trim(),
      primaryCondition: rawPrimary.isEmpty ? 'Unknown' : rawPrimary,
      secondaryConditions: secondary,
      visibility: (json['Visibility'] ?? '').toString().trim(),
      lastUpdated: _parseTimestamp(json['LastUpdated']),
      polylines: decodedLines,
    );
  }

  static DateTime? _parseTimestamp(dynamic value) {
    if (value == null) return null;
    if (value is num) {
      final seconds = value.toInt();
      if (seconds <= 0) return null;
      return DateTime.fromMillisecondsSinceEpoch(seconds * 1000, isUtc: true);
    }
    final text = value.toString().trim();
    final asInt = int.tryParse(text);
    if (asInt != null && asInt > 0) {
      return DateTime.fromMillisecondsSinceEpoch(asInt * 1000, isUtc: true);
    }
    return DateTime.tryParse(text);
  }
}

class RoadConditionsService {
  static const String _alberta511ApiKey = String.fromEnvironment(
    'ALBERTA_511_API_KEY',
  );
  static const String _winterRoadsProxyUrl = String.fromEnvironment(
    'ALBERTA_511_WINTER_ROADS_PROXY_URL',
  );

  static bool get isConfigured =>
      _alberta511ApiKey.trim().isNotEmpty ||
      _winterRoadsProxyUrl.trim().isNotEmpty;

  Future<List<RoadConditionSegment>> fetchRoadConditions() async {
    if (!isConfigured) {
      return const [];
    }

    final trimmedProxy = _winterRoadsProxyUrl.trim();
    final trimmedKey = _alberta511ApiKey.trim();

    final Uri uri;
    if (trimmedProxy.isNotEmpty) {
      uri = Uri.parse(trimmedProxy);
    } else {
      uri = Uri.https('511.alberta.ca', '/api/v2/get/winterroads', {
        'key': trimmedKey,
        'format': 'json',
      });
    }

    try {
      final response = await http.get(uri).timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) {
        return const [];
      }

      final decoded = jsonDecode(response.body);
      if (decoded is! List) {
        return const [];
      }

      return decoded
          .whereType<Map<String, dynamic>>()
          .map(RoadConditionSegment.from511Json)
          .where((segment) => segment.polylines.isNotEmpty)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  /// Decodes a Google Encoded Polyline string into a list of [LatLng] points.
  static List<LatLng> decodePolyline(String encoded) {
    final points = <LatLng>[];
    var index = 0;
    var lat = 0;
    var lng = 0;

    while (index < encoded.length) {
      var shift = 0;
      var result = 0;
      int byte;
      do {
        if (index >= encoded.length) return points;
        byte = encoded.codeUnitAt(index++) - 63;
        result |= (byte & 0x1F) << shift;
        shift += 5;
      } while (byte >= 0x20);
      final deltaLat = (result & 1) != 0 ? -(result ~/ 2) - 1 : (result ~/ 2);
      lat += deltaLat;

      shift = 0;
      result = 0;
      do {
        if (index >= encoded.length) return points;
        byte = encoded.codeUnitAt(index++) - 63;
        result |= (byte & 0x1F) << shift;
        shift += 5;
      } while (byte >= 0x20);
      final deltaLng = (result & 1) != 0 ? -(result ~/ 2) - 1 : (result ~/ 2);
      lng += deltaLng;

      final latDeg = lat / 1e5;
      final lngDeg = lng / 1e5;
      if (latDeg.isFinite &&
          lngDeg.isFinite &&
          latDeg >= -90.0 &&
          latDeg <= 90.0 &&
          lngDeg >= -180.0 &&
          lngDeg <= 180.0) {
        points.add(LatLng(latDeg, lngDeg));
      } else {
        return const [];
      }
    }

    return points;
  }
}
