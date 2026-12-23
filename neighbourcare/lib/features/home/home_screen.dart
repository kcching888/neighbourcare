import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/models/home_models.dart';
import '../../data/repositories/home_repository.dart';
import '../../pages/client_profile_page.dart';
import '../../pages/discover_calgary_page.dart';
import '../../pages/job_list_page.dart';
import '../../pages/local_savings_page.dart';
import '../../pages/services_booking_page.dart';
import '../../pages/traffic_page.dart';
import '../../pages/weather_forum_page.dart';
import '../../pages/weather_forecast_page.dart';
import '../../services/community_service.dart';
import '../../services/dining_news_service.dart';
import '../../services/job_list_service.dart';
import '../../services/local_savings_service.dart' as savings;
import '../../services/weather_service.dart';
import '../../widgets/app_logo.dart';
import '../../widgets/community_picker_dialog.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final HomeRepository _repository = HomeRepository();
  final CommunityService _communityService = CommunityService();
  final DiningNewsService _diningNewsService = DiningNewsService();
  final JobListService _jobListService = JobListService();
  final WeatherService _weatherService = WeatherService();
  final savings.LocalSavingsService _savingsService =
      savings.LocalSavingsService();

  int _selectedIndex = 0;

  List<CommunityLocation> _communities = [];
  CommunityLocation? _community;

  late Future<List<TrafficAlert>> _trafficFuture;
  late Future<List<LocalDeal>> _dealsFuture;
  late Future<List<ServiceProvider>> _providersFuture;
  late Future<List<DiningNewsItem>> _diningNewsFuture;
  late Future<List<JobItem>> _jobsFuture;
  late Future<WeatherInfo> _weatherFuture;
  late Future<int?> _dealCountFuture;

  @override
  void initState() {
    super.initState();
    _trafficFuture = _repository.getTrafficAlerts();
    _dealsFuture = _repository.getDeals();
    _providersFuture = _repository.getNearbyProviders();
    _diningNewsFuture = _diningNewsService.fetchDiningNews(maxItems: 2);
    _jobsFuture = _jobListService.fetchCachedJobs();
    _weatherFuture = _weatherService.fetchCurrentWeather();
    _dealCountFuture = _loadDealCount();
    _loadCommunities();
  }

  Future<int?> _loadDealCount() async {
    try {
      final deals = await _savingsService.fetchDeals();
      return deals.length;
    } catch (_) {
      return null;
    }
  }

  Future<bool> _loadCommunities() async {
    try {
      final communities = await _communityService.fetchCommunities();
      final savedCode = await CommunityPreference.load();

      if (!mounted) return false;

      final saved = communities.where((c) => c.code == savedCode).firstOrNull;

      setState(() {
        _communities = communities;
        _community = saved;
        _trafficFuture = _repository.getTrafficAlerts(community: saved);
      });

      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> _changeCommunity() async {
    if (_communities.isEmpty) {
      final loaded = await _loadCommunities();

      if (!loaded || _communities.isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not load communities. Please try again.'),
          ),
        );
        return;
      }
    }

    if (!mounted) return;

    final picked = await showCommunityPicker(
      context: context,
      communities: _communities,
      selected: _community,
    );

    if (picked == null || !mounted) return;

    await CommunityPreference.save(picked.code);

    if (!mounted) return;

    setState(() {
      _community = picked;
      _trafficFuture = _repository.getTrafficAlerts(community: picked);
    });
  }

  void _onTabSelected(int index) {
    setState(() {
      _selectedIndex = index;
    });

    if (index == 1) {
      Navigator.of(
        context,
      ).push(MaterialPageRoute(builder: (_) => const DiscoverCalgaryPage()));
    } else if (index == 2) {
      _openPostSheet();
    } else if (index == 3) {
      Navigator.of(
        context,
      ).push(MaterialPageRoute(builder: (_) => const ServicesBookingPage()));
    } else if (index == 4) {
      Navigator.of(
        context,
      ).push(MaterialPageRoute(builder: (_) => const ClientProfilePage()));
    }
  }

  void _openPostSheet() {
    showModalBottomSheet(
      context: context,
      builder: (_) => const _PostActionSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final community = _community;

    return Scaffold(
      appBar: const BrandedAppBar(title: 'NeighbourCare'),
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: _CommunityHeader(
                communityName: community?.name ?? 'Choose your community',
                sector: community == null || community.sector.isEmpty
                    ? 'Tap Change to personalize your home page'
                    : '${community.sector} Calgary',
                onChange: _changeCommunity,
              ),
            ),
            const SliverToBoxAdapter(child: _HomeSearchBar()),
            SliverToBoxAdapter(
              child: _StatusTiles(
                weatherFuture: _weatherFuture,
                trafficFuture: _trafficFuture,
                dealCountFuture: _dealCountFuture,
              ),
            ),

            const SliverToBoxAdapter(
              child: _SectionHeader(
                title: 'Traffic near you',
                destination: TrafficPage(),
              ),
            ),
            SliverToBoxAdapter(
              child: FutureBuilder<List<TrafficAlert>>(
                future: _trafficFuture,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }

                  final alerts = snapshot.data ?? const [];

                  if (alerts.isEmpty) {
                    return const _EmptyCard(text: 'No traffic alerts nearby.');
                  }

                  return Column(
                    children: alerts
                        .take(5)
                        .map((alert) => _TrafficCard(alert: alert))
                        .toList(),
                  );
                },
              ),
            ),

            SliverToBoxAdapter(
              child: FutureBuilder<WeatherInfo>(
                future: _weatherFuture,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }

                  if (snapshot.hasError || snapshot.data == null) {
                    return const _EmptyCard(text: 'Weather is unavailable.');
                  }

                  return _WeatherCard(weather: snapshot.data!);
                },
              ),
            ),

            const SliverToBoxAdapter(
              child: _SectionHeader(
                title: 'Deals ending soon',
                destination: LocalSavingsPage(),
              ),
            ),
            SliverToBoxAdapter(
              child: FutureBuilder<List<LocalDeal>>(
                future: _dealsFuture,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }

                  final deals = snapshot.data ?? const [];

                  if (deals.isEmpty) {
                    return const _EmptyCard(text: 'No deals available yet.');
                  }

                  return Column(
                    children: deals
                        .take(2)
                        .map((deal) => _DealCard(deal: deal))
                        .toList(),
                  );
                },
              ),
            ),

            const SliverToBoxAdapter(
              child: _SectionHeader(
                title: 'Dining & food',
                destination: WeatherForumPage(initialTabIndex: 1),
              ),
            ),
            SliverToBoxAdapter(
              child: StreamBuilder<List<Map<String, dynamic>>>(
                stream: Supabase.instance.client
                    .from('forumposts')
                    .stream(primaryKey: ['id'])
                    .eq('status', 'visible')
                    .eq('category', 'dining')
                    .order('created_at', ascending: false),
                builder: (context, postSnapshot) {
                  return FutureBuilder<List<DiningNewsItem>>(
                    future: _diningNewsFuture,
                    builder: (context, newsSnapshot) {
                      final waiting =
                          postSnapshot.connectionState ==
                              ConnectionState.waiting &&
                          newsSnapshot.connectionState ==
                              ConnectionState.waiting;
                      if (waiting) {
                        return const Padding(
                          padding: EdgeInsets.all(24),
                          child: Center(child: CircularProgressIndicator()),
                        );
                      }

                      final combined = <({DateTime timestamp, Widget card})>[];

                      for (final post in postSnapshot.data ?? const []) {
                        final title = (post['title'] ?? '').toString().trim();
                        final neighbourhood = (post['neighbourhood'] ?? '')
                            .toString()
                            .trim();
                        final createdAt = DateTime.tryParse(
                          (post['created_at'] ?? '').toString(),
                        );

                        combined.add((
                          timestamp:
                              createdAt?.toUtc() ??
                              DateTime.fromMillisecondsSinceEpoch(
                                0,
                                isUtc: true,
                              ),
                          card: _DiningCard(
                            title: title.isEmpty ? 'Dining update' : title,
                            location: neighbourhood.isEmpty
                                ? 'Calgary'
                                : neighbourhood,
                            timeAgo: _formatTimeAgo(createdAt),
                          ),
                        ));
                      }

                      for (final item in newsSnapshot.data ?? const []) {
                        combined.add((
                          timestamp:
                              item.publishedAt?.toUtc() ??
                              DateTime.fromMillisecondsSinceEpoch(
                                0,
                                isUtc: true,
                              ),
                          card: _DiningNewsCard(item: item),
                        ));
                      }

                      if (combined.isEmpty) {
                        return const _EmptyCard(
                          text: 'No dining & food posts yet.',
                        );
                      }

                      combined.sort(
                        (a, b) => b.timestamp.compareTo(a.timestamp),
                      );

                      return Column(
                        children: combined
                            .take(4)
                            .map((entry) => entry.card)
                            .toList(),
                      );
                    },
                  );
                },
              ),
            ),

            const SliverToBoxAdapter(
              child: _SectionHeader(
                title: 'Jobs & hiring',
                destination: JobListPage(),
              ),
            ),
            SliverToBoxAdapter(
              child: FutureBuilder<List<JobItem>>(
                future: _jobsFuture,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }

                  final jobs = snapshot.data ?? const [];

                  if (jobs.isEmpty) {
                    return const _EmptyCard(
                      text: 'No job openings available yet.',
                    );
                  }

                  return Column(
                    children: jobs.take(3).map((job) {
                      final payParts = <String>[
                        if (job.salary.trim().isNotEmpty) job.salary.trim(),
                        if (job.type.trim().isNotEmpty) job.type.trim(),
                      ];
                      return _JobCard(
                        title: job.title,
                        company: job.company.trim().isEmpty
                            ? 'Local employer'
                            : job.company.trim(),
                        location: job.location.trim().isEmpty
                            ? 'Calgary'
                            : job.location.trim(),
                        pay: payParts.isEmpty
                            ? 'See details'
                            : payParts.join(' · '),
                      );
                    }).toList(),
                  );
                },
              ),
            ),

            const SliverToBoxAdapter(
              child: _SectionHeader(
                title: 'Events this week',
                destination: WeatherForumPage(),
              ),
            ),
            const SliverToBoxAdapter(
              child: _EventCard(
                title: 'U/D Night Market',
                dateText: 'Wed, Nov 26',
                location: 'Calgary',
                isFree: true,
              ),
            ),

            const SliverToBoxAdapter(
              child: _SectionHeader(title: 'Trusted nearby services'),
            ),
            SliverToBoxAdapter(
              child: FutureBuilder<List<ServiceProvider>>(
                future: _providersFuture,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }

                  final providers = snapshot.data ?? const [];

                  if (providers.isEmpty) {
                    return const _EmptyCard(
                      text: 'No nearby service providers yet.',
                    );
                  }

                  return Column(
                    children: providers
                        .take(2)
                        .map((provider) => _ProviderCard(provider: provider))
                        .toList(),
                  );
                },
              ),
            ),

            const SliverPadding(padding: EdgeInsets.only(bottom: 96)),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openPostSheet,
        label: const Text('Post / Request'),
        icon: const Icon(Icons.add),
      ),
      bottomNavigationBar: _HomeBottomNav(
        selectedIndex: _selectedIndex,
        onSelected: _onTabSelected,
      ),
    );
  }
}

