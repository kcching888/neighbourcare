import 'package:flutter/material.dart';

import '../services/weather_service.dart';
import '../utils/weather_colors.dart';

class WeatherForecastPage extends StatelessWidget {
  const WeatherForecastPage({super.key});

  @override
  Widget build(BuildContext context) {
    final weatherService = WeatherService();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Weather forecast'),
      ),
      body: SafeArea(
        child: FutureBuilder<WeatherInfo>(
          future: weatherService.fetchCurrentWeather(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }

            if (snapshot.hasError) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    'Could not load weather: ${snapshot.error}',
                    textAlign: TextAlign.center,
                  ),
                ),
              );
            }

            final weather = snapshot.data ?? WeatherInfo.empty();
            final hourly = weather.hourly;

            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Icon(
                          WeatherService.getWeatherIcon(weather.condition),
                          color: weatherIconColor(weather.condition),
                          size: 56,
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${weather.temp}°C',
                                style: Theme.of(context)
                                    .textTheme
                                    .headlineMedium
                                    ?.copyWith(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 40,
                                    ),
                              ),
                              Text(
                                '${weather.condition} · Calgary, AB',
                                style: const TextStyle(fontSize: 18),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Hourly forecast',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        fontSize: 20,
                      ),
                ),
                const SizedBox(height: 8),
                if (hourly.isEmpty)
                  const Text(
                    'Hourly forecast unavailable. The feed has no upcoming hours right now.',
                    style: TextStyle(fontSize: 16),
                  )
                else
                  _HourlyAreaChart(hourly: hourly),
                const SizedBox(height: 16),
                Text(
                  '7-day forecast',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        fontSize: 20,
                      ),
                ),
                const SizedBox(height: 8),
                Card(
                  child: Column(
                    children: weather.multiDayGrouped.map((entry) {
                      final day = entry.value['day'];
                      final night = entry.value['night'];

                      final dayTemp = day is Map ? (day['temp'] ?? '') : '';
                      final nightTemp =
                          night is Map ? (night['temp'] ?? '') : '';
                      final condition = day is Map
                          ? (day['condition'] ?? '')
                          : (night is Map ? (night['condition'] ?? '') : '');

                      return _ForecastRow(
                        day: entry.key,
                        condition: condition.toString(),
                        high: dayTemp.toString(),
                        low: nightTemp.toString(),
                      );
                    }).toList(),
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

class _HourPoint {
  final String time;
  final String day;
  final int? hour24;
  final double? temp;

  const _HourPoint({
    required this.time,
    required this.day,
    required this.hour24,
    required this.temp,
  });
}

class _HourlyAreaChart extends StatelessWidget {
  final List<Map<String, String>> hourly;

  const _HourlyAreaChart({
    required this.hourly,
  });

  static const double slotWidth = 72;

  @override
  Widget build(BuildContext context) {
    final points = hourly.map((hour) {
      final cleaned = (hour['temp'] ?? '').replaceAll('°C', '').trim();

      return _HourPoint(
        time: hour['time'] ?? '',
        day: hour['day'] ?? '',
        hour24: int.tryParse(hour['hour24'] ?? ''),
        temp: double.tryParse(cleaned),
      );
    }).toList();

    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: points.length * slotWidth,
            height: 240,
            child: CustomPaint(
              painter: _HourlyAreaPainter(points: points),
              child: const SizedBox.expand(),
            ),
          ),
        ),
      ),
    );
  }
}

class _HourlyAreaPainter extends CustomPainter {
  final List<_HourPoint> points;

  _HourlyAreaPainter({required this.points});

