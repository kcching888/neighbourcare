import '../models/home_models.dart';
import '../../services/traffic_service.dart';

class HomeRepository {
  final TrafficService _trafficService = TrafficService();

  Future<List<TrafficAlert>> getTrafficAlerts() async {
    final incidents = await _trafficService.fetchCurrentIncidents();

    return incidents.map((incident) {
      final updatedAt = incident.modifiedDateTime ??
          incident.startDateTime ??
          DateTime.now();

      final severity = _estimateSeverity(incident);

      return TrafficAlert(
        id: _createIncidentId(incident),
        title: incident.incidentInfo.isNotEmpty
            ? incident.incidentInfo
            : 'Traffic incident',
        description: _buildDescription(incident),
        severity: severity,
        updatedAt: updatedAt,
        source: 'City of Calgary',
      );
    }).toList();
  }

  Future<List<LocalDeal>> getDeals() async {
    await Future.delayed(const Duration(milliseconds: 300));

    return const [
      LocalDeal(
        id: 'deal-1',
        title: 'Thai jasmine rice 18 lb',
        businessName: 'T&T Supermarket',
        description: 'Flyer special',
        price: 16.97,
        distanceKm: 2.4,
        imageUrl: '',
      ),
      LocalDeal(
        id: 'deal-2',
        title: '20% off lunch',
        businessName: 'Local Restaurant',
        description: 'Monday to Friday',
        distanceKm: 1.2,
        imageUrl: '',
      ),
    ];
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