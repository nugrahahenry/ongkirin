import 'dart:collection';

import 'location_reference.dart';
import 'shipping_option.dart';

class CalculationSnapshot {
  final LocationReference origin;
  final LocationReference destination;
  final int weightGrams;
  final String courierCode;
  final List<ShippingOption> options;
  final DateTime createdAt;

  CalculationSnapshot({
    required this.origin,
    required this.destination,
    required this.weightGrams,
    required this.courierCode,
    required Iterable<ShippingOption> options,
    DateTime? createdAt,
  }) : options = UnmodifiableListView(options.toList(growable: false)),
       createdAt = createdAt ?? DateTime.now();
}
