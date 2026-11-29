import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';

class CommunityLocation {
  final String code;
  final String name;
  final String sector;
  final double latitude;
  final double longitude;

  const CommunityLocation({
    required this.code,
    required this.name,
    required this.sector,
    required this.latitude,
    required this.longitude,
  });

  LatLng get center => LatLng(latitude, longitude);
}

double distanceKm(double lat1, double lng1, double lat2, double lng2) {
  return const Distance().as(
    LengthUnit.Kilometer,
    LatLng(lat1, lng1),
    LatLng(lat2, lng2),
  );
}

String _titleCase(String value) {
  return value
      .toLowerCase()
      .split(' ')
      .map((w) => w.isEmpty ? w : '${w[0].toUpperCase()}${w.substring(1)}')
      .join(' ');
}

class CommunityService {
  static final Uri _endpoint = Uri.https(
    'data.calgary.ca',
    '/resource/j9ps-fyst.json',
    {r'$limit': '1000'},
  );

  Future<List<CommunityLocation>> fetchCommunities() async {
    final response = await http.get(_endpoint);

    if (response.statusCode != 200) {
      throw Exception('Could not load communities (HTTP ${response.statusCode}).');
    }

    final decoded = jsonDecode(response.body);
    if (decoded is! List) {
      throw const FormatException('Unexpected community data format.');
    }

    final communities = <CommunityLocation>[];

    for (final row in decoded.whereType<Map<String, dynamic>>()) {
      if ((row['class'] as String? ?? '') != 'Residential') continue;

      final lat = double.tryParse(row['latitude']?.toString() ?? '');
      final lng = double.tryParse(row['longitude']?.toString() ?? '');
      final name = (row['name'] as String? ?? '').trim();
      final code = (row['comm_code'] as String? ?? '').trim();

      if (lat == null || lng == null || name.isEmpty || code.isEmpty) continue;

      communities.add(
        CommunityLocation(
          code: code,
          name: _titleCase(name),
          sector: _titleCase(row['sector'] as String? ?? ''),
          latitude: lat,
          longitude: lng,
        ),
      );
    }

    communities.sort((a, b) => a.name.compareTo(b.name));
    return communities;
  }
}

class CommunityPreference {
  static const _key = 'selected_community_code';

  static Future<String?> load() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_key);
  }

  static Future<void> save(String code) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, code);
  }
}