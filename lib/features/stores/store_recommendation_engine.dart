import 'dart:math' as math;

class StoreCandidate {
  final String id;
  final String name;
  final double latitude;
  final double longitude;
  final bool isVerified;

  const StoreCandidate({
    required this.id,
    required this.name,
    required this.latitude,
    required this.longitude,
    this.isVerified = false,
  });
}

class StoreRecommendation {
  final StoreCandidate store;
  final double distanceKm;

  const StoreRecommendation({required this.store, required this.distanceKm});

  String get distanceLabel =>
      '${distanceKm.toStringAsFixed(distanceKm < 10 ? 1 : 0)} km garis lurus';
}

class StoreRecommendationEngine {
  const StoreRecommendationEngine();

  List<StoreRecommendation> recommend({
    required Iterable<StoreCandidate> stores,
    required double? recipientLatitude,
    required double? recipientLongitude,
  }) {
    if (!_validCoordinate(recipientLatitude, recipientLongitude)) {
      return const [];
    }
    final results = stores
        .where(
          (store) =>
              store.isVerified &&
              _validCoordinate(store.latitude, store.longitude),
        )
        .map(
          (store) => StoreRecommendation(
            store: store,
            distanceKm: _haversineKm(
              recipientLatitude!,
              recipientLongitude!,
              store.latitude,
              store.longitude,
            ),
          ),
        )
        .toList();
    results.sort((first, second) {
      final distance = first.distanceKm.compareTo(second.distanceKm);
      return distance == 0
          ? first.store.id.compareTo(second.store.id)
          : distance;
    });
    return List<StoreRecommendation>.unmodifiable(results);
  }

  bool _validCoordinate(double? latitude, double? longitude) {
    return latitude != null &&
        longitude != null &&
        latitude.isFinite &&
        longitude.isFinite &&
        latitude >= -90 &&
        latitude <= 90 &&
        longitude >= -180 &&
        longitude <= 180;
  }

  double _haversineKm(
    double latitudeA,
    double longitudeA,
    double latitudeB,
    double longitudeB,
  ) {
    const earthRadiusKm = 6371.0088;
    final latitudeDelta = _radians(latitudeB - latitudeA);
    final longitudeDelta = _radians(longitudeB - longitudeA);
    final a =
        math.pow(math.sin(latitudeDelta / 2), 2) +
        math.cos(_radians(latitudeA)) *
            math.cos(_radians(latitudeB)) *
            math.pow(math.sin(longitudeDelta / 2), 2);
    return earthRadiusKm * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  }

  double _radians(double degrees) => degrees * math.pi / 180;
}