class _HomeBottomNav extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  const _HomeBottomNav({required this.selectedIndex, required this.onSelected});

  @override
  Widget build(BuildContext context) {
    const teal = Color(0xFF0C7A6C);
    const grey = Color(0xFF475467);

    return NavigationBarTheme(
      data: NavigationBarThemeData(
        height: 92,
        backgroundColor: Colors.white,
        indicatorColor: const Color(0xFFA8D9D2),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(size: 34, color: selected ? teal : grey);
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 15,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
            color: selected ? teal : grey,
          );
        }),
      ),
      child: NavigationBar(
        selectedIndex: selectedIndex,
        onDestinationSelected: onSelected,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Home',
          ),
          NavigationDestination(icon: Icon(Icons.search), label: 'Explore'),
          NavigationDestination(
            icon: Icon(Icons.add_circle_outline),
            selectedIcon: Icon(Icons.add_circle),
            label: 'Post',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_month_outlined),
            selectedIcon: Icon(Icons.calendar_month),
            label: 'Bookings',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}

class _CommunityHeader extends StatelessWidget {
  final String communityName;
  final String sector;
  final VoidCallback onChange;

  const _CommunityHeader({
    required this.communityName,
    required this.sector,
    required this.onChange,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  communityName,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(sector),
              ],
            ),
          ),
          TextButton(
            onPressed: onChange,
            style: TextButton.styleFrom(
              minimumSize: const Size(72, 52),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              textStyle: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            child: const Text('Change'),
          ),
        ],
      ),
    );
  }
}

