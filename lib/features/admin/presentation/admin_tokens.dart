import 'package:flutter/material.dart';

/// Scoped Modern Operational Workspace tokens matching AD-03 v0.3.
///
/// Kept isolated under `lib/features/admin/` so shared consumer theme
/// contracts remain untouched during A0.
abstract final class AdminTokens {
  // Surfaces & borders
  static const Color canvas = Color(0xFFF5F8F7);
  static const Color surface = Colors.white;
  static const Color surfaceMuted = Color(0xFFF8FAFB);
  static const Color border = Color(0xFFDCE6E2);
  static const Color borderStrong = Color(0xFFC5D5CF);

  // Brand accents (aligned with AppColors)
  static const Color teal = Color(0xFF0F766E);
  static const Color tealDark = Color(0xFF0B5F58);
  static const Color mint = Color(0xFFD8F2E8);
  static const Color mintSoft = Color(0xFFEEF8F4);
  static const Color mintBorder = Color(0xFFC2E2D6);

  // Typography
  static const Color ink = Color(0xFF0F172A);
  static const Color inkSecondary = Color(0xFF334155);
  static const Color muted = Color(0xFF475569);
  static const Color subtle = Color(0xFF64748B);

  // Semantic status tints
  static const Color warningBg = Color(0xFFFFF3DC);
  static const Color warningFg = Color(0xFF92400E);
  static const Color warningDot = Color(0xFFD97706);

  static const Color infoBg = Color(0xFFE0F2FE);
  static const Color infoFg = Color(0xFF075985);
  static const Color infoDot = Color(0xFF0284C7);

  static const Color successBg = Color(0xFFE6F6EE);
  static const Color successFg = Color(0xFF166534);
  static const Color successDot = Color(0xFF16A34A);

  static const Color dangerBg = Color(0xFFFDECEC);
  static const Color dangerFg = Color(0xFF991B1B);
  static const Color dangerDot = Color(0xFFDC2626);

  static const Color neutralBg = Color(0xFFF1F5F9);
  static const Color neutralFg = Color(0xFF334155);
  static const Color neutralDot = Color(0xFF64748B);

  // Geometry (AD-03 v0.3)
  static const double expandedRailWidth = 220;
  static const double compactRailWidth = 76;
  static const double narrowRailWidth = 60;
  static const double expandedBreakpoint = 1100;
  static const double compactBreakpoint = 600;
  static const double headerMinHeight = 64;
  static const double contentMaxWidth = 1440;
  static const double drawerMaxWidth = 600;
  static const double minTouch = 48;
  static const double cardRadius = 16;
  static const double controlRadius = 10;

  // Typography scale
  static const TextStyle eyebrowStyle = TextStyle(
    color: teal,
    fontSize: 11,
    fontWeight: FontWeight.w800,
    letterSpacing: 0.75,
    height: 1.2,
  );
  static const TextStyle pageTitleStyle = TextStyle(
    color: ink,
    fontSize: 27,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.5,
    height: 1.18,
  );
  static const TextStyle pageSubtitleStyle = TextStyle(
    color: muted,
    fontSize: 13.5,
    fontWeight: FontWeight.w500,
    height: 1.45,
  );
  static const TextStyle sectionTitleStyle = TextStyle(
    color: ink,
    fontSize: 17.5,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.25,
    height: 1.25,
  );
  static const TextStyle sectionSubtitleStyle = TextStyle(
    color: muted,
    fontSize: 13,
    fontWeight: FontWeight.w500,
    height: 1.4,
  );
  static const TextStyle cardTitleStyle = TextStyle(
    color: ink,
    fontSize: 14,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.1,
    height: 1.3,
  );
  static const TextStyle labelStyle = TextStyle(
    color: ink,
    fontSize: 12.5,
    fontWeight: FontWeight.w700,
    height: 1.25,
  );

  /// Friendly category icon and pastel badge colors mirroring consumer Store UI.
  static (IconData, Color, Color) categoryVisual(String category) {
    return switch (category) {
      'Kemasan' => (
        Icons.inventory_2_rounded,
        const Color(0xFFE7F6F0),
        tealDark,
      ),
      'Pelindung' => (
        Icons.shield_outlined,
        const Color(0xFFE8F4FC),
        const Color(0xFF0369A1),
      ),
      'Perekat' => (
        Icons.layers_rounded,
        const Color(0xFFFFF4DE),
        const Color(0xFFB45309),
      ),
      'Alat Seller' => (
        Icons.print_rounded,
        const Color(0xFFF3EEFE),
        const Color(0xFF6D28D9),
      ),
      'Label & Branding' => (
        Icons.label_outline_rounded,
        const Color(0xFFFDECF4),
        const Color(0xFFBE185D),
      ),
      'Gift & Hampers' => (
        Icons.card_giftcard_rounded,
        const Color(0xFFFFEFEA),
        const Color(0xFFC2410C),
      ),
      'Paket Bundling' => (
        Icons.all_inbox_rounded,
        const Color(0xFFE9F8EE),
        const Color(0xFF15803D),
      ),
      _ => (Icons.category_outlined, mintSoft, teal),
    };
  }
}
