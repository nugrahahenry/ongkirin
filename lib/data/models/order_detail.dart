import 'payment_snapshot.dart';

enum OrderStatusGroup { pending, processing, completed, cancelled, review }

enum OrderStatusKind {
  pending,
  attemptFailed,
  paid,
  shipped,
  completed,
  expired,
  cancelled,
  review,
}

class OrderLineSnapshot {
  final String id;
  final String? productId;
  final String productName;
  final String? sku;
  final int quantity;
  final int unitPrice;
  final int subtotal;
  final int? unitWeightGrams;
  final String? unitLabel;

  const OrderLineSnapshot({
    required this.id,
    required this.productId,
    required this.productName,
    required this.sku,
    required this.quantity,
    required this.unitPrice,
    required this.subtotal,
    required this.unitWeightGrams,
    required this.unitLabel,
  });

  factory OrderLineSnapshot.fromJson(Map<String, dynamic> json) {
    return OrderLineSnapshot(
      id: '${json['id'] ?? ''}',
      productId: _nullableText(json['product_id']),
      productName: '${json['product_name'] ?? ''}',
      sku: _nullableText(json['sku_snapshot'] ?? json['sku']),
      quantity: _safeInt(json['quantity']),
      unitPrice: _safeInt(json['unit_price']),
      subtotal: _safeInt(json['subtotal']),
      unitWeightGrams: _nullablePositiveInt(
        json['unit_weight_grams'] ?? json['weight_grams'],
      ),
      unitLabel: _nullableText(
        json['unit_label_snapshot'] ?? json['unit_label'],
      ),
    );
  }
}

class OrderDetail {
  final String id;
  final String invoiceNumber;
  final String status;
  final String paymentStatus;
  final bool fulfillmentReview;
  final int checkoutVersion;
  final int subtotal;
  final int shippingCost;
  final int total;
  final int? weightGrams;
  final int? productWeightGrams;
  final int? packingWeightGrams;
  final String? courierName;
  final String? courierService;
  final String? courierEtd;
  final String recipientName;
  final String recipientPhone;
  final String shippingAddress;
  final String? storeName;
  final DateTime? paymentExpiresAt;
  final DateTime? localCancelledAt;
  final DateTime? createdAt;
  final List<OrderLineSnapshot> lines;
  final PaymentSnapshot? payment;

  const OrderDetail({
    required this.id,
    required this.invoiceNumber,
    required this.status,
    required this.paymentStatus,
    required this.fulfillmentReview,
    required this.checkoutVersion,
    required this.subtotal,
    required this.shippingCost,
    required this.total,
    required this.weightGrams,
    required this.productWeightGrams,
    required this.packingWeightGrams,
    required this.courierName,
    required this.courierService,
    required this.courierEtd,
    required this.recipientName,
    required this.recipientPhone,
    required this.shippingAddress,
    required this.storeName,
    required this.paymentExpiresAt,
    this.localCancelledAt,
    required this.createdAt,
    required this.lines,
    required this.payment,
  });

  factory OrderDetail.fromJson(
    Map<String, dynamic> json, {
    List<OrderLineSnapshot> lines = const [],
    PaymentSnapshot? payment,
  }) {
    return OrderDetail(
      id: '${json['id'] ?? ''}',
      invoiceNumber: '${json['invoice_number'] ?? ''}',
      status: '${json['status'] ?? ''}',
      paymentStatus: '${json['payment_status'] ?? ''}',
      fulfillmentReview: json['fulfillment_review'] as bool? ?? false,
      checkoutVersion: _safeInt(json['checkout_version'], fallback: 1),
      subtotal: _safeInt(json['subtotal']),
      shippingCost: _safeInt(json['shipping_cost']),
      total: _safeInt(json['total']),
      weightGrams: _nullablePositiveInt(json['weight_grams']),
      productWeightGrams: _nullablePositiveInt(json['product_weight_grams']),
      packingWeightGrams: _nullableNonNegativeInt(json['packing_weight_grams']),
      courierName: _nullableText(json['courier_name']),
      courierService: _nullableText(json['courier_service']),
      courierEtd: _nullableText(json['courier_etd']),
      recipientName: '${json['recipient_name'] ?? ''}',
      recipientPhone: '${json['recipient_phone'] ?? ''}',
      shippingAddress: '${json['shipping_address'] ?? ''}',
      storeName: _nullableText(
        json['store_name_snapshot'] ?? json['store_name'],
      ),
      paymentExpiresAt: _parseUtc(json['payment_expires_at']),
      localCancelledAt: _parseUtc(json['local_cancelled_at']),
      createdAt: _parseUtc(json['created_at']),
      lines: List.unmodifiable(lines),
      payment: payment,
    );
  }

