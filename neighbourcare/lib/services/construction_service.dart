import 'dart:convert';

import 'package:http/http.dart' as http;

class ConstructionDetour {
  final String title;
  final String description;
  final DateTime? startDateTime;
  final DateTime? endDateTime;
  final double? latitude;
  final double? longitude;

  const ConstructionDetour({
    required this.title,
    required this.description,
    this.startDateTime,
    this.endDateTime,
    this.latitude,
    this.longitude,
  });

  factory ConstructionDetour.fromJson(Map<String, dynamic> json) {
    String text(List<String> keys) {
      for (final key in keys) {
        final value = json[key];
        if (value is String && value.trim().isNotEmpty) {
          return value.trim();
        }
      }
      return '';
    }

    double? latitude = double.tryParse(json['latitude']?.toString() ?? '');
    double? longitude = double.tryParse(json['longitude']?.toString() ?? '');

    if (latitude == null || longitude == null) {
      final pair = _findCoordinates(json);

      if (pair != null) {
        longitude = pair[0];
        latitude = pair[1];
      }
    }

    return ConstructionDetour(
      title: text(['construction_info', 'info', 'title']),
      description: text(['description']),
      startDateTime:
          DateTime.tryParse(text(['start_dt_utc', 'start_dt'])),
      endDateTime: DateTime.tryParse(text(['end_dt_utc', 'end_dt'])),
      latitude: latitude,
      longitude: longitude,
    );
  }

  static final RegExp _wktStart = RegExp(
    r'^\s*(MULTI)?(POINT|LINESTRING|POLYGON)',
    caseSensitive: false,
  );

  static final RegExp _numberPair = RegExp(r'(-?\d+\.\d+)\s+(-?\d+\.\d+)');

  static List<double>? _findCoordinates(dynamic value) {
    if (value is Map) {
      final coordinates = value['coordinates'];

      if (coordinates != null) {
        final pair = _firstPair(coordinates);
        if (pair != null) return pair;
      }

      for (final child in value.values) {
        final pair = _findCoordinates(child);
        if (pair != null) return pair;
      }
    } else if (value is String && _wktStart.hasMatch(value)) {
      final match = _numberPair.firstMatch(value);

      if (match != null) {
        final longitude = double.tryParse(match.group(1)!);
        final latitude = double.tryParse(match.group(2)!);

        if (longitude != null && latitude != null) {
          return [longitude, latitude];
        }
      }
    }

    return null;
  }

  static List<double>? _firstPair(dynamic coordinates) {
    if (coordinates is List && coordinates.isNotEmpty) {
      if (coordinates.length >= 2 &&
          coordinates[0] is num &&
          coordinates[1] is num) {
        return [
          (coordinates[0] as num).toDouble(),
          (coordinates[1] as num).toDouble(),
        ];
      }

      return _firstPair(coordinates.first);
    }

    return null;
  }
}

class ConstructionService {
  static final Uri _endpoint = Uri.https(
    'data.calgary.ca',
    '/resource/w8zq-79bq.json',
    {r'$limit': '500'},
  );

  Future<List<ConstructionDetour>> fetchDetours() async {
    final response = await http.get(_endpoint);

    if (response.statusCode != 200) {
      throw Exception(
        'Could not load Calgary construction detours '
        '(HTTP ${response.statusCode}).',
      );
    }

    final decoded = jsonDecode(response.body);

    if (decoded is! List) {
      throw const FormatException('Unexpected construction data format.');
    }

    final now = DateTime.now();

    return decoded
        .whereType<Map<String, dynamic>>()
        .map(ConstructionDetour.fromJson)
        .where((detour) => detour.title.isNotEmpty || detour.description.isNotEmpty)
        .where(
          (detour) =>
              detour.endDateTime == null || !detour.endDateTime!.isBefore(now),
        )
        .toList();
  }
}