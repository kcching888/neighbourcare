import 'package:flutter/material.dart';

import '../services/weather_service.dart';
import '../utils/weather_colors.dart';
import '../widgets/app_logo.dart';

// Current text scale (system setting x in-app setting), kept in a sane range.
double _textScale(BuildContext context) {
  return MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.6).toDouble();
}

class WeatherForecastPage extends StatelessWidget {
  const WeatherForecastPage({super.key});

  @override
  Widget build(BuildContext context) {
    final weatherService = WeatherService();

    return Scaffold(
      appBar: const BrandedAppBar(title: 'Weather forecast'),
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
                      crossAxisAlignment: CrossAxisAlignment.center,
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
                              // Shrinks only if the number would overflow.
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  '${weather.temp}°C',
                                  maxLines: 1,
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineMedium
                                      ?.copyWith(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 40,
                                      ),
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

  @override
  Widget build(BuildContext context) {
    final scale = _textScale(context);

    // Slot width, chart height and label sizes all grow with the font setting.
    final slotWidth = 40 + 38 * scale;
    final chartHeight = 150 + 70 * scale;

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
            height: chartHeight,
            child: CustomPaint(
              painter: _HourlyAreaPainter(
                points: points,
                scale: scale,
                slotWidth: slotWidth,
              ),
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
  final double scale;
  final double slotWidth;

  _HourlyAreaPainter({
    required this.points,
    required this.scale,
    required this.slotWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final valid = points.where((p) => p.temp != null).toList();
    if (valid.isEmpty) return;

    final temps = valid.map((p) => p.temp!).toList();
    final minTemp = temps.reduce((a, b) => a < b ? a : b);
    final maxTemp = temps.reduce((a, b) => a > b ? a : b);
    final range = (maxTemp - minTemp) == 0 ? 1.0 : (maxTemp - minTemp);

    // Font sizes already include the user's scale, so no extra scaler is used.
    final tempFont = 18 * scale;
    final timeFont = 14 * scale;
    final dayFont = 12 * scale;

    final chartTop = 16 + 22 * scale;
    final chartBottom = size.height - (12 + 30 * scale);

    double xFor(int index) => (index * slotWidth) + (slotWidth / 2);

    double yFor(double temp) {
      final ratio = (temp - minTemp) / range;
      return chartBottom - (ratio * (chartBottom - chartTop));
    }

    // Light grey vertical lines marking the division between hours.
    final dividerPaint = Paint()
      ..color = const Color(0xFFE4E7EC)
      ..strokeWidth = 1;

    for (var i = 0; i <= points.length; i++) {
      final x = i * slotWidth;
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

    final tempStyle = TextStyle(
      fontSize: tempFont,
      fontWeight: FontWeight.w800,
      color: const Color(0xFF092C4C),
    );

    final timeStyle = TextStyle(
      fontSize: timeFont,
      fontWeight: FontWeight.w600,
      color: const Color(0xFF344054),
    );

    final dayStyle = TextStyle(
      fontSize: dayFont,
      fontWeight: FontWeight.w700,
      color: const Color(0xFF0C7A6C),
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
        Offset(x - tempPainter.width / 2, y - tempPainter.height - 4),
      );

      final timePainter = TextPainter(
        text: TextSpan(text: point.time, style: timeStyle),
        textDirection: TextDirection.ltr,
      )..layout();

      timePainter.paint(
        canvas,
        Offset(x - timePainter.width / 2, chartBottom + 6),
      );

      final showDay = i == 0 || point.hour24 == 0;

      if (showDay && point.day.isNotEmpty) {
        final dayPainter = TextPainter(
          text: TextSpan(text: point.day, style: dayStyle),
          textDirection: TextDirection.ltr,
        )..layout();

        dayPainter.paint(
          canvas,
          Offset(
            x - dayPainter.width / 2,
            chartBottom + 6 + timePainter.height + 2,
          ),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_HourlyAreaPainter oldDelegate) {
    return oldDelegate.points != points ||
        oldDelegate.scale != scale ||
        oldDelegate.slotWidth != slotWidth;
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
    final iconSize = 34 * _textScale(context).clamp(1.0, 1.6);

    // A plain Row/Column instead of ListTile: the row grows to fit the text,
    // so temperatures are never clipped at large font sizes.
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Icon(
              WeatherService.getWeatherIcon(condition),
              color: weatherIconColor(condition),
              size: iconSize,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  day,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  condition,
                  style: const TextStyle(fontSize: 16),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 16,
                  runSpacing: 2,
                  children: [
                    Text(
                      'High $highText',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF092C4C),
                      ),
                    ),
                    Text(
                      'Low $lowText',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF344054),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}