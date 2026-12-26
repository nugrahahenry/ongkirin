import 'package:flutter/material.dart';

import 'core/theme/app_theme.dart';
import 'features/packing/packing_assistant_screen.dart';

/// Standalone isolated preview harness for [PackingAssistantScreen].
///
/// Uses dimension-only reference box candidates and staged 3.7.6 review WebP
/// assets. Zero Supabase, zero backend/network calls, and never wired into
/// production consumer routing.
void main() {
  runApp(const _PackingPreviewHarnessApp());
}

class _PackingPreviewHarnessApp extends StatelessWidget {
  const _PackingPreviewHarnessApp();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Ongkirin Asisten Packing',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: const PackingAssistantScreen(),
    );
  }
}
