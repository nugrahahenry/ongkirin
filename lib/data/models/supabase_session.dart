import 'dart:convert';

class SupabaseSession {
  final String accessToken;
  final String? refreshToken;
  final String? userId;
  final String? email;
  final DateTime? expiresAt;

  const SupabaseSession({
    required this.accessToken,
    this.refreshToken,
    this.userId,
    this.email,
    this.expiresAt,
  });

  factory SupabaseSession.fromStored({
    required String accessToken,
    String? refreshToken,
    String? userId,
    String? email,
    DateTime? expiresAt,
  }) {
    return SupabaseSession(
      accessToken: accessToken,
      refreshToken: refreshToken,
      userId: userId ?? _subjectFromJwt(accessToken),
      email: email ?? _emailFromJwt(accessToken),
      expiresAt: expiresAt ?? _expiryFromJwt(accessToken),
    );
  }

  bool get isExpired {
    final expiry = expiresAt;
    if (expiry == null) return false;
    return !expiry.isAfter(DateTime.now().add(const Duration(minutes: 1)));
  }

  factory SupabaseSession.fromJson(Map<String, dynamic> json) {
    final user = json['user'] is Map<String, dynamic>
        ? json['user'] as Map<String, dynamic>
        : const <String, dynamic>{};
    final accessToken = '${json['access_token'] ?? ''}';
    final expiresAt = _parseExpiry(json['expires_at']);

    return SupabaseSession(
      accessToken: accessToken,
      refreshToken: _asString(json['refresh_token']),
      userId: _asString(user['id'] ?? json['user_id']),
      email: _asString(user['email'] ?? json['email']),
      expiresAt: expiresAt ?? _expiryFromJwt(accessToken),
    );
  }

  static String? _asString(dynamic value) {
    if (value == null) return null;
    final result = '$value'.trim();
    return result.isEmpty ? null : result;
  }

  static DateTime? _parseExpiry(dynamic value) {
    if (value is num) {
      return DateTime.fromMillisecondsSinceEpoch(value.toInt() * 1000);
    }
    if (value is String) return DateTime.tryParse(value);
    return null;
  }

  static DateTime? _expiryFromJwt(String token) {
    final parts = token.split('.');
    if (parts.length < 2) return null;
    try {
      final normalized = base64Url.normalize(parts[1]);
      final payload = jsonDecode(utf8.decode(base64Url.decode(normalized)));
      if (payload is Map<String, dynamic>) return _parseExpiry(payload['exp']);
    } catch (_) {
      return null;
    }
    return null;
  }

  static String? _subjectFromJwt(String token) => _claimFromJwt(token, 'sub');

  static String? _emailFromJwt(String token) => _claimFromJwt(token, 'email');

  static String? _claimFromJwt(String token, String claim) {
    final parts = token.split('.');
    if (parts.length < 2) return null;
    try {
      final normalized = base64Url.normalize(parts[1]);
      final payload = jsonDecode(utf8.decode(base64Url.decode(normalized)));
      if (payload is Map<String, dynamic>) return _asString(payload[claim]);
    } catch (_) {
      return null;
    }
    return null;
  }
}
