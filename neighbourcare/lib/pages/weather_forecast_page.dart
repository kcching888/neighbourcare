import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';

import '../services/weather_service.dart';

class WeatherForecastPage extends StatefulWidget {
  const WeatherForecastPage({super.key});

  @override
  State<WeatherForecastPage> createState() => _WeatherForecastPageState();
}

class _WeatherForecastPageState extends State<WeatherForecastPage> {
  final WeatherService _weatherService = WeatherService();

  late Future<WeatherInfo> _weatherFuture;

  @override
  void initState() {
    super.initState();
    _weatherFuture = _weatherService.fetchCurrentWeather();
  }

  String _highFor(Map<String, dynamic> day) {
    final dayData = day['day'] as Map<String, dynamic>?;
    final tempClass = dayData?['tempClass']?.toString() ?? '';

    if (tempClass.toLowerCase() == 'high') {
      return dayData?['temp']?.toString() ?? '–';
    }

    return '–';
  }

  String _lowFor(Map<String, dynamic> day) {
    final nightData = day['night'] as Map<String, dynamic>?;
    final tempClass = nightData?['tempClass']?.toString() ?? '';

    if (tempClass.toLowerCase() == 'low') {
      return nightData?['temp']?.toString() ?? '–';
    }

    return '–';
  }

  String _conditionFor(Map<String, dynamic> day) {
    final dayData = day['day'] as Map<String, dynamic>?;
    final nightData = day['night'] as Map<String, dynamic>?;

    final dayCondition = dayData?['condition']?.toString() ?? '';
    final nightCondition = nightData?['condition']?.toString() ?? '';

    if (dayCondition.isNotEmpty) return dayCondition;
    if (nightCondition.isNotEmpty) return nightCondition;

    return 'Conditions unavailable';
  }

  // The feed lists consecutive days starting with today, so the date for
  // row N is today + N days.
  String _dateLabel(int dayOffset) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];

    final now = DateTime.now();
    final date = DateTime(now.year, now.month, now.day + dayOffset);

    return '${months[date.month - 1]} ${date.day}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Weather forecast'),
      ),
      body: SafeArea(
        child: FutureBuilder<WeatherInfo>(
          future: _weatherFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }

            if (snapshot.hasError) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.cloud_off,
                        size: 48,
                        color: Colors.grey,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Could not load weather.\n${snapshot.error}',
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              );
            }

            final weather = snapshot.data ?? WeatherInfo.empty();
            final days = weather.multiDayGrouped;

            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              WeatherService.getWeatherIcon(weather.condition),
                              color: Colors.orange,
                              size: 48,
                            ),
                            const SizedBox(width: 16),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${weather.temp}°C',
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineMedium
                                      ?.copyWith(
                                        fontWeight: FontWeight.bold,
                                      ),
                                ),
                                Text(
                                  '${weather.condition} · Calgary, AB',
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Humidity ${weather.humidity}% · '
                          'Wind ${weather.wind} · '
                          'Pressure ${weather.pressure}',
                        ),
                        Text('Station: ${weather.station}'),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                if (weather.hourly.isNotEmpty) ...[
                  Text(
                    'Hourly forecast',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 120,
                    child: ScrollConfiguration(
                      behavior: ScrollConfiguration.of(context).copyWith(
                        dragDevices: {
                          PointerDeviceKind.touch,
                          PointerDeviceKind.mouse,
                          PointerDeviceKind.trackpad,
                        },
                      ),
                      child: Scrollbar(
                        thumbVisibility: true,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          itemCount: weather.hourly.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(width: 12),
                          itemBuilder: (context, index) {
                            final hour = weather.hourly[index];

                            return Card(
                              child: SizedBox(
                                width: 88,
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(hour['time'] ?? ''),
                                    Icon(
                                      WeatherService.getWeatherIcon(
                                        hour['condition'] ?? '',
                                      ),
                                      color: Colors.orange,
                                    ),
                                    Text(hour['temp'] ?? ''),
                                    if ((hour['pop'] ?? '').isNotEmpty)
                                      Text(
                                        hour['pop']!,
                                        style: const TextStyle(fontSize: 11),
                                      ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],

                Text(
                  days.isEmpty
                      ? 'Forecast unavailable'
                      : '${days.length}-day forecast',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
                const SizedBox(height: 8),

                if (days.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Text('No forecast days returned.'),
                    ),
                  )
                else
                  Card(
                    child: Column(
                      children: List.generate(days.length, (index) {
                        final entry = days[index];

                        return _ForecastRow(
                          day: entry.key,
                          date: _dateLabel(index),
                          condition: _conditionFor(entry.value),
                          high: _highFor(entry.value),
                          low: _lowFor(entry.value),
                        );
                      }),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _ForecastRow extends StatelessWidget {
  final String day;
  final String date;
  final String condition;
  final String high;
  final String low;

  const _ForecastRow({
    required this.day,
    required this.date,
    required this.condition,
    required this.high,
    required this.low,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(
        WeatherService.getWeatherIcon(condition),
        color: Colors.blueGrey,
      ),
      title: Text('$day · $date'),
      subtitle: Text(condition),
      trailing: Text('$high / $low'),
    );
  }
}