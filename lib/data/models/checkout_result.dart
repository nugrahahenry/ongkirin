class CheckoutResult {
  final String orderId;
  final String invoiceNumber;
  final String status;
  final int subtotal;
  final int shippingCost;
  final int total;

  const CheckoutResult({
    required this.orderId,
    required this.invoiceNumber,
    required this.status,
    required this.subtotal,
    required this.shippingCost,
    required this.total,
  });

  factory CheckoutResult.fromJson(Map<String, dynamic> json) {
    return CheckoutResult(
      orderId: '${json['order_id'] ?? json['id'] ?? ''}',
      invoiceNumber: '${json['invoice_number'] ?? ''}',
      status: '${json['status'] ?? 'pending'}',
      subtotal: _int(json['subtotal']),
      shippingCost: _int(json['shipping_cost']),
      total: _int(json['total']),
    );
  }

  static int _int(dynamic value) {
    if (value is num) return value.toInt();
    return int.tryParse('$value') ?? 0;
  }
}
