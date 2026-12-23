import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/app_localizations.dart';
import '../services/user_preferences_service.dart';
import '../services/weather_service.dart';
import '../utils/weather_colors.dart';
import '../utils/weather_l10n.dart';
import '../widgets/app_logo.dart';
import '../widgets/sign_in_prompt.dart';
import 'login_page.dart';
import 'report_local_conditions_page.dart';
import 'services_booking_page.dart';

// Current text scale (system setting x in-app setting), kept in a sane range.
double _textScale(BuildContext context) {
  return MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.6).toDouble();
}

double _cToF(double c) => c * 9 / 5 + 32;

String _formatTempString(String raw, {required bool useFahrenheit}) {
  final cleaned = raw.replaceAll('°C', '').replaceAll('°F', '').trim();
  final val = double.tryParse(cleaned);
  if (val == null) return raw.isEmpty ? '' : raw;
  if (!useFahrenheit) return '${val.round()}°C';
  return '${_cToF(val).round()}°F';
}

String _formatWindString(String raw, {required bool useMph}) {
  if (!useMph || raw.isEmpty || raw == 'N/A') return raw;
  return raw.replaceAllMapped(RegExp(r'(\d+(?:\.\d+)?)\s*km/h'), (m) {
    final kmh = double.tryParse(m.group(1)!);
    if (kmh == null) return m.group(0)!;
    final mph = (kmh * 0.621371).round();
    return '$mph mph';
  });
}

class WeatherForecastPage extends StatelessWidget {
  const WeatherForecastPage({super.key});

  void _openWeatherPersonalizeSheet(
    BuildContext context,
    UserPreferencesService prefs,
  ) {
    if (!prefs.isSignedIn) {
      promptSignInForPersonalization(
        context,
        featureName: 'weather unit preferences (°C/°F, km/h/mph)',
      );
      return;
    }

    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        final l10n = AppLocalizations.of(sheetContext)!;
        final livePrefs = sheetContext.watch<UserPreferencesService>();
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.weatherPreferences,
                style: Theme.of(
                  sheetContext,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              Text(
                l10n.savedAcrossDevices,
                style: TextStyle(color: Colors.grey.shade700, fontSize: 13),
              ),
              const SizedBox(height: 12),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.useFahrenheit),
                subtitle: Text(
                  livePrefs.weatherUseFahrenheit
                      ? l10n.showingFahrenheit
                      : l10n.showingCelsius,
                ),
                value: livePrefs.weatherUseFahrenheit,
                onChanged: (value) {
                  livePrefs.updateWeather({'useFahrenheit': value});
                },
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.useMphForWind),
                subtitle: Text(
                  livePrefs.weatherUseMph ? l10n.showingMph : l10n.showingKmh,
                ),
                value: livePrefs.weatherUseMph,
                onChanged: (value) {
                  livePrefs.updateWeather({'useMph': value});
                },
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final weatherService = WeatherService();
    final prefs = context.watch<UserPreferencesService>();
    final useFahrenheit = prefs.weatherUseFahrenheit;
    final useMph = prefs.weatherUseMph;

