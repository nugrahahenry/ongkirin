import 'package:flutter/material.dart';

abstract final class AppSpacing {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 24.0;
  static const xxl = 32.0;
}

abstract final class AppRadii {
  static const input = 12.0;
  static const button = 12.0;
  static const card = 16.0;
  static const sheet = 24.0;
}

abstract final class AppSizes {
  static const minTouch = 48.0;
  static const inputMinHeight = 56.0;
  static const primaryActionMinHeight = 52.0;
  static const contentMaxWidth = 1200.0;
  static const formMaxWidth = 640.0;
  static const compactBreakpoint = 600.0;
  static const wideBreakpoint = 1024.0;
}

/// Three canonical Ongkirin gradient families shared across consumer & admin.
///
/// Use intentionally on heroes, primary CTAs, selected navigation pills, and
/// editorial accents — keep forms, tables, and dense info on neutral surfaces.
abstract final class AppGradients {
  /// Family 1 — Signature Mint: brand identity, Home, Toko, Dashboard, Profil.
  static const signatureMint = LinearGradient(
    colors: [Color(0xFFD8F2E8), Color(0xFFEEF8F4), Color(0xFFFFFFFF)],
    stops: [0.0, 0.55, 1.0],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  /// Family 1b — Soft vertical mint-to-white rail for desktop sidebars.
  static const sidebarVertical = LinearGradient(
    colors: [Color(0xFFDCF3EA), Color(0xFFF2FAF7), Color(0xFFFFFFFF)],
    stops: [0.0, 0.42, 1.0],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  );

  /// Family 2 — Warm Studio: cream to soft amber for editorial & product warmth.
  static const warmStudio = LinearGradient(
    colors: [Color(0xFFFFF8EC), Color(0xFFFDF0D5), Color(0xFFFFFFFF)],
    stops: [0.0, 0.55, 1.0],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  /// Family 3 — Premium Teal: deep teal to bright teal for signature CTAs.
  static const premiumTeal = LinearGradient(
    colors: [Color(0xFF0B5F58), Color(0xFF0F766E), Color(0xFF0D9488)],
    stops: [0.0, 0.52, 1.0],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  /// Family 3b — Soft teal hero tint for orders/shipping context headers.
  static const premiumTealSoft = LinearGradient(
    colors: [Color(0xFFD5EFEA), Color(0xFFECF8F6), Color(0xFFFFF8EC)],
    stops: [0.0, 0.6, 1.0],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  /// Selected nav pill fill shared across consumer & admin workspaces.
  static const activeNavPill = LinearGradient(
    colors: [Color(0xFFCDEEE3), Color(0xFFE7F6F0)],
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
  );
}
