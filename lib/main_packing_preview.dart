import 'package:flutter/material.dart';

import 'core/theme/app_theme.dart';
import 'features/packing/packing_assistant_screen.dart';
import 'features/packing/packing_c7_corrective_preview.dart';

/// Standalone isolated preview harness for Packing Assistant and AG-02
/// Phase 5.0-C.7 corrective candidate review.
///
/// Query parameters:
/// - default: [PackingC7CorrectivePreview] (CR-01..CR-04 RC2 isolated review)
/// - `?mode=baseline`: untouched [PackingAssistantScreen]
/// - `?fallback=missing`: forces missing-asset fallback rendering
///
/// Zero Supabase, zero backend/network calls, and never wired into production
/// consumer routing.
void main() {
  final params = Uri.base.queryParameters;
  final baseline = params['mode'] == 'baseline';
  final missing = params['fallback'] == 'missing';
  runApp(_PackingPreviewHarnessApp(baseline: baseline, missing: missing));
}

class _PackingPreviewHarnessApp extends StatelessWidget {
  const _PackingPreviewHarnessApp({
    required this.baseline,
    required this.missing,
  });

  final bool baseline;
  final bool missing;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: baseline
          ? 'Ongkirin Asisten Packing'
          : 'Ongkirin Packing Corrective Preview 5.0-C.7',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: baseline
          ? const PackingAssistantScreen()
          : PackingC7CorrectivePreview(simulateMissingAssets: missing),
    );
  }
}
