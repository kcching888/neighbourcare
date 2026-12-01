import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../pages/client_profile_page.dart';
import '../pages/job_list_page.dart';
import '../pages/local_savings_page.dart';
import '../pages/login_page.dart';
import '../pages/services_booking_page.dart';
import '../pages/traffic_page.dart';
import '../pages/weather_forecast_page.dart';
import '../pages/weather_forum_page.dart';
import '../services/auth_service.dart';
import '../services/font_size_provider.dart';
import '../services/locale_provider.dart';
import 'app_logo.dart';

// A page-specific entry (for example Refresh) added to the menu.
class AppMenuItem {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const AppMenuItem({
    required this.icon,
    required this.label,
    required this.onTap,
  });
}

Future<void> showNotificationsSheet(BuildContext context) {
  return showModalBottomSheet(
    context: context,
    showDragHandle: true,
    builder: (_) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Notifications',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                const Icon(Icons.notifications_none, size: 32),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'You have no new notifications.',
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

Future<void> showAppMenu(
  BuildContext context, {
  List<AppMenuItem> extraItems = const [],
}) {
  return showGeneralDialog(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close menu',
    barrierColor: Colors.black54,
    transitionDuration: const Duration(milliseconds: 220),
    pageBuilder: (dialogContext, _, __) => Align(
      alignment: Alignment.centerRight,
      child: _AppMenuPanel(rootContext: context, extraItems: extraItems),
    ),
    transitionBuilder: (_, animation, __, child) {
      return SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(1, 0),
          end: Offset.zero,
        ).animate(
          CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
        ),
        child: child,
      );
    },
  );
}

class _AppMenuPanel extends StatelessWidget {
  final BuildContext rootContext;
  final List<AppMenuItem> extraItems;

  const _AppMenuPanel({
    required this.rootContext,
    required this.extraItems,
  });

  void _close(BuildContext context) => Navigator.of(context).pop();

  void _go(BuildContext context, Widget page) {
    _close(context);
    Navigator.of(rootContext).push(MaterialPageRoute(builder: (_) => page));
  }

  Widget _row(
    BuildContext context,
    IconData icon,
    String label,
    VoidCallback onTap,
  ) {
    return ListTile(
      minTileHeight: 56,
      contentPadding: const EdgeInsets.symmetric(horizontal: 20),
      leading: Icon(icon, size: 28, color: kBrandBarColor),
      title: Text(
        label,
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
      ),
      onTap: onTap,
    );
  }

  Widget _section(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 6),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.6,
          color: Color(0xFF667085),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final panelWidth = math.min(width * 0.88, 380.0);

    final auth = context.watch<AuthService>();
    final isSignedIn = auth.session != null;
    final localeProvider = context.watch<LocaleProvider>();
    final fontProvider = context.watch<FontSizeProvider>();

    final languages = <MapEntry<String, Locale>>[
      const MapEntry('English', Locale('en')),
      MapEntry(
        '繁體中文',
        Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
      ),
      MapEntry(
        '简体中文',
        Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans'),
      ),
      const MapEntry('Français', Locale('fr')),
      const MapEntry('Español', Locale('es')),
      const MapEntry('ਪੰਜਾਬੀ', Locale('pa')),
    ];

    // Keep the panel usable even at the largest text setting.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.6,
      child: Material(
        color: Theme.of(context).colorScheme.surface,
        elevation: 12,
        borderRadius: const BorderRadius.horizontal(left: Radius.circular(20)),
        clipBehavior: Clip.antiAlias,
        child: SizedBox(
          width: panelWidth,
          height: double.infinity,
          child: SafeArea(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 8, 4),
                  child: Row(
                    children: [
                      const AppLogo(size: 44),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Text(
                          'NeighbourCare',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Close menu',
                        iconSize: 32,
                        constraints:
                            const BoxConstraints(minWidth: 56, minHeight: 56),
                        icon: const Icon(Icons.close),
                        onPressed: () => _close(context),
                      ),
                    ],
                  ),
                ),
                if (extraItems.isNotEmpty) ...[
                  _section('THIS PAGE'),
                  ...extraItems.map(
                    (item) => _row(context, item.icon, item.label, () {
                      _close(context);
                      item.onTap();
                    }),
                  ),
                ],
                _section('EXPLORE'),
                _row(context, Icons.home_outlined, 'Home', () {
                  _close(context);
                  Navigator.of(rootContext).popUntil((r) => r.isFirst);
                }),
                _row(context, Icons.traffic, 'Traffic',
                    () => _go(context, const TrafficPage())),
                _row(context, Icons.wb_sunny_outlined, 'Weather',
                    () => _go(context, const WeatherForecastPage())),
                _row(context, Icons.local_offer_outlined, 'Deals',
                    () => _go(context, const LocalSavingsPage())),
                _row(context, Icons.restaurant_outlined, 'Dining & food',
                    () => _go(context, const WeatherForumPage())),
                _row(context, Icons.work_outline, 'Jobs',
                    () => _go(context, const JobListPage())),
                _row(context, Icons.event_outlined, 'Events',
                    () => _go(context, const WeatherForumPage())),
                _row(context, Icons.groups_outlined, 'Community',
                    () => _go(context, const WeatherForumPage())),
                _row(context, Icons.handyman_outlined, 'Services',
                    () => _go(context, const ServicesBookingPage())),
                _section('LANGUAGE'),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: languages.map((entry) {
                      final selected = localeProvider.locale == entry.value;

                      return ChoiceChip(
                        label: Text(
                          entry.key,
                          style: const TextStyle(fontSize: 16),
                        ),
                        selected: selected,
                        onSelected: (_) =>
                            localeProvider.setLocale(entry.value),
                      );
                    }).toList(),
                  ),
                ),
                _section('TEXT SIZE'),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: FontSizeProvider.presets.entries.map((entry) {
                      final selected =
                          (fontProvider.scaleFactor - entry.value).abs() < 0.05;

                      return ChoiceChip(
                        label: Text(
                          entry.key,
                          style: const TextStyle(fontSize: 16),
                        ),
                        selected: selected,
                        onSelected: (_) =>
                            fontProvider.setScaleFactor(entry.value),
                      );
                    }).toList(),
                  ),
                ),
                _section('ACCOUNT'),
                _row(context, Icons.notifications_outlined, 'Notifications',
                    () {
                  _close(context);
                  showNotificationsSheet(rootContext);
                }),
                if (isSignedIn) ...[
                  _row(context, Icons.person_outline, 'Profile',
                      () => _go(context, const ClientProfilePage())),
                  _row(context, Icons.logout, 'Sign out', () {
                    _close(context);
                    auth.signOut();
                    Navigator.of(rootContext).popUntil((r) => r.isFirst);
                  }),
                ] else
                  _row(context, Icons.login, 'Sign in',
                      () => _go(context, const LoginPage())),
              ],
            ),
          ),
        ),
      ),
    );
  }
}