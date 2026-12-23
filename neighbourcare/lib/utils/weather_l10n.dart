import '../l10n/app_localizations.dart';

/// Translates common Environment Canada condition phrases, day names, and
/// pressure tendency words into the active [AppLocalizations] language.
String localizeWeatherCondition(AppLocalizations l10n, String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return trimmed;
  final lower = trimmed.toLowerCase();

  switch (lower) {
    case 'clear':
      return l10n.condClear;
    case 'sunny':
      return l10n.condSunny;
    case 'mainly sunny':
      return l10n.condMainlySunny;
    case 'mostly sunny':
      return l10n.condMostlySunny;
    case 'mainly clear':
      return l10n.condMainlyClear;
    case 'mostly clear':
      return l10n.condMostlyClear;
    case 'partly cloudy':
      return l10n.condPartlyCloudy;
    case 'mostly cloudy':
      return l10n.condMostlyCloudy;
    case 'cloudy':
      return l10n.condCloudy;
    case 'overcast':
      return l10n.condOvercast;
    case 'fog':
      return l10n.condFog;
    case 'mist':
      return l10n.condMist;
    case 'haze':
      return l10n.condHaze;
    case 'smoke':
      return l10n.condSmoke;
    case 'light rain':
    case 'light rain showers':
      return l10n.condLightRain;
    case 'rain':
    case 'rain showers':
      return l10n.condRain;
    case 'heavy rain':
    case 'heavy rain showers':
      return l10n.condHeavyRain;
    case 'showers':
      return l10n.condShowers;
    case 'light snow':
    case 'light snow showers':
      return l10n.condLightSnow;
    case 'snow':
    case 'snow showers':
      return l10n.condSnow;
    case 'heavy snow':
    case 'heavy snow showers':
      return l10n.condHeavySnow;
    case 'flurries':
    case 'snow flurries':
      return l10n.condFlurries;
    case 'light flurries':
    case 'light snow flurries':
      return l10n.condLightFlurries;
    case 'freezing rain':
    case 'light freezing rain':
      return l10n.condFreezingRain;
    case 'sleet':
    case 'ice pellets':
      return l10n.condSleet;
    case 'thunderstorm':
    case 'thunderstorms':
      return l10n.condThunderstorm;
    case 'windy':
    case 'breezy':
      return l10n.condWindy;
    case 'blowing snow':
    case 'drifting snow':
      return l10n.condBlowingSnow;
    case 'drizzle':
      return l10n.condDrizzle;
    case 'light drizzle':
      return l10n.condLightDrizzle;
    default:
      if (lower.contains('heavy snow')) return l10n.condHeavySnow;
      if (lower.contains('light snow')) return l10n.condLightSnow;
      if (lower.contains('blowing snow')) return l10n.condBlowingSnow;
      if (lower.contains('snow')) return l10n.condSnow;
      if (lower.contains('freezing rain')) return l10n.condFreezingRain;
      if (lower.contains('thunder')) return l10n.condThunderstorm;
      if (lower.contains('mostly cloudy')) return l10n.condMostlyCloudy;
      if (lower.contains('partly cloudy')) return l10n.condPartlyCloudy;
      if (lower.contains('cloudy')) return l10n.condCloudy;
      if (lower.contains('mostly sunny') || lower.contains('mainly sunny')) {
        return l10n.condMostlySunny;
      }
      if (lower.contains('sunny')) return l10n.condSunny;
      if (lower.contains('clear')) return l10n.condClear;
      return trimmed;
  }
}

/// Translates full day labels such as `Today`, `Tonight`, `Thursday`.
String localizeDayName(AppLocalizations l10n, String raw) {
  final trimmed = raw.trim();
  switch (trimmed.toLowerCase()) {
    case 'today':
      return l10n.dayToday;
    case 'tonight':
      return l10n.dayTonight;
    case 'tomorrow':
      return l10n.dayTomorrow;
    case 'monday':
      return l10n.weekdayMon;
    case 'tuesday':
      return l10n.weekdayTue;
    case 'wednesday':
      return l10n.weekdayWed;
    case 'thursday':
      return l10n.weekdayThu;
    case 'friday':
      return l10n.weekdayFri;
    case 'saturday':
      return l10n.weekdaySat;
    case 'sunday':
      return l10n.weekdaySun;
    default:
      return trimmed;
  }
}

/// Translates short weekday labels (`Mon`–`Sun`) shown under the hourly chart.
String localizeShortWeekday(AppLocalizations l10n, String raw) {
  final trimmed = raw.trim();
  switch (trimmed.toLowerCase()) {
    case 'mon':
      return l10n.weekdayMonShort;
    case 'tue':
      return l10n.weekdayTueShort;
    case 'wed':
      return l10n.weekdayWedShort;
    case 'thu':
      return l10n.weekdayThuShort;
    case 'fri':
      return l10n.weekdayFriShort;
    case 'sat':
      return l10n.weekdaySatShort;
    case 'sun':
      return l10n.weekdaySunShort;
    default:
      return trimmed;
  }
}

/// Translates pressure tendency text inside `101.8 kPa (falling)`.
String localizePressure(AppLocalizations l10n, String raw) {
  return raw
      .replaceAll('(rising)', '(${l10n.pressureRising})')
      .replaceAll('(falling)', '(${l10n.pressureFalling})')
      .replaceAll('(steady)', '(${l10n.pressureSteady})');
}

/// Translates the default Calgary airport station name when present.
String localizeStationName(AppLocalizations l10n, String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty ||
      trimmed.toLowerCase().contains("calgary int'l airport") ||
      trimmed.toLowerCase().contains('calgary international airport')) {
    return l10n.calgaryIntlAirport;
  }
  return trimmed;
}
