import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:xml/xml.dart' as xml;

class WeatherInfo {
  final String temp;
  final String humidity;
  final String wind;
  final String condition;
  final String visibility;
  final String pressure;
  final String station;
  final String observedAt;
  final List<Map<String, String>> warnings;
  final List<Map<String, String>> hourly;
  final List<MapEntry<String, Map<String, dynamic>>> multiDayGrouped;

  WeatherInfo({
    required this.temp,
    required this.humidity,
    required this.wind,
    required this.condition,
    required this.visibility,
    required this.pressure,
    required this.station,
    this.observedAt = '',
    required this.warnings,
    required this.hourly,
    required this.multiDayGrouped,
  });

  String get temperature => temp;

  factory WeatherInfo.empty() {
    return WeatherInfo(
      temp: 'N/A',
      humidity: 'N/A',
      wind: 'N/A',
      condition: 'Unavailable',
      visibility: 'N/A',
      pressure: 'N/A',
      station: 'Calgary Int\'l Airport',
      warnings: [],
      hourly: [],
      multiDayGrouped: [],
    );
  }

  factory WeatherInfo.fromMap(Map<String, dynamic> map) {
    return WeatherInfo(
      temp: map['temp'] ?? 'N/A',
      humidity: map['humidity'] ?? 'N/A',
      wind: map['wind'] ?? 'N/A',
      condition: map['condition'] ?? 'Cloudy',
      visibility: map['visibility'] ?? 'N/A',
      pressure: map['pressure'] ?? 'N/A',
      station: map['station'] ?? 'Calgary Int\'l Airport',
      observedAt: (map['observedAt'] ?? '').toString(),
      warnings: List<Map<String, String>>.from(
        (map['warnings'] as List<dynamic>? ?? []).map(
          (e) => Map<String, String>.from(e as Map),
        ),
      ),
      hourly: List<Map<String, String>>.from(
        (map['hourly'] as List<dynamic>? ?? []).map(
          (e) => Map<String, String>.from(e as Map),
        ),
      ),
      multiDayGrouped: map['multiDayGrouped'] is List
          ? List<MapEntry<String, Map<String, dynamic>>>.from(
              (map['multiDayGrouped'] as List).map((e) {
                if (e is MapEntry<String, Map<String, dynamic>>) return e;
                if (e is MapEntry) {
                  return MapEntry(
                    e.key.toString(),
                    Map<String, dynamic>.from(e.value as Map),
                  );
                }
                throw ArgumentError('Invalid multiDayGrouped element');
              }),
            )
          : [],
    );
  }
}

class WeatherService {
  static IconData getWeatherIcon(
    String conditionText, {
    int? windSpeedKmh,
    String iconCode = '',
  }) {
    final text = conditionText.toLowerCase();
    final code = iconCode.trim();
    if (text.contains('thunder') || text.contains('storm')) {
      return Icons.thunderstorm;
    } else if (text.contains('snow') ||
        text.contains('flurr') ||
        text.contains('blizzard') ||
        text.contains('neige') ||
        text.contains('poudrerie')) {
      return Icons.ac_unit;
    } else if (text.contains('rain') ||
        text.contains('shower') ||
        text.contains('drizzle')) {
      return Icons.water_drop;
    } else if (text.contains('wind') ||
        text.contains('breezy') ||
        text.contains('blustery') ||
        text.contains('vent') ||
        (windSpeedKmh != null && windSpeedKmh >= 35)) {
      return Icons.air;
    } else if (text.contains('fog') ||
        text.contains('mist') ||
        text.contains('haze')) {
      return Icons.cloud_queue;
    } else if (code == '30' || (code == '31' && text.contains('clear'))) {
      return Icons.nights_stay;
    } else if (text.contains('sunny') || text.contains('clear')) {
      return Icons.wb_sunny;
    } else if (text.contains('mix') ||
        text.contains('partly') ||
        text.contains('variable')) {
      return Icons.wb_cloudy;
    } else if (text.contains('cloud') || text.contains('overcast')) {
      return Icons.cloud;
    }
    return Icons.wb_cloudy;
  }

