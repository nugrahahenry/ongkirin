import 'package:flutter/material.dart';

import 'core/theme/app_theme.dart';
import 'features/hero_preview/spr06_all_preview_screen.dart';

/// Isolated entrypoint for the expanded SPR-06 RC1 Signature Studio preview
/// (`A01–A04` & `B01–B04`, with `A04 Notifications` and `B05 Analytics` kept
/// gated/unstaged).
///
/// Query parameters:
/// - `?tab=admin` opens the Admin (`B01–B04`) tab directly.
/// - `?fallback=missing` forces missing-asset fallback rendering.
/// - `?scrim=off` disables the localized adaptive scrim for comparison.
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final params = Uri.base.queryParameters;
  final initialTab = params['tab'] == 'admin' ? 1 : 0;
  final initialMissing = params['fallback'] == 'missing';
  final initialScrim = params['scrim'] != 'off';
  runApp(
    MaterialApp(
      title: 'Ongkirin · SPR-06 Studio Preview',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: Spr06AllPreviewScreen(
        initialTab: initialTab,
        initialMissingFallback: initialMissing,
        initialScrimEnabled: initialScrim,
      ),
    ),
  );
}
