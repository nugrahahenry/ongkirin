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

  // A review release is bound to one exact web origin and one Auth project.
  // Browser flags only select transports. Authorization always runs on the server.
  static const hostedBuild = bool.fromEnvironment(
    'ONGKIRIN_HOSTED_DEMO_ENABLED',
  );
  static const _hostedRef = String.fromEnvironment('ONGKIRIN_HOSTED_DEMO_REF');
  static const _webOrigin = String.fromEnvironment('ONGKIRIN_APP_ORIGIN');

  static bool matchesHostedTarget({
    required Uri page,
    required String webOrigin,
    required String ref,
    required String backend,
    required String key,
  }) =>
      page.scheme == 'https' &&
      page.host.isNotEmpty &&
      page.userInfo.isEmpty &&
      page.origin == webOrigin &&
      RegExp(r'^https://[a-z0-9.-]+\.[a-z]{2,}$').hasMatch(webOrigin) &&
      !RegExp(r'\.(localhost|local|internal)$').hasMatch(page.host) &&
      RegExp(r'^[a-z0-9]{20}$').hasMatch(ref) &&
      backend == 'https://$ref.supabase.co' &&
      webOrigin != backend &&
      RegExp(r'^sb_publishable_[A-Za-z0-9_-]+$').hasMatch(key);

  static bool get hostedReady =>
      hostedBuild &&
      matchesHostedTarget(
        page: Uri.base,
        webOrigin: _webOrigin,
        ref: _hostedRef,
        backend: projectUrl,
        key: publishableKey,
      );
  static bool get hostedAdmin =>
      hostedReady && const bool.fromEnvironment('ONGKIRIN_ADMIN_A1_ENABLED');
  static bool get hostedFulfillment =>
      hostedReady && const bool.fromEnvironment('ONGKIRIN_FULFILLMENT_ENABLED');
  static bool get hostedSeller =>
      hostedReady && const bool.fromEnvironment('ONGKIRIN_SELLER_ENABLED');
  static bool get hostedMarketing =>
      hostedReady && const bool.fromEnvironment('ONGKIRIN_MARKETING_ENABLED');
  static bool get isConfigured =>
      hostedBuild ? hostedReady : publishableKey.trim().isNotEmpty;
  static bool get orderOperations => localShop || hostedFulfillment;

  static String orderFields(String fields) => localShop
      ? '$fields,local_cancelled_at'
      : hostedFulfillment
      ? '$fields,local_cancelled_at:shop_cancelled_at'
      : fields;

  static const localShop =
      !hostedBuild &&
      bool.fromEnvironment('ONGKIRIN_ADMIN_REVIEW') &&
      projectUrl == 'http://127.0.0.1:56821';
  static const _restPath = localShop ? 'functions/v1/shop-local' : 'rest/v1';
  static const localPhotos =
      localShop && bool.fromEnvironment('ONGKIRIN_LOCAL_PHOTOS');
  static const useCartRpc = e3TransactionsEnabled || localShop;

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
      '$projectUrl/$_restPath/$table',
    ).replace(queryParameters: queryParameters);
  }

  static Uri functionsUri(String functionName) {
    return Uri.parse('$projectUrl/functions/v1/$functionName');
  }

  static Uri rpcUri(String functionName) {
    return Uri.parse('$projectUrl/$_restPath/rpc/$functionName');
  }
}
