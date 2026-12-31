class LocationReference {
  final int id;
  final String name;
  final String hierarchyLabel;
  final String? subdistrictName;
  final String? districtName;
  final String? cityName;
  final String? provinceName;
  final String? postalCode;

  const LocationReference({
    required this.id,
    required this.name,
    required this.hierarchyLabel,
    this.subdistrictName,
    this.districtName,
    this.cityName,
    this.provinceName,
    this.postalCode,
  });

  factory LocationReference.fromJson(Map<String, dynamic> json) {
    final rawId =
        json['id'] ??
        json['subdistrict_id'] ??
        json['district_id'] ??
        json['city_id'] ??
        json['province_id'];
    final id = rawId is int ? rawId : int.tryParse('$rawId') ?? 0;
    final subdistrictName = _nullableText(json['subdistrict_name']);
    final districtName = _nullableText(json['district_name']);
    final cityName = _nullableText(json['city_name']);
    final provinceName = _nullableText(json['province_name']);
    final postal = _nullableText(json['zip_code'] ?? json['postal_code']);
    final name = _firstMeaningful([
      json['label'],
      json['name'],
      subdistrictName,
      districtName,
      cityName,
      'Lokasi',
    ]);
    final parts = <String>[];
    for (final raw in [subdistrictName, districtName, cityName, provinceName]) {
      if (raw != null && (parts.isEmpty || parts.last != raw)) parts.add(raw);
    }
    return LocationReference(
      id: id,
      name: name,
      hierarchyLabel: parts.isEmpty ? name : parts.join(', '),
      subdistrictName: subdistrictName,
      districtName: districtName,
      cityName: cityName,
      provinceName: provinceName,
      postalCode: postal != null && RegExp(r'^[0-9]{5}$').hasMatch(postal)
          ? postal
          : null,
    );
  }

  static String? _nullableText(Object? value) {
    if (value == null) return null;
    final text = '$value'.trim();
    return text.isEmpty || text == '-' ? null : text;
  }

  static String _firstMeaningful(Iterable<Object?> values) {
    for (final value in values) {
      if (value == null) continue;
      final text = '$value'.trim();
      if (text.isNotEmpty && text != '-') return text;
    }
    return 'Lokasi';
  }
}