class _HomeSearchBar extends StatelessWidget {
  const _HomeSearchBar();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: TextField(
        readOnly: true,
        onTap: () {},
        decoration: const InputDecoration(
          hintText: 'Search services, deals, dining, jobs, events…',
          prefixIcon: Icon(Icons.search),
          border: OutlineInputBorder(),
        ),
      ),
    );
  }
}

String _tempLabel(String raw) {
  final value = raw.trim();

  if (value.isEmpty || value == 'N/A') {
    return '–';
  }

  return '$value°C';
}

class _StatusTiles extends StatelessWidget {
  final Future<WeatherInfo> weatherFuture;
  final Future<List<TrafficAlert>> trafficFuture;
  final Future<int?> dealCountFuture;

  const _StatusTiles({
    required this.weatherFuture,
    required this.trafficFuture,
    required this.dealCountFuture,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: FutureBuilder<WeatherInfo>(
              future: weatherFuture,
              builder: (context, snapshot) {
                final weather = snapshot.data;
                final waiting =
                    snapshot.connectionState == ConnectionState.waiting;
                final activeWarning =
                    weather != null && weather.warnings.isNotEmpty
                    ? weather.warnings.first
                    : null;
                final warningPalette = activeWarning != null
                    ? weatherWarningPalette(activeWarning)
                    : null;

                return _StatusTile(
                  icon: weather == null
                      ? Icons.wb_cloudy
                      : WeatherService.getWeatherIcon(weather.condition),
                  title: waiting
                      ? '…'
                      : weather == null
                      ? '–'
                      : _tempLabel(weather.temp),
                  subtitle: weather?.condition ?? 'Weather',
                  color: Colors.orange,
                  borderColor: warningPalette?.border,
                  alertIcon: warningPalette?.icon,
                  alertIconColor: warningPalette?.fg,
                  alertBgColor: warningPalette?.bg,
                  onAlertTap: activeWarning != null
                      ? () => showWeatherWarningDetails(context, activeWarning)
                      : null,
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const WeatherForecastPage(),
                      ),
                    );
                  },
                );
              },
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: FutureBuilder<List<TrafficAlert>>(
              future: trafficFuture,
              builder: (context, snapshot) {
                final waiting =
                    snapshot.connectionState == ConnectionState.waiting;

                return _StatusTile(
                  icon: Icons.traffic,
                  title: waiting
                      ? '…'
                      : snapshot.hasError
                      ? '–'
                      : '${snapshot.data?.length ?? 0}',
                  subtitle: 'Traffic alerts',
                  color: Colors.red,
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const TrafficPage()),
                    );
                  },
                );
              },
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: FutureBuilder<int?>(
              future: dealCountFuture,
              builder: (context, snapshot) {
                final waiting =
                    snapshot.connectionState == ConnectionState.waiting;

                return _StatusTile(
                  icon: Icons.local_offer,
                  title: waiting
                      ? '…'
                      : snapshot.data == null
                      ? '–'
                      : '${snapshot.data}',
                  subtitle: 'Deals',
                  color: Colors.green,
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const LocalSavingsPage(),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;
  final Color? borderColor;
  final IconData? alertIcon;
  final Color? alertIconColor;
  final Color? alertBgColor;
  final VoidCallback? onAlertTap;

  const _StatusTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
    this.borderColor,
    this.alertIcon,
    this.alertIconColor,
    this.alertBgColor,
    this.onAlertTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      shape: borderColor != null
          ? RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: borderColor!, width: 1.5),
            )
          : null,
      child: Stack(
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: onTap,
            child: SizedBox(
              width: double.infinity,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: [
                    Icon(icon, color: color),
                    const SizedBox(height: 4),
                    Text(title, style: Theme.of(context).textTheme.titleMedium),
                    Text(
                      subtitle,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (alertIcon != null && onAlertTap != null)
            Positioned(
              top: 4,
              right: 4,
              child: Tooltip(
                message: 'Tap for weather alert details',
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: onAlertTap,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: alertBgColor ?? const Color(0xFFFFF8E1),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: borderColor ?? const Color(0xFFF9A825),
                      ),
                    ),
                    child: Icon(
                      alertIcon,
                      size: 16,
                      color: alertIconColor ?? const Color(0xFF795500),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final Widget? destination;

  const _SectionHeader({required this.title, this.destination});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
          ),
          if (destination != null)
            TextButton(
              onPressed: () {
                Navigator.of(
                  context,
                ).push(MaterialPageRoute(builder: (_) => destination!));
              },
              child: const Text('See all'),
            ),
        ],
      ),
    );
  }
}

