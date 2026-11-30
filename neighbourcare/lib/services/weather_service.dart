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
  static IconData getWeatherIcon(String conditionText) {
    final text = conditionText.toLowerCase();
    if (text.contains('thunder') || text.contains('storm')) {
      return Icons.thunderstorm;
    } else if (text.contains('snow') ||
        text.contains('flurry') ||
        text.contains('blizzard')) {
      return Icons.ac_unit;
    } else if (text.contains('rain') ||
        text.contains('shower') ||
        text.contains('drizzle')) {
      return Icons.water_drop;
    } else if (text.contains('fog') ||
        text.contains('mist') ||
        text.contains('haze')) {
      return Icons.cloud_queue;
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

  // Converts an Environment Canada UTC stamp (e.g. 202611300300 or
  // 20261130T030000Z) into a local 12-hour label such as "8 PM".
  static String formatUtcStampToLocal(String stamp) {
    final digits = stamp.replaceAll(RegExp(r'[^0-9]'), '');

    if (digits.length < 10) {
      return stamp;
    }

    final year = int.tryParse(digits.substring(0, 4));
    final month = int.tryParse(digits.substring(4, 6));
    final day = int.tryParse(digits.substring(6, 8));
    final hour = int.tryParse(digits.substring(8, 10));
    final minute =
        digits.length >= 12 ? int.tryParse(digits.substring(10, 12)) ?? 0 : 0;

    if (year == null || month == null || day == null || hour == null) {
      return stamp;
    }

    final local = DateTime.utc(year, month, day, hour, minute).toLocal();
    final hour12 = local.hour % 12 == 0 ? 12 : local.hour % 12;
    final period = local.hour >= 12 ? 'PM' : 'AM';

    return local.minute == 0
        ? '$hour12 $period'
        : '$hour12:${local.minute.toString().padLeft(2, '0')} $period';
  }

  // Accepts language parameter to request correct feed version
  Future<WeatherInfo> fetchCurrentWeather({String lang = 'en'}) async {
    final rawData = await fetchEnvironmentCanadaRSS(lang: lang);
    return WeatherInfo.fromMap(rawData);
  }

  static Future<Map<String, dynamic>> fetchEnvironmentCanadaRSS(
      {String lang = 'en'}) async {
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
        for (var event in warningsNode.findAllElements('event')) {
          final title = event.getAttribute('description') ??
              event.findElements('title').firstOrNull?.innerText.trim() ??
              'Weather Alert';
          final urlStr = event.getAttribute('url') ?? '';
          if (title.isNotEmpty &&
              !title.toLowerCase().contains('no watches') &&
              !title.toLowerCase().contains('aucun avertissement')) {
            warningsList.add({
              'title': title,
              'url': urlStr,
            });
          }
        }
      }

      // 1. Current Conditions
      final current =
          document.findAllElements('currentConditions').firstOrNull;
      final temp =
          current?.findElements('temperature').firstOrNull?.innerText.trim() ??
              'N/A';
      final humidity = current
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
          ? (windDir.isNotEmpty ? '$windDir $windSpeed km/h' : '$windSpeed km/h')
          : 'N/A';

      // 2. Hourly Forecast (24 Hours) - converted from UTC to local time
      final List<Map<String, String>> hourlyList = [];
      final hourlyGroup =
          document.findAllElements('hourlyForecastGroup').firstOrNull;
      if (hourlyGroup != null) {
        for (var h in hourlyGroup.findElements('hourlyForecast')) {
          final time = h.getAttribute('dateTimeUTC') ?? '';
          final conditionText =
              h.findElements('condition').firstOrNull?.innerText.trim() ?? '';
          final tempVal =
              h.findElements('temperature').firstOrNull?.innerText.trim() ??
                  '';
          final popVal = h.findElements('lop').firstOrNull?.innerText.trim() ?? '';

          hourlyList.add({
            'time': formatUtcStampToLocal(time),
            'condition': conditionText,
            'temp': tempVal.isNotEmpty ? '$tempVal°C' : '',
            'pop': popVal.isNotEmpty && popVal != '0' ? '$popVal%' : '',
          });
        }
      }

      // 3. Multi-Day Forecast Parsing & Grouping by Day
      final forecastGroup =
          document.findAllElements('forecastGroup').firstOrNull;
      final Map<String, Map<String, dynamic>> groupedDays = {};

      if (forecastGroup != null) {
        final forecasts = forecastGroup.findElements('forecast');
        for (var f in forecasts) {
          final period = f
                  .findElements('period')
                  .firstOrNull
                  ?.getAttribute('textForecastName') ??
              '';
          final summary =
              f.findElements('textSummary').firstOrNull?.innerText.trim() ??
                  f.findElements('textSummary').firstOrNull?.innerText.trim() ??
                  '';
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
            final isNight = lowerPeriod.contains('night') ||
                lowerPeriod.contains('nuit');

            // "Tonight" is the night counterpart of "Today".
            final normalizedPeriod =
                lowerPeriod == 'tonight' ? 'Today' : period;

            // Word boundaries keep "Tonight" from being cut down to "To".
            final dayKey = normalizedPeriod
                .replaceAll(
                    RegExp(r'\b(night|nuit)\b', caseSensitive: false), '')
                .trim();

            groupedDays.putIfAbsent(
                dayKey, () => {'day': null, 'night': null});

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
        'warnings': warningsList,
        'hourly': hourlyList,
        'multiDayGrouped': groupedDays.entries.toList(),
      };
    }

    throw Exception(
        'Environment Canada feed returned status ${response.statusCode}');
  }
}