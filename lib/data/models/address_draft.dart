import 'user_address.dart';

class AddressDraft {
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

  const AddressDraft({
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

  factory AddressDraft.fromAddress(UserAddress address) {
    return AddressDraft(
      label: address.label,
      recipientName: address.recipientName,
      phone: address.phone,
      addressLine: address.addressLine,
      district: address.district,
      city: address.city,
      province: address.province,
      postalCode: address.postalCode,
      rajaOngkirLocationId: address.rajaOngkirLocationId,
      latitude: address.latitude,
      longitude: address.longitude,
      isDefault: address.isDefault,
    );
  }

  List<String> get validationErrors {
    final errors = <String>[];
    final normalizedPhone = phone.replaceAll(RegExp(r'[\s()-]'), '');
    if (label.trim().isEmpty || label.trim().length > 50) {
      errors.add('Label alamat wajib diisi maksimal 50 karakter.');
    }
    if (recipientName.trim().isEmpty || recipientName.trim().length > 100) {
      errors.add('Nama penerima wajib diisi maksimal 100 karakter.');
    }
    if (!RegExp(r'^\+?[0-9]{7,15}$').hasMatch(normalizedPhone)) {
      errors.add('Nomor telepon harus berisi 7–15 digit.');
    }
    if (addressLine.trim().isEmpty || addressLine.trim().length > 500) {
      errors.add('Alamat jalan wajib diisi maksimal 500 karakter.');
    }
    if (city.trim().isEmpty || province.trim().isEmpty) {
      errors.add('Wilayah kota dan provinsi wajib dipilih.');
    }
    if (rajaOngkirLocationId != null && rajaOngkirLocationId! <= 0) {
      errors.add('Region RajaOngkir belum valid.');
    }
    if ((latitude == null) != (longitude == null) ||
        (latitude != null &&
            (latitude!.isNaN ||
                latitude!.isInfinite ||
                latitude! < -90 ||
                latitude! > 90)) ||
        (longitude != null &&
            (longitude!.isNaN ||
                longitude!.isInfinite ||
                longitude! < -180 ||
                longitude! > 180))) {
      errors.add('Koordinat alamat belum valid.');
    }
    return errors;
  }

  bool get isValid => validationErrors.isEmpty;
}