class _TrafficCard extends StatelessWidget {
  final TrafficAlert alert;

  const _TrafficCard({required this.alert});

  @override
  Widget build(BuildContext context) {
    final distance = alert.distanceFromCommunityKm;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: ListTile(
        leading: const Icon(Icons.traffic, color: Colors.red),
        title: Text(alert.title),
        subtitle: Text(
          distance == null
              ? alert.description
              : '${alert.description}\n${distance.toStringAsFixed(1)} km away',
        ),
        isThreeLine: distance != null,
        trailing: const Icon(Icons.chevron_right),
        onTap: () {
          Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (_) => const TrafficPage()));
        },
      ),
    );
  }
}

class _WeatherCard extends StatelessWidget {
  final WeatherInfo weather;

  const _WeatherCard({required this.weather});

  String? _tempOf(dynamic period, String expectedClass) {
    if (period is! Map) return null;

    final tempClass = period['tempClass']?.toString().toLowerCase() ?? '';
    final temp = period['temp']?.toString() ?? '';

    if (temp.isEmpty || tempClass != expectedClass) return null;

    return temp;
  }

  String _rangeText() {
    if (weather.multiDayGrouped.isEmpty) {
      return 'Forecast unavailable';
    }

    final today = weather.multiDayGrouped.first.value;
    final high = _tempOf(today['day'], 'high');
    final low = _tempOf(today['night'], 'low');

    final parts = <String>[
      if (high != null) 'High $high',
      if (low != null) 'Low $low',
    ];

    return parts.isEmpty ? 'Forecast unavailable' : parts.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final upcoming = <Map<String, String>>[
      for (final index in [0, 3, 6])
        if (index < weather.hourly.length) weather.hourly[index],
    ];
    final activeWarning = weather.warnings.isNotEmpty
        ? weather.warnings.first
        : null;
    final warningPalette = activeWarning != null
        ? weatherWarningPalette(activeWarning)
        : null;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      shape: warningPalette != null
          ? RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: warningPalette.border, width: 1.5),
            )
          : null,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const WeatherForecastPage()),
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (activeWarning != null && warningPalette != null) ...[
                Material(
                  color: warningPalette.bg,
                  borderRadius: BorderRadius.circular(8),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () =>
                        showWeatherWarningDetails(context, activeWarning),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: warningPalette.border,
                          width: 1.2,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            warningPalette.icon,
                            size: 18,
                            color: warningPalette.fg,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              activeWarning['title'] ?? 'Weather Alert',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: warningPalette.fg,
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                          ),
                          Icon(
                            Icons.chevron_right,
                            size: 18,
                            color: warningPalette.fg,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
              ],
              Row(
                children: [
                  Icon(
                    WeatherService.getWeatherIcon(weather.condition),
                    color: Colors.orange,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${_tempLabel(weather.temp)} · ${weather.condition}',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(_rangeText()),
              if (weather.wind != 'N/A') Text('Wind ${weather.wind}'),
              if (upcoming.isNotEmpty) ...[
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: upcoming
                      .map(
                        (hour) => _WeatherPeriod(
                          label: hour['time'] ?? '',
                          value: hour['temp'] ?? '',
                        ),
                      )
                      .toList(),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _WeatherPeriod extends StatelessWidget {
  final String label;
  final String value;

  const _WeatherPeriod({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(label),
        const SizedBox(height: 4),
        Text(value, style: Theme.of(context).textTheme.titleMedium),
      ],
    );
  }
}

class _DealCard extends StatelessWidget {
  final LocalDeal deal;

  const _DealCard({required this.deal});

  @override
  Widget build(BuildContext context) {
    final hasDistance = deal.distanceKm > 0;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: ListTile(
        leading: const Icon(Icons.local_offer, color: Colors.green),
        title: Text(deal.title),
        subtitle: Text(
          hasDistance
              ? '${deal.businessName} · ${deal.description}\n'
                    '${deal.distanceKm.toStringAsFixed(1)} km away'
              : '${deal.businessName} · ${deal.description}',
        ),
        isThreeLine: hasDistance,
        trailing: const Icon(Icons.chevron_right),
        onTap: () {
          Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (_) => const LocalSavingsPage()));
        },
      ),
    );
  }
}

String _formatTimeAgo(DateTime? timestamp) {
  if (timestamp == null) return '';
  final diff = DateTime.now().difference(timestamp.toLocal());
  if (diff.inMinutes < 1) return 'Just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
  if (diff.inHours < 24) return '${diff.inHours}h ago';
  if (diff.inDays < 7) return '${diff.inDays}d ago';
  final local = timestamp.toLocal();
  return '${local.month}/${local.day}/${local.year}';
}

class _DiningCard extends StatelessWidget {
  final String title;
  final String location;
  final String timeAgo;

  const _DiningCard({
    required this.title,
    required this.location,
    required this.timeAgo,
  });

  @override
  Widget build(BuildContext context) {
    final subtitleParts = <String>[location, if (timeAgo.isNotEmpty) timeAgo];

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: ListTile(
        leading: const Icon(Icons.restaurant, color: Colors.deepOrange),
        title: Text(title),
        subtitle: Text(subtitleParts.join(' · ')),
        trailing: const Icon(Icons.chevron_right),
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => const WeatherForumPage(initialTabIndex: 1),
            ),
          );
        },
      ),
    );
  }
}

