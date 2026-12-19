class UserAddress {
  final String id;
  final String label;
  final String recipientName;
  final String phone;
  final String addressLine;
  final String? district;
  final String city;
  final String province;
  final String? postalCode;
  final int? rajaOngkirLocationId;
  final double? latitude;
  final double? longitude;
  final bool isDefault;

  const UserAddress({
    required this.id,
    required this.label,
    required this.recipientName,
    required this.phone,
    required this.addressLine,
    required this.district,
    required this.city,
    required this.province,
    required this.postalCode,
    required this.rajaOngkirLocationId,
    required this.latitude,
    required this.longitude,
    required this.isDefault,
  });

  UserAddress copyWith({bool? isDefault}) {
    return UserAddress(
      id: id,
      label: label,
      recipientName: recipientName,
      phone: phone,
      addressLine: addressLine,
      district: district,
      city: city,
      province: province,
      postalCode: postalCode,
      rajaOngkirLocationId: rajaOngkirLocationId,
      latitude: latitude,
      longitude: longitude,
      isDefault: isDefault ?? this.isDefault,
    );
  }

  factory UserAddress.fromJson(Map<String, dynamic> json) {
    return UserAddress(
      id: '${json['id'] ?? ''}',
      label: '${json['label'] ?? 'Utama'}',
      recipientName: '${json['recipient_name'] ?? ''}',
      phone: '${json['phone'] ?? ''}',
      addressLine: '${json['address_line'] ?? ''}',
      district: _stringOrNull(json['district']),
      city: '${json['city'] ?? ''}',
      province: '${json['province'] ?? ''}',
      postalCode: _stringOrNull(json['postal_code']),
      rajaOngkirLocationId: _intOrNull(json['rajaongkir_location_id']),
      latitude: _doubleOrNull(json['latitude']),
      longitude: _doubleOrNull(json['longitude']),
      isDefault: json['is_default'] as bool? ?? false,
    );
  }

  static String? _stringOrNull(dynamic value) {
    if (value == null) return null;
    final text = '$value'.trim();
    return text.isEmpty ? null : text;
  }

  static int? _intOrNull(dynamic value) {
    if (value is int) return value;
    return int.tryParse('$value');
  }

  static double? _doubleOrNull(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse('$value');
  }
}