  OrderStatusKind get statusKind => classifyOrderStatus(
    orderStatus: status,
    paymentStatus: paymentStatus,
    fulfillmentReview: fulfillmentReview || !totalsConsistent,
    stockReturnConfirmed: checkoutVersion == 2 && localCancelledAt != null,
    canResumePayment: payment?.canResume == true,
    cancellationConfirmed:
        status.toLowerCase() == 'cancelled' &&
        paymentStatus.toLowerCase() != 'pending',
  );

  bool get totalsConsistent {
    if (lines.isEmpty) return true;
    final lineSubtotal = lines.fold<int>(0, (sum, line) => sum + line.subtotal);
    return lineSubtotal == subtotal && total == subtotal + shippingCost;
  }

  OrderStatusGroup get statusGroup => orderStatusGroup(statusKind);
}

OrderStatusGroup orderStatusGroup(OrderStatusKind statusKind) {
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

OrderStatusKind classifyOrderStatus({
  required String orderStatus,
  required String paymentStatus,
  bool fulfillmentReview = false,
  bool verified = true,
  bool canResumePayment = false,
  bool cancellationConfirmed = false,
  bool stockReturnConfirmed = false,
}) {
  final order = orderStatus.trim().toLowerCase();
  final payment = paymentStatus.trim().toLowerCase();
  if (!verified || fulfillmentReview || payment == 'refunded') {
    return OrderStatusKind.review;
  }
  if (stockReturnConfirmed) {
    return order == 'cancelled' &&
            !canResumePayment &&
            (payment == 'paid' || payment == 'pending')
        ? OrderStatusKind.cancelled
        : OrderStatusKind.review;
  }
  if (payment == 'paid' || payment == 'settlement' || payment == 'capture') {
    if (order == 'shipped') return OrderStatusKind.shipped;
    if (order == 'completed') return OrderStatusKind.completed;
    if (order == 'pending' || order == 'paid' || order == 'processing') {
      return OrderStatusKind.paid;
    }
    return OrderStatusKind.review;
  }
  if (order == 'cancelled' &&
      cancellationConfirmed &&
      !canResumePayment &&
      (payment == 'failed' || payment == 'expired' || payment == 'pending')) {
    return payment == 'expired'
        ? OrderStatusKind.expired
        : OrderStatusKind.cancelled;
  }
  if (order == 'pending' && payment == 'pending') {
    return OrderStatusKind.pending;
  }
  if (order == 'pending' && payment == 'failed' && canResumePayment) {
    return OrderStatusKind.attemptFailed;
  }
  return OrderStatusKind.review;
}

String orderStatusLabel(OrderStatusKind status) {
  switch (status) {
    case OrderStatusKind.pending:
      return 'Menunggu pembayaran';
    case OrderStatusKind.attemptFailed:
      return 'Pembayaran perlu dilanjutkan';
    case OrderStatusKind.paid:
      return 'Diproses';
    case OrderStatusKind.shipped:
      return 'Dikirim';
    case OrderStatusKind.completed:
      return 'Selesai';
    case OrderStatusKind.expired:
      return 'Kedaluwarsa';
    case OrderStatusKind.cancelled:
      return 'Dibatalkan';
    case OrderStatusKind.review:
      return 'Perlu diperiksa';
  }
}

String? _nullableText(dynamic value) {
  if (value == null) return null;
  final text = '$value'.trim();
  return text.isEmpty ? null : text;
}

int _safeInt(dynamic value, {int fallback = 0}) {
  if (value is num && value.isFinite && value == value.toInt()) {
    return value.toInt();
  }
  return int.tryParse('$value') ?? fallback;
}

int? _nullablePositiveInt(dynamic value) {
  final parsed = _safeInt(value);
  return parsed > 0 ? parsed : null;
}

int? _nullableNonNegativeInt(dynamic value) {
  final parsed = _safeInt(value, fallback: -1);
  return parsed >= 0 ? parsed : null;
}

DateTime? _parseUtc(dynamic value) {
  final text = '$value'.trim();
  if (value == null || !RegExp(r'(Z|[+-][0-9]{2}:[0-9]{2})$').hasMatch(text)) {
    return null;
  }
  return DateTime.tryParse(text)?.toUtc();
}
