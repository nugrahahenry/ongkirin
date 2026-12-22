enum PaymentSessionState { ready, creating, unknown, unavailable }

class PaymentSessionResult {
  final String orderId;
  final PaymentSessionState state;
  final String? token;
  final Uri? redirectUri;
  final DateTime? providerExpiresAt;
  final bool retryable;
  final String? code;

  const PaymentSessionResult({
    required this.orderId,
    required this.state,
    required this.token,
    required this.redirectUri,
    required this.providerExpiresAt,
    required this.retryable,
    required this.code,
  });

  factory PaymentSessionResult.fromJson(Map<String, dynamic> json) {
    final stateValue = '${json['state'] ?? ''}'.trim().toLowerCase();
    final state = switch (stateValue) {
      'ready' => PaymentSessionState.ready,
      'creating' => PaymentSessionState.creating,
      _ => PaymentSessionState.unknown,
    };
    final rawRedirect = '${json['redirect_url'] ?? ''}'.trim();
    final redirect = Uri.tryParse(rawRedirect);
    final safeRedirect = redirect != null && _isAllowedSandboxRedirect(redirect)
        ? redirect
        : null;
    return PaymentSessionResult(
      orderId: '${json['order_id'] ?? ''}',
      state: safeRedirect == null && state == PaymentSessionState.ready
          ? PaymentSessionState.unavailable
          : state,
      token: _nullableText(json['token']),
      redirectUri: safeRedirect,
      providerExpiresAt: _parseUtc(json['provider_expires_at']),
      retryable: json['retryable'] as bool? ?? false,
      code: _nullableText(json['code']),
    );
  }

  bool get canLaunch =>
      state == PaymentSessionState.ready &&
      token?.isNotEmpty == true &&
      redirectUri != null;
}

class PaymentRefreshResult {
  final String orderId;
  final String result;
  final String? providerStatus;
  final bool cartPreserved;
  final bool retryable;

  const PaymentRefreshResult({
    required this.orderId,
    required this.result,
    required this.providerStatus,
    required this.cartPreserved,
    required this.retryable,
  });

  factory PaymentRefreshResult.fromJson(Map<String, dynamic> json) {
    return PaymentRefreshResult(
      orderId: '${json['order_id'] ?? ''}',
      result: '${json['result'] ?? 'unknown'}',
      providerStatus: _nullableText(json['provider_status']),
      cartPreserved: json['cart_preserved'] as bool? ?? false,
      retryable: json['retryable'] as bool? ?? false,
    );
  }

  bool get isConfirmed {
    final normalizedResult = result.trim().toLowerCase();
    if (normalizedResult == 'already_paid') return true;
    if (normalizedResult != 'applied') return false;
    final normalizedProvider = providerStatus?.trim().toLowerCase();
    return normalizedProvider == 'settlement' || normalizedProvider == 'capture';
  }
}

bool _isAllowedSandboxRedirect(Uri uri) {
  return uri.scheme == 'https' &&
      uri.host.toLowerCase() == 'app.sandbox.midtrans.com' &&
      uri.userInfo.isEmpty;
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
