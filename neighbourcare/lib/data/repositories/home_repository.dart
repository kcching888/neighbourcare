import '../models/home_models.dart';
import '../../services/community_service.dart';
import '../../services/local_savings_service.dart' as savings;
import '../../services/traffic_service.dart';

class HomeRepository {
  final TrafficService _trafficService = TrafficService();

  final savings.LocalSavingsService _localSavingsService =
      savings.LocalSavingsService();

  Future<List<TrafficAlert>> getTrafficAlerts({
    CommunityLocation? community,
  }) async {
    final incidents = List<TrafficIncident>.of(
      await _trafficService.fetchCurrentIncidents(),
    );

    double? distanceOf(TrafficIncident incident) {
      if (community == null ||
          incident.latitude == null ||
          incident.longitude == null) {
        return null;
      }

      return distanceKm(
        community.latitude,
        community.longitude,
        incident.latitude!,
        incident.longitude!,
      );
    }

    if (community != null) {
      incidents.sort((a, b) {
        final distanceA = distanceOf(a) ?? double.infinity;
        final distanceB = distanceOf(b) ?? double.infinity;
        return distanceA.compareTo(distanceB);
      });
    }

    return incidents.map((incident) {
      final updatedAt = incident.modifiedDateTime ??
          incident.startDateTime ??
          DateTime.now();

      return TrafficAlert(
        id: _createIncidentId(incident),
        title: incident.incidentInfo.isNotEmpty
            ? incident.incidentInfo
            : 'Traffic incident',
        description: _buildDescription(incident),
        severity: _estimateSeverity(incident),
        updatedAt: updatedAt,
        source: 'City of Calgary',
        distanceFromCommunityKm: distanceOf(incident),
      );
    }).toList();
  }

  Future<List<LocalDeal>> getDeals() async {
    final realDeals = await _localSavingsService.fetchDeals();

    final featuredDeals = realDeals
        .where((deal) => deal.hasVerifiedSavings)
        .take(2)
        .toList();

    return featuredDeals.map(_toHomeDeal).toList();
  }

  LocalDeal _toHomeDeal(savings.LocalDeal deal) {
    final descriptionParts = <String>[];

    if (deal.units.isNotEmpty) {
      descriptionParts.add(deal.units);
    }

    if (deal.offerDetails.isNotEmpty) {
      descriptionParts.add(deal.offerDetails);
    }

    if (deal.productDescription.isNotEmpty) {
      descriptionParts.add(deal.productDescription);
    }

    return LocalDeal(
      id: _createDealId(deal),
      title: deal.item,
      businessName: deal.store,
      description: descriptionParts.isEmpty
          ? deal.savingsLabel
          : descriptionParts.join(' · '),
      price: deal.salePrice,
      endsAt: deal.validUntil,
      distanceKm: 0,
      imageUrl: deal.imagePath,
    );
  }

  String _createDealId(savings.LocalDeal deal) {
    final key = [
      deal.store,
      deal.item,
      deal.salePrice?.toString() ?? '',
      deal.regularPrice?.toString() ?? '',
      deal.validUntil?.toIso8601String() ?? '',
    ].join('|');

    return key.hashCode.toString();
  }

  Future<List<ServiceProvider>> getNearbyProviders() async {
    await Future.delayed(const Duration(milliseconds: 300));

    return const [
      ServiceProvider(
        id: 'provider-1',
        name: 'Clean Home Services',
        category: 'House cleaning',
        rating: 4.9,
        reviewCount: 32,
        distanceKm: 1.8,
        isVerified: true,
      ),
      ServiceProvider(
        id: 'provider-2',
        name: 'GreenCare Lawn & Snow',
        category: 'Lawn care',
        rating: 4.8,
        reviewCount: 18,
        distanceKm: 3.1,
        isVerified: true,
      ),
    ];
  }

  String _buildDescription(TrafficIncident incident) {
    final parts = <String>[];

    if (incident.quadrant.isNotEmpty) {
      parts.add(incident.quadrant);
    }

    if (incident.description.isNotEmpty) {
      parts.add(incident.description);
    }

    if (parts.isEmpty) {
      return 'Traffic update from the City of Calgary.';
    }

    return parts.join(' · ');
  }

  String _estimateSeverity(TrafficIncident incident) {
    final text =
        '${incident.incidentInfo} ${incident.description}'.toLowerCase();

    if (text.contains('collision') ||
        text.contains('crash') ||
        text.contains('closure') ||
        text.contains('blocked')) {
      return 'high';
    }

    if (text.contains('construction') ||
        text.contains('maintenance') ||
        text.contains('delay')) {
      return 'medium';
    }

    return 'low';
  }

  String _createIncidentId(TrafficIncident incident) {
    final key = [
      incident.incidentInfo,
      incident.description,
      incident.quadrant,
      incident.startDateTime?.toIso8601String() ?? '',
      incident.modifiedDateTime?.toIso8601String() ?? '',
    ].join('|');

    return key.hashCode.toString();
  }
}