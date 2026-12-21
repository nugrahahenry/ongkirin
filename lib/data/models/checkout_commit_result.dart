class CheckoutCommitResult {
  final String orderId;
  final String invoiceNumber;
  final String status;
  final String paymentStatus;
  final int subtotal;
  final int shippingCost;
  final int total;
  final int weightGrams;
  final bool idempotentReplay;

  const CheckoutCommitResult({
    required this.orderId,
    required this.invoiceNumber,
    required this.status,
    required this.paymentStatus,
    required this.subtotal,
    required this.shippingCost,
    required this.total,
    required this.weightGrams,
    required this.idempotentReplay,
  });

  factory CheckoutCommitResult.fromJson(Map<String, dynamic> json) {
    return CheckoutCommitResult(
      orderId: '${json['order_id'] ?? ''}',
      invoiceNumber: '${json['invoice_number'] ?? ''}',
      status: '${json['status'] ?? ''}',
      paymentStatus: '${json['payment_status'] ?? ''}',
      subtotal: _safeInt(json['subtotal']),
      shippingCost: _safeInt(json['shipping_cost']),
      total: _safeInt(json['total']),
      weightGrams: _safeInt(json['weight_grams']),
      idempotentReplay: json['idempotent_replay'] as bool? ?? false,
    );
  }
}

int _safeInt(dynamic value) {
  if (value is num && value.isFinite) return value.toInt();
  return int.tryParse('$value') ?? 0;
}
