class CheckoutStore {
  final String id;
  final String name;
  final String district;
  final String city;
  final String province;
  final String addressLine;
  final int? rajaOngkirLocationId;
  final int packingWeightGrams;

  const CheckoutStore({
    required this.id,
    required this.name,
    required this.district,
    required this.city,
    required this.province,
    required this.addressLine,
    required this.rajaOngkirLocationId,
    required this.packingWeightGrams,
  });

  factory CheckoutStore.fromJson(Map<String, dynamic> json) {
    return CheckoutStore(
      id: '${json['id'] ?? ''}',
      name: '${json['name'] ?? ''}'.trim(),
      district: '${json['district'] ?? ''}'.trim(),
      city: '${json['city'] ?? ''}'.trim(),
      province: '${json['province'] ?? ''}'.trim(),
      addressLine: '${json['address_line'] ?? ''}'.trim(),
      rajaOngkirLocationId: _parseInt(json['rajaongkir_location_id']),
      packingWeightGrams: _parseInt(json['packing_weight_grams']) ?? 0,
    );
  }

  bool get isUsable =>
      id.trim().isNotEmpty &&
      name.trim().isNotEmpty &&
      (rajaOngkirLocationId ?? 0) > 0;

  String get locationLabel {
    final parts = [
      district,
      city,
      province,
    ].where((value) => value.trim().isNotEmpty).toList(growable: false);
    return parts.join(', ');
  }
}

int? _parseInt(dynamic value) {
  if (value is int) return value;
  return int.tryParse('$value');
}