class _DiningNewsCard extends StatelessWidget {
  final DiningNewsItem item;

  const _DiningNewsCard({required this.item});

  Future<void> _openArticle(BuildContext context) async {
    final uri = Uri.tryParse(item.link);
    if (uri == null) return;

    await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
      webOnlyWindowName: '_blank',
    );
  }

  @override
  Widget build(BuildContext context) {
    final timeAgo = _formatTimeAgo(item.publishedAt);
    final subtitleParts = <String>[
      item.source,
      if (timeAgo.isNotEmpty) timeAgo,
    ];

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: ListTile(
        leading: const Icon(Icons.article_outlined, color: Colors.deepOrange),
        title: Text(item.title),
        subtitle: Text(subtitleParts.join(' · ')),
        trailing: const Icon(Icons.open_in_new, size: 18),
        onTap: () => _openArticle(context),
      ),
    );
  }
}

class _JobCard extends StatelessWidget {
  final String title;
  final String company;
  final String location;
  final String pay;

  const _JobCard({
    required this.title,
    required this.company,
    required this.location,
    required this.pay,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: ListTile(
        leading: const Icon(Icons.work, color: Colors.blue),
        title: Text(title),
        subtitle: Text('$company · $location\n$pay'),
        isThreeLine: true,
        trailing: const Icon(Icons.chevron_right),
        onTap: () {
          Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (_) => const JobListPage()));
        },
      ),
    );
  }
}

