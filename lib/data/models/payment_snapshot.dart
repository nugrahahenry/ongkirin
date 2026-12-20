class PaymentSnapshot {
  final String id;
  final String orderId;
  final String provider;
  final String? paymentType;
  final String status;
  final DateTime? paidAt;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const PaymentSnapshot({
    required this.id,
    required this.orderId,
    required this.provider,
    required this.paymentType,
    required this.status,
    required this.paidAt,
    required this.createdAt,
    required this.updatedAt,
  });

  factory PaymentSnapshot.fromJson(Map<String, dynamic> json) {
    return PaymentSnapshot(
      id: '${json['id'] ?? ''}',
      orderId: '${json['order_id'] ?? ''}',
      provider: '${json['provider'] ?? ''}',
      paymentType: _nullableText(json['payment_type']),
      status: '${json['status'] ?? ''}',
      paidAt: _parseUtc(json['paid_at']),
      createdAt: _parseUtc(json['created_at']),
      updatedAt: _parseUtc(json['updated_at']),
    );
  }

  bool get canResume => false;

  bool get isVerifiedPaid {
    final value = status.trim().toLowerCase();
    return value == 'paid' || value == 'settlement' || value == 'capture';
  }
}

String? _nullableText(dynamic value) {
  if (value == null) return null;
  final text = '$value'.trim();
  return text.isEmpty ? null : text;
}

DateTime? _parseUtc(dynamic value) {
  final text = '$value'.trim();
  if (value == null || !RegExp(r'(Z|[+-][0-9]{2}:[0-9]{2})$').hasMatch(text)) {
    return null;
  }
  return DateTime.tryParse(text)?.toUtc();
}
