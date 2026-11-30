import 'package:flutter/material.dart';

// One place for weather icon colors, shared by the home page and the
// forecast page. Keywords match WeatherService.getWeatherIcon.
Color weatherIconColor(String conditionText) {
  final text = conditionText.toLowerCase();

  if (text.contains('thunder') || text.contains('storm')) {
    return const Color(0xFF7E57C2);
  }
  if (text.contains('snow') ||
      text.contains('flurry') ||
      text.contains('blizzard')) {
    return const Color(0xFF4FC3F7);
  }
  if (text.contains('rain') ||
      text.contains('shower') ||
      text.contains('drizzle')) {
    return const Color(0xFF1E88E5);
  }
  if (text.contains('fog') || text.contains('mist') || text.contains('haze')) {
    return const Color(0xFF78909C);
  }
  if (text.contains('sunny') || text.contains('clear')) {
    return const Color(0xFFFF9800);
  }
  if (text.contains('mix') ||
      text.contains('partly') ||
      text.contains('variable')) {
    return const Color(0xFFFFB300);
  }
  if (text.contains('cloud') || text.contains('overcast')) {
    return const Color(0xFF757575);
  }

  return const Color(0xFF757575);
}