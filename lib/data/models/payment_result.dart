class PaymentResult {
  final String orderId;
  final String transactionId;
  final String token;
  final String redirectUrl;

  const PaymentResult({
    required this.orderId,
    required this.transactionId,
    required this.token,
    required this.redirectUrl,
  });

  factory PaymentResult.fromJson(Map<String, dynamic> json) {
    return PaymentResult(
      orderId: '${json['order_id'] ?? ''}',
      transactionId: '${json['transaction_id'] ?? json['order_id'] ?? ''}',
      token: '${json['token'] ?? json['snap_token'] ?? ''}',
      redirectUrl: '${json['redirect_url'] ?? ''}',
    );
  }
}
