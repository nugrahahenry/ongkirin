class CheckoutLine {
  final String productId;
  final int quantity;

  const CheckoutLine({required this.productId, required this.quantity});

  Map<String, dynamic> toJson() => {
        'product_id': productId,
        'quantity': quantity,
      };
}

class CheckoutDraft {
  final String addressId;
  final int originId;
  final int destinationId;
  final int weightGrams;
  final String courierCode;
  final String courierService;
  final List<CheckoutLine> lines;

  const CheckoutDraft({
    required this.addressId,
    required this.originId,
    required this.destinationId,
    required this.weightGrams,
    required this.courierCode,
    required this.courierService,
    required this.lines,
  });

  List<String> get validationErrors {
    final errors = <String>[];
    if (addressId.trim().isEmpty) errors.add('Alamat pengiriman belum dipilih.');
    if (originId <= 0) errors.add('Lokasi asal belum valid.');
    if (destinationId <= 0) errors.add('Lokasi tujuan belum valid.');
    if (weightGrams <= 0) errors.add('Berat paket harus lebih besar dari nol.');
    if (courierCode.trim().isEmpty) errors.add('Kurir belum dipilih.');
    if (courierService.trim().isEmpty) errors.add('Layanan kurir belum dipilih.');
    if (lines.isEmpty) errors.add('Keranjang masih kosong.');
    if (lines.any(
      (line) => line.productId.trim().isEmpty || line.quantity <= 0,
    )) {
      errors.add('Ada item keranjang yang tidak valid.');
    }
    return errors;
  }

  bool get isValid => validationErrors.isEmpty;

  /// Payload ini sengaja tidak membawa subtotal, ongkir, atau total.
  /// Backend harus menghitung ulang harga produk dan ongkir dari sumber tepercaya.
  Map<String, dynamic> toJson() => {
        'address_id': addressId,
        'origin_id': originId,
        'destination_id': destinationId,
        'weight_grams': weightGrams,
        'courier_code': courierCode,
        'courier_service': courierService,
        'items': lines.map((line) => line.toJson()).toList(),
      };
}