    return Scaffold(
      appBar: BrandedAppBar(title: l10n.weatherForecastTitle),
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
                    l10n.couldNotLoadWeather(snapshot.error.toString()),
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
                  shape: weather.warnings.isNotEmpty
                      ? RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(
                            color: weatherWarningPalette(
                              weather.warnings.first,
                            ).border,
                            width: 1.5,
                          ),
                        )
                      : null,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (weather.warnings.isNotEmpty) ...[
                          for (final warning in weather.warnings)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: Builder(
                                builder: (context) {
                                  final palette = weatherWarningPalette(
                                    warning,
                                  );
                                  return Material(
                                    color: palette.bg,
                                    borderRadius: BorderRadius.circular(8),
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(8),
                                      onTap: () => showWeatherWarningDetails(
                                        context,
                                        warning,
                                      ),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 8,
                                        ),
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                          border: Border.all(
                                            color: palette.border,
                                          ),
                                        ),
                                        child: Row(
                                          children: [
                                            Icon(
                                              palette.icon,
                                              size: 18,
                                              color: palette.fg,
                                            ),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: Text(
                                                warning['title'] ??
                                                    l10n.weatherAlertFallback,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  color: palette.fg,
                                                  fontWeight: FontWeight.w700,
                                                  fontSize: 13,
                                                ),
                                              ),
                                            ),
                                            Icon(
                                              Icons.chevron_right,
                                              size: 18,
                                              color: palette.fg,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                        ],
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    localizeStationName(l10n, weather.station),
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleSmall
                                        ?.copyWith(fontWeight: FontWeight.bold),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  if (weather.observedAt.isNotEmpty)
                                    Text(
                                      l10n.observedAtLabel(weather.observedAt),
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelSmall
                                          ?.copyWith(
                                            color: Colors.grey.shade700,
                                          ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  WeatherService.getWeatherIcon(
                                    weather.condition,
                                  ),
                                  size: 18,
                                  color: weatherIconColor(weather.condition),
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  localizeWeatherCondition(
                                    l10n,
                                    weather.condition,
                                  ),
                                  style: Theme.of(context).textTheme.labelMedium
                                      ?.copyWith(fontWeight: FontWeight.w700),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Icon(
                              WeatherService.getWeatherIcon(weather.condition),
                              color: weatherIconColor(weather.condition),
                              size: 48,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  _formatTempString(
                                    weather.temp,
                                    useFahrenheit: useFahrenheit,
                                  ),
                                  maxLines: 1,
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineMedium
                                      ?.copyWith(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 38,
                                      ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  l10n.weatherHumidity(weather.humidity),
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                                Text(
                                  l10n.weatherWind(
                                    _formatWindString(
                                      weather.wind,
                                      useMph: useMph,
                                    ),
                                  ),
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                                Text(
                                  l10n.weatherVisPres(
                                    weather.visibility,
                                    localizePressure(l10n, weather.pressure),
                                  ),
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Align(
                          alignment: Alignment.centerRight,
                          child: OutlinedButton.icon(
                            onPressed: () =>
                                _openWeatherPersonalizeSheet(context, prefs),
                            icon: Icon(
                              prefs.isSignedIn
                                  ? Icons.tune
                                  : Icons.lock_outline,
                              size: 16,
                            ),
                            label: Text(
                              prefs.isSignedIn
                                  ? '${useFahrenheit ? '°F' : '°C'} · ${useMph ? 'mph' : 'km/h'}'
                                  : l10n.unitsSignIn,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  l10n.hourlyForecastHeading,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    fontSize: 20,
                  ),
                ),
                const SizedBox(height: 8),
                if (hourly.isEmpty)
                  Text(
                    l10n.hourlyForecastUnavailable,
                    style: const TextStyle(fontSize: 16),
                  )
                else
                  _HourlyAreaChart(
                    hourly: hourly,
                    warnings: weather.warnings,
                    useFahrenheit: useFahrenheit,
                  ),
                const SizedBox(height: 16),
                Text(
                  l10n.sevenDayForecastHeading,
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
                      final nightTemp = night is Map
                          ? (night['temp'] ?? '')
                          : '';
                      final condition = day is Map
                          ? (day['condition'] ?? '')
                          : (night is Map ? (night['condition'] ?? '') : '');

                      return _ForecastRow(
                        day: entry.key,
                        condition: condition.toString(),
                        high: dayTemp.toString().isEmpty
                            ? ''
                            : _formatTempString(
                                dayTemp.toString(),
                                useFahrenheit: useFahrenheit,
                              ),
                        low: nightTemp.toString().isEmpty
                            ? ''
                            : _formatTempString(
                                nightTemp.toString(),
                                useFahrenheit: useFahrenheit,
                              ),
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 20),
                const _WeatherRelatedPostsSection(),
              ],
            );
          },
        ),
      ),
    );
  }
}

({Color bg, Color border, Color fg, IconData icon}) weatherWarningPalette(
  Map<String, String> warning,
) {
  final colourLevel = (warning['colourLevel'] ?? '').toLowerCase();
  final type = (warning['type'] ?? '').toLowerCase();

  if (colourLevel == 'red') {
    return (
      bg: const Color(0xFFFFEBEE),
      border: const Color(0xFFC62828),
      fg: const Color(0xFFB71C1C),
      icon: Icons.warning_rounded,
    );
  }
  if (colourLevel == 'orange' || type == 'watch') {
    return (
      bg: const Color(0xFFFFF3E0),
      border: const Color(0xFFEF6C00),
      fg: const Color(0xFFE65100),
      icon: Icons.warning_amber_rounded,
    );
  }
  if (colourLevel == 'yellow' || type == 'warning') {
    return (
      bg: const Color(0xFFFFF8E1),
      border: const Color(0xFFF9A825),
      fg: const Color(0xFF795500),
      icon: Icons.warning_amber_rounded,
    );
  }
  return (
    bg: const Color(0xFFE3F2FD),
    border: const Color(0xFF1565C0),
    fg: const Color(0xFF0D47A1),
    icon: Icons.info_outline_rounded,
  );
}

String _formatWarningDateTime(DateTime? utcTime) {
  if (utcTime == null) return 'Not specified';
  final local = utcTime.toLocal();
  const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  final hour12 = local.hour % 12 == 0 ? 12 : local.hour % 12;
  final minute = local.minute.toString().padLeft(2, '0');
  final period = local.hour >= 12 ? 'PM' : 'AM';
  return '${days[local.weekday - 1]}, ${months[local.month - 1]} ${local.day} at $hour12:$minute $period';
}

void showWeatherWarningDetails(
  BuildContext context,
  Map<String, String> warning,
) {
  final l10n = AppLocalizations.of(context)!;
  final palette = weatherWarningPalette(warning);
  final title = warning['title']?.trim().isNotEmpty == true
      ? warning['title']!.trim()
      : l10n.weatherAlertFallback;
  final type = (warning['type'] ?? '').trim().toUpperCase();
  final colourLevel = (warning['colourLevel'] ?? '').trim().toUpperCase();
  final badgeParts = <String>[
    if (type.isNotEmpty) type,
    if (colourLevel.isNotEmpty) colourLevel,
  ];
  final issueUtc = DateTime.tryParse(warning['issueUtc'] ?? '');
  final expiryUtc = DateTime.tryParse(warning['expiryUtc'] ?? '');
  final issueSummary = (warning['issueSummary'] ?? '').trim();
  final details = (warning['details'] ?? '').trim();
  final urlStr = (warning['url'] ?? '').trim();

  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheetContext) {
      return ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.8,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (badgeParts.isNotEmpty) ...[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: palette.bg,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: palette.border),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(palette.icon, size: 16, color: palette.fg),
                      const SizedBox(width: 6),
                      Text(
                        badgeParts.join(' · '),
                        style: TextStyle(
                          color: palette.fg,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
              ],
              Text(
                title,
                style: Theme.of(
                  sheetContext,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              if (issueSummary.isNotEmpty || issueUtc != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    l10n.issuedLabel(
                      issueSummary.isNotEmpty
                          ? issueSummary
                          : _formatWarningDateTime(issueUtc),
                    ),
                    style: const TextStyle(fontSize: 14),
                  ),
                ),
              if (expiryUtc != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    l10n.inEffectUntilLabel(_formatWarningDateTime(expiryUtc)),
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              if (details.isNotEmpty) ...[
                const Divider(height: 20),
                Text(
                  details,
                  style: const TextStyle(fontSize: 14, height: 1.45),
                ),
                const SizedBox(height: 14),
              ],
              Text(
                l10n.sourceEnvCanada,
                style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
              ),
              if (urlStr.isNotEmpty) ...[
                const SizedBox(height: 14),
                FilledButton.icon(
                  onPressed: () async {
                    final uri = Uri.tryParse(urlStr);
                    if (uri == null) return;
                    await launchUrl(
                      uri,
                      mode: LaunchMode.externalApplication,
                      webOnlyWindowName: '_blank',
                    );
                  },
                  icon: const Icon(Icons.open_in_new),
                  label: Text(l10n.viewFullEnvCanadaDetails),
                ),
              ],
            ],
          ),
        ),
      );
    },
  );
}