  /// Classifies snow intensity from Environment Canada's condition text and
  /// icon code. Returns `'heavy'`, `'moderate'`, `'light'`, or `''` (no snow).
  static String getSnowIntensity(String conditionText, {String iconCode = ''}) {
    final text = conditionText.toLowerCase();
    final code = iconCode.trim();

    final isSnow =
        text.contains('snow') ||
        text.contains('flurr') ||
        text.contains('blizzard') ||
        text.contains('neige') ||
        text.contains('poudrerie') ||
        const {'08', '15', '16', '17', '18', '38', '40'}.contains(code);

    if (!isSnow) {
      return '';
    }

    if (text.contains('heavy') ||
        text.contains('blizzard') ||
        text.contains('blowing snow') ||
        text.contains('squall') ||
        text.contains('forte') ||
        text.contains('fort') ||
        text.contains('poudrerie') ||
        code == '18' ||
        code == '40') {
      return 'heavy';
    }

    if (text.contains('light') ||
        text.contains('flurr') ||
        text.contains('chance') ||
        text.contains('scattered') ||
        text.contains('isolated') ||
        text.contains('faible') ||
        text.contains('quelques') ||
        text.contains('averses de neige') ||
        code == '16' ||
        code == '08' ||
        code == '38') {
      return 'light';
    }

    return 'moderate';
  }

  // Accepts language parameter to request correct feed version
  Future<WeatherInfo> fetchCurrentWeather({String lang = 'en'}) async {
    final rawData = await fetchEnvironmentCanadaRSS(lang: lang);
    return WeatherInfo.fromMap(rawData);
  }

