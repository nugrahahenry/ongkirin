import 'package:flutter/material.dart';

import 'core/theme/app_theme.dart';
import 'features/motion/signature_experience_gallery.dart';

/// Standalone local preview entrypoint for P2 signature motion shells and E8
/// capability panels. Zero backend, auth, or payment side effects.
void main() {
  runApp(const _UiGalleryApp());
}

class _UiGalleryApp extends StatelessWidget {
  const _UiGalleryApp();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Ongkirin — UI Motion Gallery (Fixture)',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: const SignatureExperienceGallery(),
    );
  }
}