class _HourPoint {
  final String time;
  final String day;
  final int? hour24;
  final DateTime? utc;
  final double? temp;
  final double? feelsLike;
  final int? windSpeedKmh;
  final String condition;
  final String iconCode;
  final String pop;
  final String snowIntensity;

  const _HourPoint({
    required this.time,
    required this.day,
    required this.hour24,
    required this.utc,
    required this.temp,
    required this.feelsLike,
    required this.windSpeedKmh,
    required this.condition,
    required this.iconCode,
    required this.pop,
    required this.snowIntensity,
  });
}

class _WarningSpan {
  final Map<String, String> warning;
  final int startIndex;
  final int endIndex;

  const _WarningSpan({
    required this.warning,
    required this.startIndex,
    required this.endIndex,
  });
}

class _HourlyAreaChart extends StatefulWidget {
  final List<Map<String, String>> hourly;
  final List<Map<String, String>> warnings;
  final bool useFahrenheit;

  const _HourlyAreaChart({
    required this.hourly,
    required this.warnings,
    this.useFahrenheit = false,
  });

  @override
  State<_HourlyAreaChart> createState() => _HourlyAreaChartState();
}

class _HourlyAreaChartState extends State<_HourlyAreaChart> {
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollBy(double offset) {
    if (!_scrollController.hasClients) return;

    final position = _scrollController.position;
    final target = (position.pixels + offset)
        .clamp(position.minScrollExtent, position.maxScrollExtent)
        .toDouble();

    _scrollController.animateTo(
      target,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOut,
    );
  }

  List<_WarningSpan> _buildWarningSpans(List<_HourPoint> points) {
    if (points.isEmpty || widget.warnings.isEmpty) return const [];

    final spans = <_WarningSpan>[];
    for (final warning in widget.warnings) {
      final issueUtc = DateTime.tryParse(warning['issueUtc'] ?? '');
      final expiryUtc = DateTime.tryParse(warning['expiryUtc'] ?? '');

      int startIndex = -1;
      int endIndex = -1;

      for (var i = 0; i < points.length; i++) {
        final hourUtc = points[i].utc;
        if (hourUtc == null) continue;
        final hourEndUtc = hourUtc.add(const Duration(hours: 1));

        final afterStart = issueUtc == null || !hourEndUtc.isBefore(issueUtc);
        final beforeEnd = expiryUtc == null || !hourUtc.isAfter(expiryUtc);

        if (afterStart && beforeEnd) {
          if (startIndex == -1) startIndex = i;
          endIndex = i;
        }
      }

      if (startIndex != -1 && endIndex != -1) {
        spans.add(
          _WarningSpan(
            warning: warning,
            startIndex: startIndex,
            endIndex: endIndex,
          ),
        );
      }
    }

    return spans;
  }

