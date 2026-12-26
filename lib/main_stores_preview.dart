import 'package:flutter/material.dart';

import 'core/theme/app_theme.dart';
import 'features/stores/store_locator_screen.dart';

/// Standalone isolated preview harness for [StoreLocatorScreen].
///
/// Uses [StoreRecommendationEngine] with optional clearly labeled local
/// simulation points. Zero Supabase, zero GPS requests, zero network calls.
void main() {
  runApp(const _StoresPreviewHarnessApp());
}

class _StoresPreviewHarnessApp extends StatelessWidget {
  const _StoresPreviewHarnessApp();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Ongkirin Lokasi Toko',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: const StoreLocatorScreen(),
    );
  }
}
