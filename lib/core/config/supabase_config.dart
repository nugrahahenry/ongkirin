class SupabaseConfig {
  static const projectUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://ayqkjvvlsyblpekmencd.supabase.co',
  );

  static const publishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
    defaultValue: 'sb_publishable_U3H5hE3aHsS6PqxffMsi6Q_n8s7IOm3',
  );

  static bool get isConfigured => publishableKey.trim().isNotEmpty;

  static Uri authUri(String path, [Map<String, String>? queryParameters]) {
    return Uri.parse('$projectUrl/auth/v1/$path').replace(
      queryParameters: queryParameters,
    );
  }

  static Uri googleAuthUri({required String redirectTo}) {
    return authUri('authorize', {
      'provider': 'google',
      'redirect_to': redirectTo,
    });
  }

  static Uri restUri(String table, [Map<String, String>? queryParameters]) {
    return Uri.parse('$projectUrl/rest/v1/$table').replace(
      queryParameters: queryParameters,
    );
  }

  static Uri functionsUri(String functionName) {
    return Uri.parse('$projectUrl/functions/v1/$functionName');
  }

  static Uri rpcUri(String functionName) {
    return Uri.parse('$projectUrl/rest/v1/rpc/$functionName');
  }
}
