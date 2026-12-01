import 'package:flutter/material.dart';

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
import '../../services/local_savings_service.dart' as savings;
import '../../services/weather_service.dart';
import '../../utils/weather_colors.dart';
import '../../widgets/community_picker_dialog.dart';
import '../../widgets/app_settings_sheet.dart';
import '../../widgets/app_logo.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final HomeRepository _repository = HomeRepository();
  final CommunityService _communityService = CommunityService();
  final WeatherService _weatherService = WeatherService();
  final savings.LocalSavingsService _savingsService =
      savings.LocalSavingsService();

  int _selectedIndex = 0;

  List<CommunityLocation> _communities = [];
  CommunityLocation? _community;

  late Future<List<TrafficAlert>> _trafficFuture;
  late Future<List<LocalDeal>> _dealsFuture;
  late Future<List<ServiceProvider>> _providersFuture;
  late Future<WeatherInfo> _weatherFuture;
  late Future<int?> _dealCountFuture;

  @override
  void initState() {
    super.initState();
    _trafficFuture = _repository.getTrafficAlerts();
    _dealsFuture = _repository.getDeals();
    _providersFuture = _repository.getNearbyProviders();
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

      final saved =
          communities.where((c) => c.code == savedCode).firstOrNull;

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
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const DiscoverCalgaryPage()),
      );
    } else if (index == 2) {
      _openPostSheet();
    } else if (index == 3) {
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const ServicesBookingPage()),
      );
    } else if (index == 4) {
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const ClientProfilePage()),
      );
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
            appBar: BrandedAppBar(
        title: 'NeighbourCare',
        actions: [
          IconButton(
            onPressed: () {},
            icon: const Icon(Icons.notifications_outlined),
          ),
          IconButton(
            onPressed: () => showAppSettingsSheet(context),
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      ),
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
            const SliverToBoxAdapter(child: _CategoryChips()),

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
                        .take(2)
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
                destination: WeatherForumPage(),
              ),
            ),
            const SliverToBoxAdapter(
              child: _DiningCard(
                title: 'New Cantonese restaurant opened in NE Calgary',
                author: 'Community',
                timeAgo: '2 hours ago',
                likes: 18,
                comments: 6,
              ),
            ),

            const SliverToBoxAdapter(
              child: _SectionHeader(
                title: 'Jobs & hiring',
                destination: JobListPage(),
              ),
            ),
            const SliverToBoxAdapter(
              child: _JobCard(
                title: 'Weekend delivery driver',
                company: 'Local delivery company',
                location: 'NE Calgary',
                pay: 'Flexible schedule',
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
              child: _SectionHeader(
                title: 'Trusted nearby services',
              ),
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
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: _onTabSelected,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.search),
            label: 'Explore',
          ),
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
          TextButton(onPressed: onChange, child: const Text('Change')),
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
                  color: weather == null
                      ? Colors.grey
                      : weatherIconColor(weather.condition),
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
                      MaterialPageRoute(
                        builder: (_) => const TrafficPage(),
                      ),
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

  const _StatusTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              Icon(icon, color: color),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  title,
                  maxLines: 1,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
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
    );
  }
}

class _CategoryChips extends StatelessWidget {
  const _CategoryChips();

  @override
  Widget build(BuildContext context) {
    const categories = [
      'All',
      'Traffic',
      'Weather',
      'Deals',
      'Dining',
      'Jobs',
      'Events',
      'Community',
      'Services',
    ];

    return SizedBox(
      height: 48,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        scrollDirection: Axis.horizontal,
        itemCount: categories.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          return ChoiceChip(
            label: Text(categories[index]),
            selected: index == 0,
            onSelected: (_) {},
          );
        },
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
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
          ),
          if (destination != null)
            TextButton(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => destination!),
                );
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
          Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const TrafficPage()),
          );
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

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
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
              Row(
                children: [
                  Icon(
                    WeatherService.getWeatherIcon(weather.condition),
                    color: weatherIconColor(weather.condition),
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
          Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const LocalSavingsPage()),
          );
        },
      ),
    );
  }
}

class _DiningCard extends StatelessWidget {
  final String title;
  final String author;
  final String timeAgo;
  final int likes;
  final int comments;

  const _DiningCard({
    required this.title,
    required this.author,
    required this.timeAgo,
    required this.likes,
    required this.comments,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: ListTile(
        leading: const Icon(Icons.restaurant, color: Colors.deepOrange),
        title: Text(title),
        subtitle: Text(
          '$author · $timeAgo · $likes likes · $comments comments',
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const WeatherForumPage()),
          );
        },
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
          Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const JobListPage()),
          );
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
            MaterialPageRoute(builder: (_) => const WeatherForumPage()),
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
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Text(text),
      ),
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