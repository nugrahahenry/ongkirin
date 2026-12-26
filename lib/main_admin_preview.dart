import 'package:flutter/material.dart';

import 'core/theme/app_theme.dart';
import 'features/admin/presentation/admin_preview_app.dart';
import 'features/admin/presentation/admin_preview_shell.dart';
import 'features/admin/presentation/admin_preview_state.dart';

/// Standalone isolated harness for AD-05 / A0 Admin Panel.
///
/// Supports optional `?page=dashboard|products|orders|stores|profile|about` and
/// `?state=reference|loading|empty|error|denied|unavailable` query params for
/// QA without cluttering the UI with a preview dropdown toolbar.
///
/// Zero Supabase, zero `admin-audit-v2`, zero auth/payment/shipping network
/// calls, and never wired into production routing or `AccountScreen`.
void main() {
  final params = Uri.base.queryParameters;
  final initialPage = AdminPreviewPage.values.firstWhere(
    (p) => p.name == params['page'],
    orElse: () => AdminPreviewPage.dashboard,
  );
  final initialMode = AdminPreviewMode.values.firstWhere(
    (m) => m.name == params['state'],
    orElse: () => AdminPreviewMode.reference,
  );
  runApp(
    _AdminPreviewHarnessApp(initialPage: initialPage, initialMode: initialMode),
  );
}

class _AdminPreviewHarnessApp extends StatelessWidget {
  const _AdminPreviewHarnessApp({
    required this.initialPage,
    required this.initialMode,
  });

  final AdminPreviewPage initialPage;
  final AdminPreviewMode initialMode;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Ongkirin Admin',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: AdminPreviewWorkspace(
        initialPage: initialPage,
        initialMode: initialMode,
      ),
    );
  }
}
