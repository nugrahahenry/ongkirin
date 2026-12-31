import 'package:flutter/material.dart';

import 'core/theme/app_theme.dart';
import 'features/hero_preview/bg01_studio_preview_screen.dart';

/// Standalone isolated preview entrypoint for BG-01 (A01 & A03 Signature Studio).
///
/// Query parameters:
/// - `?fallback=missing`: forces missing-asset fallback rendering
/// - `?scrim=off`: disables adaptive scrim for contrast comparison
///
/// Zero Supabase, zero backend/network calls, zero production routing changes.
void main() {
  final params = Uri.base.queryParameters;
  runApp(
    _Bg01PreviewApp(
      missingFallback: params['fallback'] == 'missing',
      scrimEnabled: params['scrim'] != 'off',
    ),
  );
}

class _Bg01PreviewApp extends StatelessWidget {
  const _Bg01PreviewApp({
    required this.missingFallback,
    required this.scrimEnabled,
  });

  final bool missingFallback;
  final bool scrimEnabled;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Ongkirin BG-01 Studio Preview',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: Bg01StudioPreviewScreen(
        initialMissingFallback: missingFallback,
        initialScrimEnabled: scrimEnabled,
      ),
    );
  }
}
