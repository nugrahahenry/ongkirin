class OrderSummary {
  final String id;
  final String invoiceNumber;
  final String status;
  final String paymentStatus;
  final int subtotal;
  final int shippingCost;
  final int total;
  final String? courierName;
  final String? courierService;
  final String? courierEtd;
  final String recipientName;
  final String shippingAddress;
  final DateTime? createdAt;

  const OrderSummary({
    required this.id,
    required this.invoiceNumber,
    required this.status,
    required this.paymentStatus,
    required this.subtotal,
    required this.shippingCost,
    required this.total,
    required this.courierName,
    required this.courierService,
    required this.courierEtd,
    required this.recipientName,
    required this.shippingAddress,
    required this.createdAt,
  });

  factory OrderSummary.fromJson(Map<String, dynamic> json) {
    return OrderSummary(
      id: '${json['id'] ?? ''}',
      invoiceNumber: '${json['invoice_number'] ?? ''}',
      status: '${json['status'] ?? 'pending'}',
      paymentStatus: '${json['payment_status'] ?? 'pending'}',
      subtotal: _int(json['subtotal']),
      shippingCost: _int(json['shipping_cost']),
      total: _int(json['total']),
      courierName: _stringOrNull(json['courier_name']),
      courierService: _stringOrNull(json['courier_service']),
      courierEtd: _stringOrNull(json['courier_etd']),
      recipientName: '${json['recipient_name'] ?? ''}',
      shippingAddress: '${json['shipping_address'] ?? ''}',
      createdAt: DateTime.tryParse('${json['created_at'] ?? ''}'),
    );
  }

  static int _int(dynamic value) {
    if (value is num) return value.toInt();
    return int.tryParse('$value') ?? 0;
  }

  static String? _stringOrNull(dynamic value) {
    if (value == null) return null;
    final text = '$value'.trim();
    return text.isEmpty ? null : text;
  }
}
