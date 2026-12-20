enum TrackingStatus { pending, inTransit, delivered, exception, unknown }

class TrackingRequest {
  final String courierCode;
  final String awb;

  const TrackingRequest({required this.courierCode, required this.awb});

  bool get isValid {
    return RegExp(
          r'^[a-z0-9_-]{2,20}$',
          caseSensitive: false,
        ).hasMatch(courierCode) &&
        RegExp(r'^[A-Za-z0-9-]{4,40}$').hasMatch(awb);
  }
}

class TrackingResult {
  final TrackingStatus status;
  final String label;
  final DateTime? occurredAt;

  const TrackingResult({
    required this.status,
    required this.label,
    this.occurredAt,
  });
}

abstract interface class TrackingAdapter {
  Future<TrackingResult> lookup(TrackingRequest request);
}

class UnavailableTrackingAdapter implements TrackingAdapter {
  const UnavailableTrackingAdapter();

  @override
  Future<TrackingResult> lookup(TrackingRequest request) {
    throw StateError(
      'Pelacakan belum diaktifkan. Tidak ada request provider yang dikirim.',
    );
  }
}