class _EventCard extends StatelessWidget {
  final String title;
  final String dateText;
  final String location;
  final bool isFree;

  const _EventCard({
    required this.title,
    required this.dateText,
    required this.location,
    required this.isFree,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: ListTile(
        leading: const Icon(Icons.event, color: Colors.purple),
        title: Text(title),
        subtitle: Text('$dateText · $location'),
        trailing: Chip(label: Text(isFree ? 'Free' : 'Paid')),
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => const WeatherForumPage(initialTabIndex: 1),
            ),
          );
        },
      ),
    );
  }
}

class _ProviderCard extends StatelessWidget {
  final ServiceProvider provider;

  const _ProviderCard({required this.provider});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: ListTile(
        leading: const Icon(Icons.handyman, color: Colors.teal),
        title: Text(provider.name),
        subtitle: Text(
          '${provider.category} · ${provider.rating.toStringAsFixed(1)} ★ '
          '(${provider.reviewCount} reviews)\n'
          '${provider.distanceKm.toStringAsFixed(1)} km away',
        ),
        isThreeLine: true,
        trailing: FilledButton(
          onPressed: () {
            Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const ServicesBookingPage()),
            );
          },
          child: const Text('Book'),
        ),
      ),
    );
  }
}

class _EmptyCard extends StatelessWidget {
  final String text;

  const _EmptyCard({required this.text});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Padding(padding: const EdgeInsets.all(16), child: Text(text)),
    );
  }
}

class _PostActionSheet extends StatelessWidget {
  const _PostActionSheet();

  @override
  Widget build(BuildContext context) {
    const actions = [
      ('Request a service', Icons.handyman),
      ('Create community post', Icons.campaign),
      ('Share a deal', Icons.local_offer),
      ('Recommend a restaurant', Icons.restaurant),
      ('Post a job', Icons.work),
      ('Create an event', Icons.event),
    ];

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'What would you like to do?',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 16),
            ...actions.map(
              (action) => ListTile(
                leading: Icon(action.$2),
                title: Text(action.$1),
                onTap: () => Navigator.pop(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