  static ({Color bg, Color border, Color fg, IconData icon}) _warningPalette(
    Map<String, String> warning,
  ) => weatherWarningPalette(warning);

  static String _formatLocalDateTime(DateTime? utcTime) =>
      _formatWarningDateTime(utcTime);

  void _showWarningDetails(BuildContext context, Map<String, String> warning) =>
      showWeatherWarningDetails(context, warning);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scale = _textScale(context);

    final points = widget.hourly.map((hour) {
      final cleaned = (hour['temp'] ?? '').replaceAll('°C', '').trim();
      final condition = hour['condition'] ?? '';
      final rawSnow = hour['snowIntensity'] ?? '';
      final snowIntensity = rawSnow.isNotEmpty
          ? rawSnow
          : WeatherService.getSnowIntensity(condition);

      final rawTemp = double.tryParse(cleaned);
      final convertedTemp = rawTemp == null
          ? null
          : (widget.useFahrenheit ? _cToF(rawTemp) : rawTemp);

      final cleanedFeels = (hour['feelsLike'] ?? '')
          .replaceAll('°C', '')
          .trim();
      final rawFeels = double.tryParse(cleanedFeels);
      final convertedFeels = rawFeels == null
          ? null
          : (widget.useFahrenheit ? _cToF(rawFeels) : rawFeels);

      final windSpeedKmh = int.tryParse(hour['windSpeed'] ?? '');

      return _HourPoint(
        time: hour['time'] ?? '',
        day: localizeShortWeekday(l10n, hour['day'] ?? ''),
        hour24: int.tryParse(hour['hour24'] ?? ''),
        utc: DateTime.tryParse(hour['utc'] ?? ''),
        temp: convertedTemp,
        feelsLike: convertedFeels,
        windSpeedKmh: windSpeedKmh,
        condition: condition,
        iconCode: hour['iconCode'] ?? '',
        pop: hour['pop'] ?? '',
        snowIntensity: snowIntensity,
      );
    }).toList();

    final hasAnySnow = points.any((p) => p.snowIntensity.isNotEmpty);
    final hasAnyFeelsLike = points.any((p) => p.feelsLike != null);
    final warningSpans = _buildWarningSpans(points);