  @override
  void paint(Canvas canvas, Size size) {
    final valid = points.where((p) => p.temp != null).toList();
    if (valid.isEmpty) return;

    final temps = valid.map((p) => p.temp!).toList();
    final minTemp = temps.reduce((a, b) => a < b ? a : b);
    final maxTemp = temps.reduce((a, b) => a > b ? a : b);
    final range = (maxTemp - minTemp) == 0 ? 1.0 : (maxTemp - minTemp);

    const chartTop = 52.0;
    final chartBottom = size.height - 56.0;

    double xFor(int index) => (index * _HourlyAreaChart.slotWidth) +
        (_HourlyAreaChart.slotWidth / 2);

    double yFor(double temp) {
      final ratio = (temp - minTemp) / range;
      return chartBottom - (ratio * (chartBottom - chartTop));
    }

    // Light grey vertical lines marking the division between hours.
    final dividerPaint = Paint()
      ..color = const Color(0xFFE4E7EC)
      ..strokeWidth = 1;

    for (var i = 0; i <= points.length; i++) {
      final x = i * _HourlyAreaChart.slotWidth;
      canvas.drawLine(
        Offset(x, 8),
        Offset(x, size.height - 8),
        dividerPaint,
      );
    }

    // Outline path of the data, used only to build the filled area.
    final topPath = Path();
    double? firstX;
    double? lastX;

    for (var i = 0; i < points.length; i++) {
      final temp = points[i].temp;
      if (temp == null) continue;

      final x = xFor(i);
      final y = yFor(temp);

      if (firstX == null) {
        topPath.moveTo(x, y);
        firstX = x;
      } else {
        topPath.lineTo(x, y);
      }
      lastX = x;
    }

    if (firstX == null || lastX == null) return;

    final areaPath = Path.from(topPath)
      ..lineTo(lastX, chartBottom)
      ..lineTo(firstX, chartBottom)
      ..close();

    const teal = Color(0xFF0C7A6C);

    final areaPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          teal.withValues(alpha: 0.55),
          teal.withValues(alpha: 0.08),
        ],
      ).createShader(
        Rect.fromLTWH(0, chartTop, size.width, chartBottom - chartTop),
      );

    // Filled area only: no outline stroke on top.
    canvas.drawPath(areaPath, areaPaint);

    final baselinePaint = Paint()
      ..color = const Color(0xFFD0D5DD)
      ..strokeWidth = 1;

    canvas.drawLine(
      Offset(0, chartBottom),
      Offset(size.width, chartBottom),
      baselinePaint,
    );

    const tempStyle = TextStyle(
      fontSize: 20,
      fontWeight: FontWeight.w800,
      color: Color(0xFF092C4C),
    );

    const timeStyle = TextStyle(
      fontSize: 15,
      fontWeight: FontWeight.w600,
      color: Color(0xFF344054),
    );

    const dayStyle = TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w700,
      color: Color(0xFF0C7A6C),
    );

    for (var i = 0; i < points.length; i++) {
      final point = points[i];
      final temp = point.temp;
      if (temp == null) continue;

      final x = xFor(i);
      final y = yFor(temp);

      final tempPainter = TextPainter(
        text: TextSpan(text: '${temp.round()}°', style: tempStyle),
        textDirection: TextDirection.ltr,
      )..layout();

      tempPainter.paint(
        canvas,
        Offset(x - tempPainter.width / 2, y - 30),
      );

      final timePainter = TextPainter(
        text: TextSpan(text: point.time, style: timeStyle),
        textDirection: TextDirection.ltr,
      )..layout();

      timePainter.paint(
        canvas,
        Offset(x - timePainter.width / 2, chartBottom + 8),
      );

      final showDay = i == 0 || point.hour24 == 0;

      if (showDay && point.day.isNotEmpty) {
        final dayPainter = TextPainter(
          text: TextSpan(text: point.day, style: dayStyle),
          textDirection: TextDirection.ltr,
        )..layout();

        dayPainter.paint(
          canvas,
          Offset(x - dayPainter.width / 2, chartBottom + 30),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_HourlyAreaPainter oldDelegate) {
    return oldDelegate.points != points;
  }
}

class _ForecastRow extends StatelessWidget {
  final String day;
  final String condition;
  final String high;
  final String low;

  const _ForecastRow({
    required this.day,
    required this.condition,
    required this.high,
    required this.low,
  });

  @override
  Widget build(BuildContext context) {
    final highText = high.isEmpty ? '–' : high;
    final lowText = low.isEmpty ? '–' : low;

    return ListTile(
      leading: Icon(
        WeatherService.getWeatherIcon(condition),
        color: weatherIconColor(condition),
        size: 34,
      ),
      title: Text(
        day,
        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
      ),
      subtitle: Text(
        condition,
        style: const TextStyle(fontSize: 16),
      ),
      trailing: Text(
        '$highText / $lowText',
        style: const TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w800,
          color: Color(0xFF092C4C),
        ),
      ),
    );
  }
}