import 'package:flutter/material.dart';

import '../../data/models/home_models.dart';
import '../../data/repositories/home_repository.dart';
import 'widgets/community_header.dart';
import 'widgets/search_bar.dart';
import 'widgets/status_tiles.dart';
import 'widgets/category_chips.dart';
import 'widgets/traffic_card.dart';
import 'widgets/weather_card.dart';
import 'widgets/deal_card.dart';
import 'widgets/dining_card.dart';
import 'widgets/job_card.dart';
import 'widgets/event_card.dart';
import 'widgets/provider_card.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repository = HomeRepository();

    return Scaffold(
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            const SliverToBoxAdapter(
              child: CommunityHeader(
                communityName: 'Skyview Ranch',
                sector: 'NE Calgary',
              ),
            ),
            const SliverToBoxAdapter(child: HomeSearchBar()),
            const SliverToBoxAdapter(child: StatusTiles()),
            const SliverToBoxAdapter(child: CategoryChips()),

            const SliverToBoxAdapter(
              child: SectionHeader(title: 'Traffic near you'),
            ),
            SliverToBoxAdapter(
              child: FutureBuilder<List<TrafficAlert>>(
                future: repository.getTrafficAlerts(),
                builder: (context, snapshot) {
                  if (!snapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  return Column(
                    children: snapshot.data!
                        .take(2)
                        .map((alert) => TrafficCard(alert: alert))
                        .toList(),
                  );
                },
              ),
            ),

            const SliverToBoxAdapter(child: WeatherCard()),

            const SliverToBoxAdapter(
              child: SectionHeader(title: 'Deals ending soon'),
            ),
            SliverToBoxAdapter(
              child: FutureBuilder<List<LocalDeal>>(
                future: repository.getDeals(),
                builder: (context, snapshot) {
                  if (!snapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  return Column(
                    children: snapshot.data!
                        .take(2)
                        .map((deal) => DealCard(deal: deal))
                        .toList(),
                  );
                },
              ),
            ),

            const SliverToBoxAdapter(
              child: SectionHeader(title: 'Dining & food'),
            ),
            const SliverToBoxAdapter(
              child: DiningCard(
                title: 'New Cantonese restaurant opened in NE Calgary',
                author: 'Community',
                timeAgo: '2 hours ago',
                likes: 18,
                comments: 6,
              ),
            ),

            const SliverToBoxAdapter(
              child: SectionHeader(title: 'Jobs & hiring'),
            ),
            const SliverToBoxAdapter(
              child: JobCard(
                title: 'Weekend delivery driver',
                company: 'Local delivery company',
                location: 'NE Calgary',
                pay: 'Flexible schedule',
              ),
            ),

            const SliverToBoxAdapter(
              child: SectionHeader(title: 'Events this week'),
            ),
            const SliverToBoxAdapter(
              child: EventCard(
                title: 'U/D Night Market',
                dateText: 'Wed, Nov 26',
                location: 'Calgary',
                isFree: true,
              ),
            ),

            const SliverToBoxAdapter(
              child: SectionHeader(title: 'Trusted nearby services'),
            ),
            SliverToBoxAdapter(
              child: FutureBuilder<List<ServiceProvider>>(
                future: repository.getNearbyProviders(),
                builder: (context, snapshot) {
                  if (!snapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  return Column(
                    children: snapshot.data!
                        .take(2)
                        .map((provider) => ProviderCard(provider: provider))
                        .toList(),
                  );
                },
              ),
            ),

            const SliverPadding(
              padding: EdgeInsets.only(bottom: 96),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          showModalBottomSheet(
            context: context,
            builder: (_) => const PostActionSheet(),
          );
        },
        label: const Text('Post / Request'),
        icon: const Icon(Icons.add),
      ),
    );
  }
}

class SectionHeader extends StatelessWidget {
  final String title;

  const SectionHeader({super.key, required this.title});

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
          TextButton(
            onPressed: () {},
            child: const Text('See all'),
          ),
        ],
      ),
    );
  }
}

class PostActionSheet extends StatelessWidget {
  const PostActionSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final actions = [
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