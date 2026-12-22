import 'dart:convert';

import 'package:http/http.dart' as http;

class TrafficIncident {
  final String incidentInfo;
  final String description;
  final String quadrant;
  final DateTime? startDateTime;
  final DateTime? modifiedDateTime;
  final double? latitude;
  final double? longitude;
  final String source;

  const TrafficIncident({
    required this.incidentInfo,
    required this.description,
    required this.quadrant,
    required this.startDateTime,
    required this.modifiedDateTime,
    required this.latitude,
    required this.longitude,
    this.source = 'City of Calgary',
  });

  factory TrafficIncident.fromJson(Map<String, dynamic> json) {
    return TrafficIncident(
      incidentInfo: (json['incident_info'] as String? ?? '').trim(),
      description: (json['description'] as String? ?? '').trim(),
      quadrant: (json['quadrant'] as String? ?? '').trim(),
      startDateTime: DateTime.tryParse(json['start_dt_utc'] as String? ?? ''),
      modifiedDateTime: DateTime.tryParse(
        json['modified_dt_utc'] as String? ?? '',
      ),
      latitude: double.tryParse(json['latitude']?.toString() ?? ''),
      longitude: double.tryParse(json['longitude']?.toString() ?? ''),
      source: 'City of Calgary',
    );
  }

  /// Parses an event object from the 511 Alberta `/api/v2/get/event` endpoint.
  factory TrafficIncident.from511AlbertaJson(Map<String, dynamic> json) {
    final roadway = (json['RoadwayName'] as String? ?? '').trim();
    final direction = (json['DirectionOfTravel'] as String? ?? '').trim();
    final eventType = (json['EventType'] as String? ?? '').trim();
    final rawDesc = (json['Description'] as String? ?? '').trim();
    final lanes = (json['LanesAffected'] as String? ?? '').trim();

    final titleParts = <String>[
      if (direction.isNotEmpty && direction.toLowerCase() != 'none') direction,
      if (roadway.isNotEmpty) roadway,
    ];
    final title = titleParts.isNotEmpty
        ? titleParts.join(' ')
        : (eventType.isNotEmpty ? eventType : 'Highway traffic incident');

    final descParts = <String>[
      if (rawDesc.isNotEmpty) rawDesc,
      if (lanes.isNotEmpty &&
          !rawDesc.toLowerCase().contains(lanes.toLowerCase()))
        lanes,
    ];

    final lat = double.tryParse(json['Latitude']?.toString() ?? '');
    final lon = double.tryParse(json['Longitude']?.toString() ?? '');

    return TrafficIncident(
      incidentInfo: title,
      description: descParts.join(' · '),
      quadrant: _inferCalgaryQuadrant(lat, lon),
      startDateTime: _parseUnixOrIso(json['StartDate'] ?? json['Reported']),
      modifiedDateTime: _parseUnixOrIso(
        json['LastUpdated'] ?? json['Reported'] ?? json['StartDate'],
      ),
      latitude: lat,
      longitude: lon,
      source: '511 Alberta',
    );
  }

  static DateTime? _parseUnixOrIso(dynamic value) {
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

  static String _inferCalgaryQuadrant(double? lat, double? lon) {
    if (lat == null || lon == null) return '';
    final ns = lat >= 51.0486 ? 'N' : 'S';
    final ew = lon >= -114.0625 ? 'E' : 'W';
    return '$ns$ew';
  }
}

class TrafficService {
  static final _calgaryEndpoint = Uri.https(
    'data.calgary.ca',
    '/resource/4jah-h97u.json',
    {r'$limit': '50', r'$order': 'modified_dt_utc DESC'},
  );

  // Optional 511 Alberta API configuration supplied via --dart-define:
  //   --dart-define=ALBERTA_511_API_KEY=<your-key>
  //   --dart-define=ALBERTA_511_PROXY_URL=<optional-cors-proxy-url>
  static const String _alberta511ApiKey = String.fromEnvironment(
    'ALBERTA_511_API_KEY',
  );
  static const String _alberta511ProxyUrl = String.fromEnvironment(
    'ALBERTA_511_PROXY_URL',
  );