    // Slot width, chart height and label sizes all grow with the font setting.
    final slotWidth = hasAnySnow ? (50 + 42 * scale) : (46 + 40 * scale);
    // Always reserve a top strip so sunny/cloudy/windy/rain/snow icons appear.
    final topStripHeight = 40 * scale;
    final chartHeight = (165 + 72 * scale) + topStripHeight;
    final alertBarHeight = 30.0 + (4.0 * scale);
    final alertSectionHeight = warningSpans.isEmpty
        ? 0.0
        : warningSpans.length * (alertBarHeight + 6.0) + 6.0;
    final totalWidth = points.length * slotWidth;

    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (hasAnySnow || hasAnyFeelsLike)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                child: Wrap(
                  spacing: 10,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (hasAnyFeelsLike) ...[
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 14,
                            height: 4,
                            decoration: BoxDecoration(
                              color: const Color(0xFF0C7A6C),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            l10n.tempLegend,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF092C4C),
                            ),
                          ),
                        ],
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 6,
                            height: 3,
                            color: const Color(0xFFD97706),
                          ),
                          const SizedBox(width: 2),
                          Container(
                            width: 6,
                            height: 3,
                            color: const Color(0xFFD97706),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            l10n.feelsLikeLegend,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFFB45309),
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (hasAnySnow) ...[
                      _SnowLegendChip(
                        label: l10n.snowLight,
                        iconCount: 1,
                        bgColor: const Color(0xFFE1F5FE),
                        borderColor: const Color(0xFF29B6F6),
                        textColor: const Color(0xFF0277BD),
                      ),
                      _SnowLegendChip(
                        label: l10n.snowModerate,
                        iconCount: 1,
                        bgColor: const Color(0xFFBBDEFB),
                        borderColor: const Color(0xFF1E88E5),
                        textColor: const Color(0xFF0D47A1),
                      ),
                      _SnowLegendChip(
                        label: l10n.snowHeavy,
                        iconCount: 2,
                        bgColor: const Color(0xFF283593),
                        borderColor: const Color(0xFF1A237E),
                        textColor: Colors.white,
                      ),
                    ],
                  ],
                ),
              ),
            SizedBox(
              height: chartHeight + alertSectionHeight + 16,
              child: Stack(
                children: [
                  ScrollConfiguration(
                    behavior: ScrollConfiguration.of(context).copyWith(
                      dragDevices: {
                        PointerDeviceKind.touch,
                        PointerDeviceKind.mouse,
                        PointerDeviceKind.trackpad,
                      },
                    ),
                    child: Scrollbar(
                      controller: _scrollController,
                      thumbVisibility: true,
                      child: SingleChildScrollView(
                        controller: _scrollController,
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.only(bottom: 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              width: totalWidth,
                              height: chartHeight,
                              child: CustomPaint(
                                painter: _HourlyAreaPainter(
                                  points: points,
                                  scale: scale,
                                  slotWidth: slotWidth,
                                  topStripHeight: topStripHeight,
                                ),
                                child: const SizedBox.expand(),
                              ),
                            ),
                            if (warningSpans.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              for (final span in warningSpans) ...[
                                SizedBox(
                                  width: totalWidth,
                                  height: alertBarHeight,
                                  child: Stack(
                                    children: [
                                      Positioned(
                                        left: span.startIndex * slotWidth + 3,
                                        width:
                                            (span.endIndex -
                                                    span.startIndex +
                                                    1) *
                                                slotWidth -
                                            6,
                                        top: 0,
                                        bottom: 0,
                                        child: Builder(
                                          builder: (context) {
                                            final palette = _warningPalette(
                                              span.warning,
                                            );
                                            final title =
                                                span.warning['title'] ??
                                                l10n.weatherAlertFallback;
                                            final expiryUtc = DateTime.tryParse(
                                              span.warning['expiryUtc'] ?? '',
                                            );
                                            final untilLabel = expiryUtc == null
                                                ? ''
                                                : ' · ${l10n.untilDateTime(_formatLocalDateTime(expiryUtc))}';

                                            return Material(
                                              color: palette.bg,
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                              child: InkWell(
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                                onTap: () =>
                                                    _showWarningDetails(
                                                      context,
                                                      span.warning,
                                                    ),
                                                child: Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 10,
                                                      ),
                                                  decoration: BoxDecoration(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          8,
                                                        ),
                                                    border: Border.all(
                                                      color: palette.border,
                                                      width: 1.5,
                                                    ),
                                                  ),
                                                  child: Row(
                                                    children: [
                                                      Icon(
                                                        palette.icon,
                                                        size: 16,
                                                        color: palette.fg,
                                                      ),
                                                      const SizedBox(width: 6),
                                                      Expanded(
                                                        child: Text(
                                                          '$title$untilLabel (${l10n.tapForDetails})',
                                                          maxLines: 1,
                                                          overflow: TextOverflow
                                                              .ellipsis,
                                                          style: TextStyle(
                                                            color: palette.fg,
                                                            fontSize: 12,
                                                            fontWeight:
                                                                FontWeight.w700,
                                                          ),
                                                        ),
                                                      ),
                                                      Icon(
                                                        Icons.chevron_right,
                                                        size: 18,
                                                        color: palette.fg,
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            );
                                          },
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 6),
                              ],
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 4,
                    top: 0,
                    bottom: 16,
                    child: Center(
                      child: _ChartScrollArrowButton(
                        icon: Icons.chevron_left,
                        tooltip: l10n.scrollLeft,
                        onPressed: () => _scrollBy(-slotWidth * 4),
                      ),
                    ),
                  ),
                  Positioned(
                    right: 4,
                    top: 0,
                    bottom: 16,
                    child: Center(
                      child: _ChartScrollArrowButton(
                        icon: Icons.chevron_right,
                        tooltip: l10n.scrollRight,
                        onPressed: () => _scrollBy(slotWidth * 4),
                      ),
                    ),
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

class _ChartScrollArrowButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  const _ChartScrollArrowButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.9),
      shape: const CircleBorder(),
      elevation: 3,
      child: IconButton(
        icon: Icon(icon),
        tooltip: tooltip,
        color: const Color(0xFF092C4C),
        onPressed: onPressed,
      ),
    );
  }
}

class _SnowLegendChip extends StatelessWidget {
  final String label;
  final int iconCount;
  final Color bgColor;
  final Color borderColor;
  final Color textColor;

  const _SnowLegendChip({
    required this.label,
    required this.iconCount,
    required this.bgColor,
    required this.borderColor,
    required this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < iconCount; i++)
            Icon(Icons.ac_unit, size: 13, color: textColor),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: textColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _HourlyAreaPainter extends CustomPainter {
  final List<_HourPoint> points;
  final double scale;
  final double slotWidth;
  final double topStripHeight;

  _HourlyAreaPainter({
    required this.points,
    required this.scale,
    required this.slotWidth,
    required this.topStripHeight,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final valid = points.where((p) => p.temp != null).toList();
    if (valid.isEmpty) return;

    final allValues = <double>[
      for (final p in valid) p.temp!,
      for (final p in points)
        if (p.feelsLike != null) p.feelsLike!,
    ];
    final minTemp = allValues.reduce((a, b) => a < b ? a : b);
    final maxTemp = allValues.reduce((a, b) => a > b ? a : b);
    final range = (maxTemp - minTemp) == 0 ? 1.0 : (maxTemp - minTemp);

    // Font sizes already include the user's scale, so no extra scaler is used.
    final tempFont = 18 * scale;
    final timeFont = 14 * scale;
    final dayFont = 12 * scale;
    final badgeFont = 11 * scale;
    final popFont = 11 * scale;
    final feelsFont = 12 * scale;

    final chartTop = topStripHeight + 16 + 22 * scale;
    final chartBottom = size.height - (12 + 30 * scale);
    // Keep a buffer above the x-axis so the lowest point (including feels-like)
    // still has breathing room and label space above the baseline.
    final curveBottom = chartBottom - (26 * scale);

    double xFor(int index) => (index * slotWidth) + (slotWidth / 2);

    double yFor(double temp) {
      final ratio = (temp - minTemp) / range;
      return curveBottom - (ratio * (curveBottom - chartTop));
    }

    // Subtle column shading for snowy hours so light vs. heavy stands out.
    for (var i = 0; i < points.length; i++) {
      final intensity = points[i].snowIntensity;
      if (intensity.isEmpty) continue;

      final Color tint;
      switch (intensity) {
        case 'heavy':
          tint = const Color(0xFF283593).withValues(alpha: 0.16);
        case 'moderate':
          tint = const Color(0xFF1565C0).withValues(alpha: 0.11);
        default:
          tint = const Color(0xFF0288D1).withValues(alpha: 0.07);
      }

      canvas.drawRect(
        Rect.fromLTWH(i * slotWidth, 4, slotWidth, chartBottom - 4),
        Paint()..color = tint,
      );
    }

    // Light grey vertical lines marking the division between hours.
    final dividerPaint = Paint()
      ..color = const Color(0xFFE4E7EC)
      ..strokeWidth = 1;

    for (var i = 0; i <= points.length; i++) {
      final x = i * slotWidth;
      canvas.drawLine(Offset(x, 8), Offset(x, size.height - 8), dividerPaint);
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
      ..shader =
          LinearGradient(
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

    // Dashed feels-like temperature line across hours that report windChill/humidex.
    const feelsColor = Color(0xFFD97706);
    final feelsLinePaint = Paint()
      ..color = feelsColor
      ..strokeWidth = 2.2
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    Offset? prevFeelsOffset;
    for (var i = 0; i < points.length; i++) {
      final feels = points[i].feelsLike;
      if (feels == null) {
        prevFeelsOffset = null;
        continue;
      }
      final current = Offset(xFor(i), yFor(feels));
      if (prevFeelsOffset != null) {
        _drawDashedLine(canvas, prevFeelsOffset, current, feelsLinePaint);
      }
      prevFeelsOffset = current;
    }

    final feelsDotFill = Paint()..color = feelsColor;
    final feelsDotStroke = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    for (var i = 0; i < points.length; i++) {
      final feels = points[i].feelsLike;
      if (feels == null) continue;
      final center = Offset(xFor(i), yFor(feels));
      canvas.drawCircle(center, 3.5, feelsDotFill);
      canvas.drawCircle(center, 3.5, feelsDotStroke);
    }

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

      // Paint snow intensity pill & precipitation probability in the top strip.
      if (topStripHeight > 0) {
        if (point.snowIntensity.isNotEmpty) {
          final String badgeLabel;
          final int iconCount;
          final Color badgeBg;
          final Color badgeBorder;
          final Color badgeTextColor;
          final Color popColor;

          switch (point.snowIntensity) {
            case 'heavy':
              badgeLabel = 'Heavy';
              iconCount = 2;
              badgeBg = const Color(0xFF283593);
              badgeBorder = const Color(0xFF1A237E);
              badgeTextColor = Colors.white;
              popColor = const Color(0xFF1A237E);
            case 'moderate':
              badgeLabel = 'Snow';
              iconCount = 1;
              badgeBg = const Color(0xFFBBDEFB);
              badgeBorder = const Color(0xFF1E88E5);
              badgeTextColor = const Color(0xFF0D47A1);
              popColor = const Color(0xFF0D47A1);
            default:
              badgeLabel = 'Light';
              iconCount = 1;
              badgeBg = const Color(0xFFE1F5FE);
              badgeBorder = const Color(0xFF29B6F6);
              badgeTextColor = const Color(0xFF0277BD);
              popColor = const Color(0xFF0277BD);
          }

          final snowGlyph = String.fromCharCode(Icons.ac_unit.codePoint);
          final iconStyle = TextStyle(
            fontSize: badgeFont + 1,
            fontFamily: Icons.ac_unit.fontFamily,
            package: Icons.ac_unit.fontPackage,
            color: badgeTextColor,
          );
          final badgePainter = TextPainter(
            text: TextSpan(
              children: [
                TextSpan(text: snowGlyph * iconCount, style: iconStyle),
                TextSpan(
                  text: ' $badgeLabel',
                  style: TextStyle(
                    fontSize: badgeFont,
                    fontWeight: point.snowIntensity == 'heavy'
                        ? FontWeight.w800
                        : FontWeight.w700,
                    color: badgeTextColor,
                  ),
                ),
              ],
            ),
            textDirection: TextDirection.ltr,
          )..layout(maxWidth: slotWidth - 8);

          const padH = 5.0;
          const padV = 2.0;
          final pillWidth = badgePainter.width + padH * 2;
          final pillHeight = badgePainter.height + padV * 2;
          final pillRect = RRect.fromRectAndRadius(
            Rect.fromLTWH(x - pillWidth / 2, 6, pillWidth, pillHeight),
            const Radius.circular(6),
          );

          canvas.drawRRect(pillRect, Paint()..color = badgeBg);
          canvas.drawRRect(
            pillRect,
            Paint()
              ..color = badgeBorder
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1,
          );
          badgePainter.paint(
            canvas,
            Offset(x - badgePainter.width / 2, 6 + padV),
          );

          if (point.pop.isNotEmpty) {
            final popPainter = TextPainter(
              text: TextSpan(
                text: point.pop,
                style: TextStyle(
                  fontSize: popFont,
                  fontWeight: FontWeight.w700,
                  color: popColor,
                ),
              ),
              textDirection: TextDirection.ltr,
            )..layout();

            popPainter.paint(
              canvas,
              Offset(x - popPainter.width / 2, 6 + pillHeight + 2),
            );
          }
        } else {
          final icon = WeatherService.getWeatherIcon(
            point.condition,
            windSpeedKmh: point.windSpeedKmh,
            iconCode: point.iconCode,
          );
          final Color iconColor;
          if (icon == Icons.nights_stay) {
            iconColor = const Color(0xFF3949AB);
          } else if (icon == Icons.air) {
            iconColor = const Color(0xFF455A64);
          } else {
            iconColor = weatherIconColor(point.condition);
          }

          final iconGlyph = String.fromCharCode(icon.codePoint);
          final iconPainter = TextPainter(
            text: TextSpan(
              text: iconGlyph,
              style: TextStyle(
                fontSize: 20 * scale.clamp(1.0, 1.35),
                fontFamily: icon.fontFamily,
                package: icon.fontPackage,
                color: iconColor,
              ),
            ),
            textDirection: TextDirection.ltr,
          )..layout();

          iconPainter.paint(canvas, Offset(x - iconPainter.width / 2, 4));

          if (point.pop.isNotEmpty) {
            final dropGlyph = String.fromCharCode(Icons.water_drop.codePoint);
            final popPainter = TextPainter(
              text: TextSpan(
                children: [
                  TextSpan(
                    text: dropGlyph,
                    style: TextStyle(
                      fontSize: popFont + 1,
                      fontFamily: Icons.water_drop.fontFamily,
                      package: Icons.water_drop.fontPackage,
                      color: const Color(0xFF1565C0),
                    ),
                  ),
                  TextSpan(
                    text: ' ${point.pop}',
                    style: TextStyle(
                      fontSize: popFont,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF1565C0),
                    ),
                  ),
                ],
              ),
              textDirection: TextDirection.ltr,
            )..layout();

            popPainter.paint(
              canvas,
              Offset(x - popPainter.width / 2, 4 + iconPainter.height + 1),
            );
          } else if (point.windSpeedKmh != null && point.windSpeedKmh! >= 25) {
            final windPainter = TextPainter(
              text: TextSpan(
                text: '${point.windSpeedKmh} km/h',
                style: TextStyle(
                  fontSize: popFont - 0.5,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF455A64),
                ),
              ),
              textDirection: TextDirection.ltr,
            )..layout();

            windPainter.paint(
              canvas,
              Offset(x - windPainter.width / 2, 4 + iconPainter.height + 1),
            );
          }
        }
      }

      final tempPainter = TextPainter(
        text: TextSpan(text: '${temp.round()}°', style: tempStyle),
        textDirection: TextDirection.ltr,
      )..layout();

      tempPainter.paint(
        canvas,
        Offset(x - tempPainter.width / 2, y - tempPainter.height - 4),
      );

      if (point.feelsLike != null) {
        final feelsY = yFor(point.feelsLike!);
        final feelsPainter = TextPainter(
          text: TextSpan(
            text: '${point.feelsLike!.round()}°',
            style: TextStyle(
              fontSize: feelsFont,
              fontWeight: FontWeight.w700,
              color: const Color(0xFFB45309),
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();

        // Place feels-like label below the dot when windchill is colder than
        // air temp, or above when humidex is warmer, avoiding overlap.
        final labelY = point.feelsLike! <= temp
            ? (feelsY + 5).clamp(
                chartTop,
                chartBottom - feelsPainter.height - 1,
              )
            : (feelsY - feelsPainter.height - 5).clamp(
                chartTop,
                chartBottom - feelsPainter.height - 1,
              );

        feelsPainter.paint(
          canvas,
          Offset(x - feelsPainter.width / 2, labelY.toDouble()),
        );
      }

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

  static void _drawDashedLine(
    Canvas canvas,
    Offset start,
    Offset end,
    Paint paint, {
    double dashLength = 6.0,
    double gapLength = 4.0,
  }) {
    final dx = end.dx - start.dx;
    final dy = end.dy - start.dy;
    final distance = (end - start).distance;
    if (distance <= 0) return;

    final ux = dx / distance;
    final uy = dy / distance;
    var drawn = 0.0;
    while (drawn < distance) {
      final segEnd = (drawn + dashLength).clamp(0.0, distance);
      canvas.drawLine(
        Offset(start.dx + ux * drawn, start.dy + uy * drawn),
        Offset(start.dx + ux * segEnd, start.dy + uy * segEnd),
        paint,
      );
      drawn += dashLength + gapLength;
    }
  }

  @override
  bool shouldRepaint(_HourlyAreaPainter oldDelegate) {
    return oldDelegate.points != points ||
        oldDelegate.scale != scale ||
        oldDelegate.slotWidth != slotWidth ||
        oldDelegate.topStripHeight != topStripHeight;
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
    final l10n = AppLocalizations.of(context)!;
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
                  localizeDayName(l10n, day),
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(condition, style: const TextStyle(fontSize: 16)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 16,
                  runSpacing: 2,
                  children: [
                    Text(
                      l10n.weatherHigh(highText),
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF092C4C),
                      ),
                    ),
                    Text(
                      l10n.weatherLow(lowText),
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

class _WeatherRelatedPostsSection extends StatelessWidget {
  const _WeatherRelatedPostsSection();

  void _openCreateWeatherPost(BuildContext context) {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) {
      showDialog<void>(
        context: context,
        builder: (dialogContext) {
          final l10n = AppLocalizations.of(dialogContext)!;
          return AlertDialog(
            title: Text(l10n.signInRequired),
            content: Text(l10n.signInToPostWeather),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: Text(l10n.cancel),
              ),
              FilledButton(
                onPressed: () {
                  Navigator.pop(dialogContext);
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const LoginPage()),
                  );
                },
                child: Text(l10n.signIn),
              ),
            ],
          );
        },
      );
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            const ReportLocalConditionsPage(initialCategory: 'weather'),
      ),
    );
  }

  String _formatLabel(String raw) {
    return raw
        .replaceAll('_', ' ')
        .split(' ')
        .where((word) => word.isNotEmpty)
        .map((word) => '${word[0].toUpperCase()}${word.substring(1)}')
        .join(' ');
  }

  String _formatPosted(String raw) {
    final dt = DateTime.tryParse(raw)?.toLocal();
    if (dt == null) return raw;
    final hour12 = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final minute = dt.minute.toString().padLeft(2, '0');
    final period = dt.hour >= 12 ? 'PM' : 'AM';
    return '${dt.month}/${dt.day}/${dt.year} $hour12:$minute $period';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final postsStream = Supabase.instance.client
        .from('forumposts')
        .stream(primaryKey: ['id'])
        .eq('status', 'visible')
        .eq('category', 'weather')
        .order('created_at', ascending: false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                l10n.weatherRelatedPosts,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  fontSize: 20,
                ),
              ),
            ),
            FilledButton.icon(
              onPressed: () => _openCreateWeatherPost(context),
              icon: const Icon(Icons.add, size: 18),
              label: Text(l10n.postUpdate),
            ),
          ],
        ),
        const SizedBox(height: 8),
        StreamBuilder<List<Map<String, dynamic>>>(
          stream: postsStream,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    l10n.couldNotLoadWeatherPosts(snapshot.error.toString()),
                  ),
                ),
              );
            }

            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              );
            }

            final posts = snapshot.data ?? const [];
            if (posts.isEmpty) {
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(l10n.noWeatherPostsYet),
                ),
              );
            }

            return Column(
              children: posts.map((post) {
                final alertType = _formatLabel(
                  (post['alert_type'] ?? 'weather').toString(),
                );
                final neighbourhood = (post['neighbourhood'] ?? 'Calgary')
                    .toString()
                    .trim();
                final title = (post['title'] ?? '').toString().trim();
                final content = (post['content'] ?? '').toString().trim();
                final createdAt = (post['created_at'] ?? '').toString();

                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => _openCreateWeatherPost(context),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '$alertType · ${neighbourhood.isEmpty ? 'Calgary' : neighbourhood}',
                            style: Theme.of(context).textTheme.labelLarge,
                          ),
                          if (title.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              title,
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w600),
                            ),
                          ],
                          if (content.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(content),
                          ],
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  l10n.postedAtLabel(_formatPosted(createdAt)),
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ),
                              OutlinedButton.icon(
                                onPressed: () {
                                  final user =
                                      Supabase.instance.client.auth.currentUser;
                                  if (user == null) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(l10n.signInToRequestHelp),
                                      ),
                                    );
                                    return;
                                  }

                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => ServicesBookingPage(
                                        forumPostId: post['id']?.toString(),
                                        forumPostTitle: title.isEmpty
                                            ? 'Weather post'
                                            : title,
                                        forumCategory: 'weather',
                                      ),
                                    ),
                                  );
                                },
                                icon: const Icon(
                                  Icons.volunteer_activism_outlined,
                                  size: 16,
                                ),
                                label: Text(l10n.requestHelp),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }
}
