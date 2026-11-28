import '../models/home_models.dart';

class HomeRepository {
  Future<List<TrafficAlert>> getTrafficAlerts() async {
    await Future.delayed(const Duration(milliseconds: 300));

    final now = DateTime.now();

    return [
      TrafficAlert(
        id: 'traffic-1',
        title: 'Deerfoot Tr S at Memorial Dr',
        description: 'Collision · right lane closed',
        severity: 'high',
        updatedAt: now.subtract(const Duration(minutes: 8)),
        source: 'City of Calgary',
      ),
      TrafficAlert(
        id: 'traffic-2',
        title: 'Crowchild Tr NW',
        description: 'Construction · reduced speed',
        severity: 'medium',
        updatedAt: now.subtract(const Duration(hours: 1)),
        source: 'City of Calgary',
      ),
    ];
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
}