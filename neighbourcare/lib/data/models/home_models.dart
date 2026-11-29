class Community {
  final String id;
  final String name;
  final String sector;

  const Community({
    required this.id,
    required this.name,
    required this.sector,
  });
}

class TrafficAlert {
  final String id;
  final String title;
  final String description;
  final String severity;
  final DateTime updatedAt;
  final String source;
  final double? distanceFromCommunityKm;

  const TrafficAlert({
    required this.id,
    required this.title,
    required this.description,
    required this.severity,
    required this.updatedAt,
    required this.source,
    this.distanceFromCommunityKm,
  });
}

class LocalDeal {
  final String id;
  final String title;
  final String businessName;
  final String description;
  final double? price;
  final DateTime? endsAt;
  final double distanceKm;
  final String imageUrl;

  const LocalDeal({
    required this.id,
    required this.title,
    required this.businessName,
    required this.description,
    this.price,
    this.endsAt,
    required this.distanceKm,
    required this.imageUrl,
  });
}

class DiningPost {
  final String id;
  final String title;
  final String author;
  final DateTime postedAt;
  final int likes;
  final int comments;
  final String imageUrl;

  const DiningPost({
    required this.id,
    required this.title,
    required this.author,
    required this.postedAt,
    required this.likes,
    required this.comments,
    required this.imageUrl,
  });
}

class JobPost {
  final String id;
  final String title;
  final String company;
  final String location;
  final String pay;
  final DateTime postedAt;

  const JobPost({
    required this.id,
    required this.title,
    required this.company,
    required this.location,
    required this.pay,
    required this.postedAt,
  });
}

class CommunityEvent {
  final String id;
  final String title;
  final DateTime startsAt;
  final String location;
  final bool isFree;

  const CommunityEvent({
    required this.id,
    required this.title,
    required this.startsAt,
    required this.location,
    required this.isFree,
  });
}

class ServiceProvider {
  final String id;
  final String name;
  final String category;
  final double rating;
  final int reviewCount;
  final double distanceKm;
  final bool isVerified;

  const ServiceProvider({
    required this.id,
    required this.name,
    required this.category,
    required this.rating,
    required this.reviewCount,
    required this.distanceKm,
    required this.isVerified,
  });
}