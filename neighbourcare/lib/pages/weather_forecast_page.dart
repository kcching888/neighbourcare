import 'package:flutter/material.dart';

class WeatherForecastPage extends StatelessWidget {
  const WeatherForecastPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Weather forecast'),
      ),
      body: SafeArea(
        child: ListView(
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
                        const Icon(
                          Icons.wb_sunny,
                          color: Colors.orange,
                          size: 48,
                        ),
                        const SizedBox(width: 16),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '12°C',
                              style: Theme.of(context)
                                  .textTheme
                                  .headlineMedium
                                  ?.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                            ),
                            const Text('Sunny · Calgary, AB'),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    const Text('High 16°C · Low 3°C'),
                    const Text('Updated just now'),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Hourly forecast',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 120,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: 6,
                separatorBuilder: (_, __) => const SizedBox(width: 12),
                itemBuilder: (context, index) {
                  final hours = ['Now', '11 AM', 'Noon', '1 PM', '2 PM', '3 PM'];
                  final temperatures = ['12°C', '13°C', '14°C', '15°C', '16°C', '15°C'];

                  return Card(
                    child: SizedBox(
                      width: 88,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(hours[index]),
                          const Icon(Icons.wb_sunny, color: Colors.orange),
                          Text(temperatures[index]),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 16),
            Text(
              '7-day forecast',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 8),
            Card(
              child: Column(
                children: [
                  _ForecastRow(
                    day: 'Today',
                    condition: 'Sunny',
                    high: '16°C',
                    low: '3°C',
                  ),
                  _ForecastRow(
                    day: 'Sunday',
                    condition: 'Partly cloudy',
                    high: '14°C',
                    low: '2°C',
                  ),
                  _ForecastRow(
                    day: 'Monday',
                    condition: 'Cloudy',
                    high: '11°C',
                    low: '1°C',
                  ),
                  _ForecastRow(
                    day: 'Tuesday',
                    condition: 'Snow showers',
                    high: '4°C',
                    low: '-2°C',
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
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
    return ListTile(
      leading: const Icon(Icons.wb_cloudy),
      title: Text(day),
      subtitle: Text(condition),
      trailing: Text('$high / $low'),
    );
  }
}