  static Future<Map<String, dynamic>> fetchEnvironmentCanadaRSS({
    String lang = 'en',
  }) async {
    final url = Uri.parse(
      'https://nbcare-weather-proxy.kcching888.workers.dev/?lang=$lang',
    );

    final response = await http.get(url).timeout(const Duration(seconds: 10));

    if (response.statusCode == 200) {
      final document = xml.XmlDocument.parse(response.body);

      // 0. Warnings & Watches Parse
      final List<Map<String, String>> warningsList = [];
      final warningsNode = document.findAllElements('warnings').firstOrNull;
      if (warningsNode != null) {
        for (final event in warningsNode.findAllElements('event')) {
          final title =
              event.getAttribute('description') ??
              event.findElements('title').firstOrNull?.innerText.trim() ??
              'Weather Alert';
          final urlStr = event.getAttribute('url') ?? '';
          final type = (event.getAttribute('type') ?? '').trim();
          final colourLevel = (event.getAttribute('alertColourLevel') ?? '')
              .trim();
          final expiryRaw = (event.getAttribute('expiryTime') ?? '').trim();
          final expiryUtc = _parseEcTime(expiryRaw);

          DateTime? issueUtc;
          String issueSummary = '';
          for (final dt in event.findElements('dateTime')) {
            final name = dt.getAttribute('name') ?? '';
            if (name != 'eventIssue') continue;
            final zone = (dt.getAttribute('zone') ?? '').toUpperCase();
            final tsRaw =
                dt.findElements('timeStamp').firstOrNull?.innerText.trim() ??
                '';
            final summary =
                dt.findElements('textSummary').firstOrNull?.innerText.trim() ??
                '';
            if (zone == 'UTC') {
              issueUtc = _parseEcTime(tsRaw);
            } else if (summary.isNotEmpty) {
              issueSummary = summary;
            }
          }

          if (title.isNotEmpty &&
              !title.toLowerCase().contains('no watches') &&
              !title.toLowerCase().contains('aucun avertissement')) {
            warningsList.add({
              'title': title,
              'url': urlStr,
              'type': type,
              'colourLevel': colourLevel,
              'issueUtc': issueUtc?.toIso8601String() ?? '',
              'issueSummary': issueSummary,
              'expiryUtc': expiryUtc?.toIso8601String() ?? '',
            });
          }
        }
      }

      // Enrich warnings with full official text from Environment Canada's
      // open GeoMet weather-alerts API (CORS-enabled, no key required).
      if (warningsList.isNotEmpty) {
        final alertDetails = await _fetchGeoMetAlertTexts(lang: lang);
        for (final warning in warningsList) {
          final titleLower = (warning['title'] ?? '').toLowerCase();
          final typeLower = (warning['type'] ?? '').toLowerCase();
          String matchedText = '';

          for (final entry in alertDetails) {
            final nameLower = (entry['name'] ?? '').toLowerCase();
            final entryTypeLower = (entry['type'] ?? '').toLowerCase();
            if ((nameLower.isNotEmpty && titleLower.contains(nameLower)) ||
                (entryTypeLower.isNotEmpty && entryTypeLower == typeLower)) {
              matchedText = entry['text'] ?? '';
              if (matchedText.isNotEmpty) break;
            }
          }

          if (matchedText.isEmpty && alertDetails.isNotEmpty) {
            matchedText = alertDetails.first['text'] ?? '';
          }

          if (matchedText.isNotEmpty) {
            warning['details'] = matchedText;
          }
        }
      }

      // 1. Current Conditions
      final current = document.findAllElements('currentConditions').firstOrNull;
      final temp =
          current?.findElements('temperature').firstOrNull?.innerText.trim() ??
          'N/A';
      final humidity =
          current
              ?.findElements('relativeHumidity')
              .firstOrNull
              ?.innerText
              .trim() ??
          'N/A';
      final condition =
          current?.findElements('condition').firstOrNull?.innerText.trim() ??
          'Cloudy';
      final visibility =
          current?.findElements('visibility').firstOrNull?.innerText.trim() ??
          'N/A';

      String observedAt = '';
      if (current != null) {
        for (final dt in current.findElements('dateTime')) {
          if (dt.getAttribute('name') != 'observation') continue;
          final zone = (dt.getAttribute('zone') ?? '').toUpperCase();
          if (zone == 'UTC') continue;
          final summary =
              dt.findElements('textSummary').firstOrNull?.innerText.trim() ??
              '';
          if (summary.isNotEmpty) {
            observedAt = summary;
            break;
          }
        }
      }

      final pressureNode = current?.findElements('pressure').firstOrNull;
      final pressureVal = pressureNode?.innerText.trim() ?? 'N/A';
      final pressureTendency = pressureNode?.getAttribute('tendency') ?? '';
      final pressureFormatted = pressureVal != 'N/A'
          ? '$pressureVal kPa${pressureTendency.isNotEmpty ? " ($pressureTendency)" : ""}'
          : 'N/A';

      final windNode = current?.findElements('wind').firstOrNull;
      final windSpeed =
          windNode?.findElements('speed').firstOrNull?.innerText.trim() ??
          'N/A';
      final windDir =
          windNode?.findElements('direction').firstOrNull?.innerText.trim() ??
          '';
      final windFormatted = windSpeed != 'N/A'
          ? (windDir.isNotEmpty
                ? '$windDir $windSpeed km/h'
                : '$windSpeed km/h')
          : 'N/A';

      // 2. Hourly Forecast
      // Times arrive in UTC (for example "202611300400"). Convert to local
      // time, drop hours that have already passed, and keep all upcoming hours.
      final List<Map<String, String>> hourlyList = [];
      final hourlyGroup = document
          .findAllElements('hourlyForecastGroup')
          .firstOrNull;

      if (hourlyGroup != null) {
        final now = DateTime.now();
        final currentHourStart = DateTime(
          now.year,
          now.month,
          now.day,
          now.hour,
        );

        for (var h in hourlyGroup.findElements('hourlyForecast')) {
          final rawTime = h.getAttribute('dateTimeUTC') ?? '';
          final parsedUtc = _parseEcTime(rawTime);

          if (parsedUtc == null) continue;

          final localTime = parsedUtc.toLocal();

          if (localTime.isBefore(currentHourStart)) continue;

          final conditionText =
              h.findElements('condition').firstOrNull?.innerText.trim() ?? '';
          final iconCode =
              h.findElements('iconCode').firstOrNull?.innerText.trim() ?? '';
          final tempVal =
              h.findElements('temperature').firstOrNull?.innerText.trim() ?? '';
          final popVal =
              h.findElements('lop').firstOrNull?.innerText.trim() ?? '';
          final windChillVal =
              h.findElements('windChill').firstOrNull?.innerText.trim() ?? '';
          final humidexVal =
              h.findElements('humidex').firstOrNull?.innerText.trim() ?? '';
          final feelsLikeVal = windChillVal.isNotEmpty
              ? windChillVal
              : humidexVal;
          final hWindNode = h.findElements('wind').firstOrNull;
          final hWindSpeed =
              hWindNode?.findElements('speed').firstOrNull?.innerText.trim() ??
              '';
          final hWindDir =
              hWindNode
                  ?.findElements('direction')
                  .firstOrNull
                  ?.innerText
                  .trim() ??
              '';
          final snowIntensity = getSnowIntensity(
            conditionText,
            iconCode: iconCode,
          );

          final isCurrentHour =
              localTime.year == now.year &&
              localTime.month == now.month &&
              localTime.day == now.day &&
              localTime.hour == now.hour;

          hourlyList.add({
            'time': isCurrentHour ? 'Now' : _hourLabel(localTime),
            'day': _dayLabel(localTime),
            'hour24': localTime.hour.toString(),
            'utc': parsedUtc.toIso8601String(),
            'condition': conditionText,
            'iconCode': iconCode,
            'temp': tempVal.isNotEmpty ? '$tempVal°C' : '',
            'feelsLike': feelsLikeVal.isNotEmpty ? '$feelsLikeVal°C' : '',
            'windSpeed': hWindSpeed,
            'windDir': hWindDir,
            'pop': popVal.isNotEmpty && popVal != '0' ? '$popVal%' : '',
            'snowIntensity': snowIntensity,
          });
        }
      }

      // 3. Multi-Day Forecast Parsing & Grouping by Day
      final forecastGroup = document
          .findAllElements('forecastGroup')
          .firstOrNull;
      final Map<String, Map<String, dynamic>> groupedDays = {};

      if (forecastGroup != null) {
        final forecasts = forecastGroup.findElements('forecast');
        for (var f in forecasts) {
          final period =
              f
                  .findElements('period')
                  .firstOrNull
                  ?.getAttribute('textForecastName') ??
              '';
          final summary =
              f.findElements('textSummary').firstOrNull?.innerText.trim() ?? '';
          final tempNode = f
              .findElements('temperatures')
              .firstOrNull
              ?.findElements('temperature')
              .firstOrNull;
          final targetTemp = tempNode?.innerText.trim() ?? '';
          final tempClass = tempNode?.getAttribute('class') ?? '';
          final cloudSummary =
              f.findElements('cloudSummary').firstOrNull?.innerText.trim() ??
              summary;

          if (period.isNotEmpty) {
            final lowerPeriod = period.toLowerCase();
            final isNight =
                lowerPeriod.contains('night') || lowerPeriod.contains('nuit');

            final normalizedPeriod = lowerPeriod == 'tonight'
                ? 'Today'
                : period;

            final dayKey = normalizedPeriod
                .replaceAll(
                  RegExp(r'\b(night|nuit)\b', caseSensitive: false),
                  '',
                )
                .trim();

            groupedDays.putIfAbsent(dayKey, () => {'day': null, 'night': null});

            final periodData = {
              'summary': summary,
              'condition': cloudSummary,
              'temp': targetTemp.isNotEmpty ? '$targetTemp°C' : '',
              'tempClass': tempClass,
            };

            if (isNight) {
              groupedDays[dayKey]!['night'] = periodData;
            } else {
              groupedDays[dayKey]!['day'] = periodData;
            }
          }
        }
      }

      return {
        'temp': temp,
        'humidity': humidity,
        'wind': windFormatted,
        'condition': condition,
        'visibility': visibility != 'N/A' ? '$visibility km' : 'N/A',
        'pressure': pressureFormatted,
        'station': 'Calgary Int\'l Airport',
        'observedAt': observedAt,
        'warnings': warningsList,
        'hourly': hourlyList,
        'multiDayGrouped': groupedDays.entries.toList(),
      };
    }

    throw Exception(
      'Environment Canada feed returned status ${response.statusCode}',
    );
  }

