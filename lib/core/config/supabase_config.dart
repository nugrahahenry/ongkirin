class SupabaseConfig {
  static const projectUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://ayqkjvvlsyblpekmencd.supabase.co',
  );

  static const publishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
    defaultValue: '',
  );

  static const authRedirectUrl = String.fromEnvironment(
    'SUPABASE_AUTH_REDIRECT_URL',
    defaultValue: '',
  );

  static const e3TransactionsEnabled = bool.fromEnvironment(
    'ONGKIRIN_E3_TRANSACTIONS_ENABLED',
    defaultValue: false,
  );

  static const e7OrdersEnabled = bool.fromEnvironment(
    'ONGKIRIN_E7_ORDERS_ENABLED',
    defaultValue: false,
  );

  static const e7AddressesEnabled = bool.fromEnvironment(
    'ONGKIRIN_E7_ADDRESSES_ENABLED',
    defaultValue: false,
  );

  static const e7PaymentSandboxEnabled = bool.fromEnvironment(
    'ONGKIRIN_E7_PAYMENT_SANDBOX_ENABLED',
    defaultValue: false,
  );

  static const e8RouteMapEnabled = bool.fromEnvironment(
    'ONGKIRIN_E8_ROUTE_MAP_ENABLED',
    defaultValue: false,
  );

  static const e8StoresEnabled = bool.fromEnvironment(
    'ONGKIRIN_E8_STORES_ENABLED',
    defaultValue: false,
  );

  static const e8TrackingEnabled = bool.fromEnvironment(
    'ONGKIRIN_E8_TRACKING_ENABLED',
    defaultValue: false,
  );

  static const e8PackingAssistantEnabled = bool.fromEnvironment(
    'ONGKIRIN_E8_PACKING_ASSISTANT_ENABLED',
    defaultValue: false,
  );

  static bool get isConfigured => publishableKey.trim().isNotEmpty;

  static Uri? parseAuthRedirect(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return null;
    final uri = Uri.tryParse(trimmed);
    if (uri == null || uri.host.isEmpty) return null;
    if (uri.scheme != 'http' && uri.scheme != 'https') return null;
    if (uri.userInfo.isNotEmpty) return null;
    return Uri(
      scheme: uri.scheme,
      userInfo: uri.userInfo,
      host: uri.host,
      port: uri.hasPort ? uri.port : null,
      path: uri.path,
    );
  }

  static Uri? get configuredAuthRedirect {
    final value = authRedirectUrl.trim();
    if (value.isEmpty) return null;
    return parseAuthRedirect(value);
  }

  static Uri authUri(String path, [Map<String, String>? queryParameters]) {
    return Uri.parse(
      '$projectUrl/auth/v1/$path',
    ).replace(queryParameters: queryParameters);
  }

  static Uri googleAuthUri({required String redirectTo}) {
    return authUri('authorize', {
      'provider': 'google',
      'redirect_to': redirectTo,
    });
  }

  static Uri restUri(String table, [Map<String, String>? queryParameters]) {
    return Uri.parse(
      '$projectUrl/rest/v1/$table',
    ).replace(queryParameters: queryParameters);
  }

  static Uri functionsUri(String functionName) {
    return Uri.parse('$projectUrl/functions/v1/$functionName');
  }

  static Uri rpcUri(String functionName) {
    return Uri.parse('$projectUrl/rest/v1/rpc/$functionName');
  }
}
