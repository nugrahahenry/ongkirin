import 'package:flutter/material.dart';

import 'core/theme/app_theme.dart';
import 'features/tools/courier_logo_ui08_preview.dart';

/// Standalone isolated preview harness for UI-08 Courier Acquisition Review RC1.
///
/// Query params: `?fallback=missing` forces missing-asset fallback rendering.
/// Zero Supabase, zero RajaOngkir calls, zero production wiring.
void main() {
  final missing = Uri.base.queryParameters['fallback'] == 'missing';
  runApp(_CourierPreviewApp(missing: missing));
}

class _CourierPreviewApp extends StatelessWidget {
  const _CourierPreviewApp({required this.missing});

  final bool missing;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Ongkirin UI-08 Courier Logo Preview RC1',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: CourierLogoUi08Preview(simulateMissingAssets: missing),
    );
  }
}