  static Future<List<Map<String, String>>> _fetchGeoMetAlertTexts({
    String lang = 'en',
  }) async {
    final uri = Uri.https(
      'api.weather.gc.ca',
      '/collections/weather-alerts/items',
      {'f': 'json', 'limit': '10', 'bbox': '-114.3,50.85,-113.85,51.22'},
    );

    try {
      final response = await http.get(uri).timeout(const Duration(seconds: 6));
      if (response.statusCode != 200) return const [];

      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) return const [];

      final features = decoded['features'];
      if (features is! List) return const [];

      final isFrench = lang.toLowerCase().startsWith('fr');
      final seenTexts = <String>{};
      final results = <Map<String, String>>[];

      for (final feature in features) {
        if (feature is! Map<String, dynamic>) continue;
        final props = feature['properties'];
        if (props is! Map<String, dynamic>) continue;

        final text =
            (isFrench
                    ? (props['alert_text_fr'] ?? props['alert_text_en'])
                    : (props['alert_text_en'] ?? props['alert_text_fr']))
                .toString()
                .trim();

        if (text.isEmpty || !seenTexts.add(text)) continue;

        final name =
            (isFrench
                    ? (props['alert_name_fr'] ?? props['alert_name_en'])
                    : (props['alert_name_en'] ?? props['alert_name_fr']))
                .toString()
                .trim();
        final type = (props['alert_type'] ?? '').toString().trim();

        results.add({'name': name, 'type': type, 'text': text});
      }

      return results;
    } catch (_) {
      return const [];
    }
  }

  // Reads Environment Canada UTC timestamps in any of these shapes:
  // "202611300400", "20261130040000", "2026-11-30T04:00:00Z".
  static DateTime? _parseEcTime(String value) {
    final digits = value.replaceAll(RegExp(r'[^0-9]'), '');

    if (digits.length >= 12) {
      final year = int.tryParse(digits.substring(0, 4));
      final month = int.tryParse(digits.substring(4, 6));
      final day = int.tryParse(digits.substring(6, 8));
      final hour = int.tryParse(digits.substring(8, 10));
      final minute = int.tryParse(digits.substring(10, 12));
      final second = digits.length >= 14
          ? int.tryParse(digits.substring(12, 14))
          : 0;

      if (year != null &&
          month != null &&
          day != null &&
          hour != null &&
          minute != null &&
          second != null) {
        return DateTime.utc(year, month, day, hour, minute, second);
      }
    }

    return DateTime.tryParse(value.trim())?.toUtc();
  }

  static String _hourLabel(DateTime localTime) {
    final hour12 = localTime.hour % 12 == 0 ? 12 : localTime.hour % 12;
    final period = localTime.hour >= 12 ? 'PM' : 'AM';
    return '$hour12 $period';
  }

  static String _dayLabel(DateTime localTime) {
    const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return days[localTime.weekday - 1];
  }
}
