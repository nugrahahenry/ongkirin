import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app/ongkirin_app.dart';
import 'core/config/supabase_config.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (SupabaseConfig.hostedBuild && !SupabaseConfig.hostedReady) {
    runApp(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: Text('Gunakan alamat resmi Ongkirin untuk masuk.'),
          ),
        ),
      ),
    );
    return;
  }
  SupabaseClient? authClient;
  if (SupabaseConfig.isConfigured) {
    await Supabase.initialize(
      url: SupabaseConfig.projectUrl,
      publishableKey: SupabaseConfig.publishableKey,
      authOptions: const FlutterAuthClientOptions(
        authFlowType: AuthFlowType.pkce,
      ),
    );
    authClient = Supabase.instance.client;
  }
  runApp(OngkirinApp(authClient: authClient));
}
