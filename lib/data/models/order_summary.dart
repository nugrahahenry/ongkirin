import 'order_detail.dart';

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
  final int checkoutVersion;
  final bool fulfillmentReview;
  final DateTime? paymentExpiresAt;
  final DateTime? localCancelledAt;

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
    this.checkoutVersion = 1,
    this.fulfillmentReview = false,
    this.paymentExpiresAt,
    this.localCancelledAt,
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
      checkoutVersion: _int(json['checkout_version'], fallback: 1),
      fulfillmentReview: json['fulfillment_review'] as bool? ?? false,
      paymentExpiresAt: _parseUtc(json['payment_expires_at']),
      localCancelledAt: _parseUtc(json['local_cancelled_at']),
    );
  }

  OrderStatusKind get statusKind => classifyOrderStatus(
    orderStatus: status,
    paymentStatus: paymentStatus,
    fulfillmentReview: fulfillmentReview,
    stockReturnConfirmed: checkoutVersion == 2 && localCancelledAt != null,
    cancellationConfirmed:
        status.trim().toLowerCase() == 'cancelled' &&
        paymentStatus.trim().toLowerCase() != 'pending',
  );

  OrderStatusGroup get statusGroup {
    switch (statusKind) {
      case OrderStatusKind.pending:
      case OrderStatusKind.attemptFailed:
        return OrderStatusGroup.pending;
      case OrderStatusKind.paid:
      case OrderStatusKind.shipped:
        return OrderStatusGroup.processing;
      case OrderStatusKind.completed:
        return OrderStatusGroup.completed;
      case OrderStatusKind.cancelled:
      case OrderStatusKind.expired:
        return OrderStatusGroup.cancelled;
      case OrderStatusKind.review:
        return OrderStatusGroup.review;
    }
  }

  static int _int(dynamic value, {int fallback = 0}) {
    if (value is num) return value.toInt();
    return int.tryParse('$value') ?? fallback;
  }

  static String? _stringOrNull(dynamic value) {
    if (value == null) return null;
    final text = '$value'.trim();
    return text.isEmpty ? null : text;
  }

  static DateTime? _parseUtc(dynamic value) {
    final text = '$value'.trim();
    if (value == null ||
        !RegExp(r'(Z|[+-][0-9]{2}:[0-9]{2})$').hasMatch(text)) {
      return null;
    }
    return DateTime.tryParse(text)?.toUtc();
  }
}