  // Calgary metro bounding box (covers Deerfoot Trail, Stoney Trail, Hwy 1/2).
  static const double _calgaryMinLat = 50.80;
  static const double _calgaryMaxLat = 51.28;
  static const double _calgaryMinLon = -114.40;
  static const double _calgaryMaxLon = -113.80;

  static bool get is511AlbertaConfigured =>
      _alberta511ApiKey.trim().isNotEmpty ||
      _alberta511ProxyUrl.trim().isNotEmpty;

  Future<List<TrafficIncident>> fetchCurrentIncidents() async {
    final calgaryFuture = _fetchCityOfCalgaryIncidents();
    final alberta511Future = is511AlbertaConfigured
        ? _fetch511AlbertaIncidents()
        : Future<List<TrafficIncident>>.value(const []);

    List<TrafficIncident> calgaryIncidents = const [];
    Object? calgaryError;

    try {
      calgaryIncidents = await calgaryFuture;
    } catch (error) {
      calgaryError = error;
    }

    List<TrafficIncident> albertaIncidents = const [];
    try {
      albertaIncidents = await alberta511Future;
    } catch (_) {
      // 511 Alberta is additive; never block City of Calgary results if it fails.
    }

    if (calgaryError != null && albertaIncidents.isEmpty) {
      throw calgaryError;
    }

    final merged = <TrafficIncident>[...calgaryIncidents, ...albertaIncidents];

    merged.sort((a, b) {
      final timeA =
          a.modifiedDateTime ??
          a.startDateTime ??
          DateTime.fromMillisecondsSinceEpoch(0);
      final timeB =
          b.modifiedDateTime ??
          b.startDateTime ??
          DateTime.fromMillisecondsSinceEpoch(0);
      return timeB.compareTo(timeA);
    });

    return merged;
  }

  Future<List<TrafficIncident>> _fetchCityOfCalgaryIncidents() async {
    http.Response response = await http
        .get(_calgaryEndpoint)
        .timeout(const Duration(seconds: 12));

    // Socrata occasionally returns a transient 503; retry once briefly.
    if (response.statusCode == 503) {
      await Future<void>.delayed(const Duration(milliseconds: 800));
      response = await http
          .get(_calgaryEndpoint)
          .timeout(const Duration(seconds: 12));
    }

    if (response.statusCode != 200) {
      throw Exception(
        'Could not load Calgary traffic incidents '
        '(HTTP ${response.statusCode}).',
      );
    }

    final decoded = jsonDecode(response.body);

    if (decoded is! List) {
      throw const FormatException('Unexpected traffic data format.');
    }

    return decoded
        .whereType<Map<String, dynamic>>()
        .map(TrafficIncident.fromJson)
        .toList();
  }

  Future<List<TrafficIncident>> _fetch511AlbertaIncidents() async {
    final trimmedProxy = _alberta511ProxyUrl.trim();
    final trimmedKey = _alberta511ApiKey.trim();
    final Uri uri;
    if (trimmedProxy.isNotEmpty) {
      uri = Uri.parse(trimmedProxy);
    } else {
      uri = Uri.https('511.alberta.ca', '/api/v2/get/event', {
        'key': trimmedKey,
        'format': 'json',
      });
    }

    final response = await http.get(uri).timeout(const Duration(seconds: 12));
    if (response.statusCode != 200) {
      return const [];
    }

    final decoded = jsonDecode(response.body);
    if (decoded is! List) {
      return const [];
    }

    return decoded
        .whereType<Map<String, dynamic>>()
        .where(_isCalgaryArea511Incident)
        .map(TrafficIncident.from511AlbertaJson)
        .toList();
  }

  static bool _isCalgaryArea511Incident(Map<String, dynamic> json) {
    final eventType = (json['EventType'] as String? ?? '').toLowerCase();
    // Skip planned roadwork/construction since ConstructionService handles detours.
    if (eventType.contains('construction') || eventType.contains('roadwork')) {
      return false;
    }

    final lat = double.tryParse(json['Latitude']?.toString() ?? '');
    final lon = double.tryParse(json['Longitude']?.toString() ?? '');
    if (lat == null || lon == null) return false;

    return lat >= _calgaryMinLat &&
        lat <= _calgaryMaxLat &&
        lon >= _calgaryMinLon &&
        lon <= _calgaryMaxLon;
  }
}
