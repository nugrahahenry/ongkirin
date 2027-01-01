import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_tokens.dart';
import '../theme/ui_palette.dart';
import 'asset_artwork.dart';

/// Authorization state mirroring `manifests/integration-mapping.csv` in
/// `Ongkirin-SPR06-Consolidated-Signature-Studio-Background-Library-RC1`.
enum StudioBgGate {
  pilotPreviewIsolated,
  mappedNotImplemented,
  pendingSeparateApproval,
  capabilityGatedNoRuntime,
}

/// Complete read-only mapping record for all nine approved Signature Studio
/// background assets. Does NOT authorize production writes or feature gates.
class StudioBackgroundMapping {
  const StudioBackgroundMapping({
    required this.id,
    required this.version,
    required this.scene,
    required this.label,
    required this.smallFile,
    required this.smallBytes,
    required this.smallSha256,
    required this.largeFile,
    required this.largeBytes,
    required this.largeSha256,
    required this.gate,
    required this.recommendedScrimOpacity,
    this.existingForegroundAsset,
    this.isDarkHero = false,
    this.notes,
  });

  final String id;
  final String version;
  final String scene;
  final String label;
  final String smallFile;
  final int smallBytes;
  final String smallSha256;
  final String largeFile;
  final int largeBytes;
  final String largeSha256;
  final StudioBgGate gate;
  final double recommendedScrimOpacity;
  final String? existingForegroundAsset;
  final bool isDarkHero;
  final String? notes;

  String get gateLabel => switch (gate) {
    StudioBgGate.pilotPreviewIsolated => 'PILOT PREVIEW (BG-01)',
    StudioBgGate.mappedNotImplemented => 'MAPPED · BELUM DIIMPLEMENTASI',
    StudioBgGate.pendingSeparateApproval => 'PENDING APPROVAL TERPISAH',
    StudioBgGate.capabilityGatedNoRuntime => 'CAPABILITY GATED · REVIEW ONLY',
  };
}

/// Authoritative mapping table for A01–A04 and B01–B05 (SPR-06 RC1).
///
/// Only A01 and A03 pilot WebP candidates are staged under
/// `assets/hero_bg01_preview/`. All remaining assets remain unstaged until
/// separate authorization is granted.
const List<StudioBackgroundMapping> kSignatureStudioMappings = [
  StudioBackgroundMapping(
    id: 'A01',
    version: 'RC3',
    scene: 'calculator',
    label: 'Cek Ongkir',
    smallFile: 'bg-hero-calculator-landscape-768.webp',
    smallBytes: 14688,
    smallSha256:
        'c8db8ecbbba1fb8bd0d99106517c828f65fdf064d43ae3b0d901bd7d94ed1926',
    largeFile: 'bg-hero-calculator-landscape-1536.webp',
    largeBytes: 38730,
    largeSha256:
        '0eeab8e0dfd9c8f3a6007de5a357708172c7562616e36e9e3bd62783ef40060d',
    existingForegroundAsset: 'assets/hero/rin-calculator-branded-512.webp',
    recommendedScrimOpacity: 0.78,
    gate: StudioBgGate.pilotPreviewIsolated,
    notes: 'E04 quiet-zone provisional; scrim 0.78 -> secondary >=5.43:1.',
  ),
  StudioBackgroundMapping(
    id: 'A02',
    version: 'RC2',
    scene: 'orders',
    label: 'Riwayat Pesanan',
    smallFile: 'bg-hero-orders-landscape-768.webp',
    smallBytes: 20572,
    smallSha256:
        '7932d34386fa287930823f3b56d10e827fa1202907bd36a51215c9236ff177ed',
    largeFile: 'bg-hero-orders-landscape-1536.webp',
    largeBytes: 56376,
    largeSha256:
        '3254e6d8db324c53773ade7ff60c98eb441e273ca83f14bf0e34f468047152ee',
    recommendedScrimOpacity: 0.78,
    gate: StudioBgGate.mappedNotImplemented,
    notes:
        'E04 quiet-zone provisional; staged in isolated preview; scrim 0.78 -> secondary >=5.19:1.',
  ),
  StudioBackgroundMapping(
    id: 'A03',
    version: 'RC2',
    scene: 'login / register / account',
    label: 'Akun, Login & Register',
    smallFile: 'bg-hero-account-auth-landscape-768.webp',
    smallBytes: 26754,
    smallSha256:
        'c105ef5cc026c133de676c38803abde72d8b03214151e8b660956f0205023ae0',
    largeFile: 'bg-hero-account-auth-landscape-1536.webp',
    largeBytes: 71806,
    largeSha256:
        '3a99768f403371952f2066bb7f22fe5cccb4269e2d92f8e91b31dbf48a1f0808',
    existingForegroundAsset: 'assets/hero/rin-auth-branded-512.webp',
    recommendedScrimOpacity: 0.85,
    gate: StudioBgGate.pilotPreviewIsolated,
    notes:
        'E03 open (plant/window on left edge); scrim 0.85 -> secondary >=5.36:1.',
  ),
  StudioBackgroundMapping(
    id: 'A04',
    version: 'RC2',
    scene: 'help / about',
    label: 'Info & Bantuan, Tentang Ongkirin',
    smallFile: 'bg-hero-help-about-landscape-768.webp',
    smallBytes: 30542,
    smallSha256:
        'cbd9207c4f746677ea80f5facf42f93dde552bdc2d0cf7153306dfe9ddcde387',
    largeFile: 'bg-hero-help-about-landscape-1536.webp',
    largeBytes: 87600,
    largeSha256:
        '68a0aeca6ed08c5126fc25b5f6e429690c092befc6482fbc3467839b827cb954',
    recommendedScrimOpacity: 0.85,
    gate: StudioBgGate.mappedNotImplemented,
    notes:
        'E03 open; staged in isolated preview; scrim 0.85 -> secondary >=5.32:1. Notifications reuse remains separate (PENDING_PLACEMENT_APPROVAL).',
  ),
  StudioBackgroundMapping(
    id: 'A04',
    version: 'RC2',
    scene: 'notifications',
    label: 'Notifikasi (terpisah)',
    smallFile: 'bg-hero-help-about-landscape-768.webp',
    smallBytes: 30542,
    smallSha256:
        'cbd9207c4f746677ea80f5facf42f93dde552bdc2d0cf7153306dfe9ddcde387',
    largeFile: 'bg-hero-help-about-landscape-1536.webp',
    largeBytes: 87600,
    largeSha256:
        '68a0aeca6ed08c5126fc25b5f6e429690c092befc6482fbc3467839b827cb954',
    recommendedScrimOpacity: 0.82,
    gate: StudioBgGate.pendingSeparateApproval,
    notes: 'E10: requires separate owner placement approval before mapping.',
  ),
  StudioBackgroundMapping(
    id: 'B01',
    version: 'RC3',
    scene: 'dashboard',
    label: 'Admin Dashboard (Dark Hero Lokal)',
    smallFile: 'bg-admin-dashboard-landscape-768.webp',
    smallBytes: 45762,
    smallSha256:
        '36cd7d8ed64f93456283b6747bda2ab0e07c143c3b9a2532b00fc83089b2967d',
    largeFile: 'bg-admin-dashboard-landscape-1536.webp',
    largeBytes: 98404,
    largeSha256:
        'decfc664a927d3e216fcc04d309b08c12add4854c4953f6b710ff3a5f0283fc8',
    recommendedScrimOpacity: 0.78,
    isDarkHero: true,
    gate: StudioBgGate.mappedNotImplemented,
    notes:
        'E01 owner budget exception (+8,404 B; Q85 optimized 98,404 B). Local dark hero only; scrim 0.78 -> title 8.47:1 / sec 5.97:1. E03/E14 open.',
  ),
  StudioBackgroundMapping(
    id: 'B02',
    version: 'RC2',
    scene: 'products',
    label: 'Admin Produk',
    smallFile: 'bg-admin-products-landscape-768.webp',
    smallBytes: 24202,
    smallSha256:
        'cbcf33356519f3048f226f13f12fa9289dc6b9bda4ed56bb72d623a3485b4923',
    largeFile: 'bg-admin-products-landscape-1536.webp',
    largeBytes: 66600,
    largeSha256:
        'f43969cbdf00aa886f398413c24e9e439535362684f002b2f8350112a3e9553c',
    recommendedScrimOpacity: 0.78,
    gate: StudioBgGate.mappedNotImplemented,
    notes:
        'E04 quiet-zone provisional; staged in isolated preview; scrim 0.78 -> secondary >=5.23:1.',
  ),
  StudioBackgroundMapping(
    id: 'B03',
    version: 'RC1',
    scene: 'admin-orders',
    label: 'Admin Pesanan',
    smallFile: 'bg-admin-orders-landscape-768.webp',
    smallBytes: 36204,
    smallSha256:
        '39e556bd41a93cf25cc5286c8a32197d39845fc7783324156c73636b14830b48',
    largeFile: 'bg-admin-orders-landscape-1536.webp',
    largeBytes: 84242,
    largeSha256:
        '65b137a5d471cd5cfd3cc85abda45a5fde2e67a452a015a45ef2d0981eaa4a4d',
    recommendedScrimOpacity: 0.82,
    gate: StudioBgGate.mappedNotImplemented,
    notes:
        'E03 quiet-zone open; staged in isolated preview; scrim 0.82 -> secondary >=5.12:1.',
  ),
  StudioBackgroundMapping(
    id: 'B04',
    version: 'RC1',
    scene: 'stores',
    label: 'Admin Toko',
    smallFile: 'bg-admin-stores-landscape-768.webp',
    smallBytes: 33132,
    smallSha256:
        '6cac342a4b8041dc44ec44849f46c09079f565047bdac60a32b8c144195fe9da',
    largeFile: 'bg-admin-stores-landscape-1536.webp',
    largeBytes: 83060,
    largeSha256:
        '3885feaebc083174d7e4ce1b81fb828b471612779ce6ef0fa041af088c4e7876',
    recommendedScrimOpacity: 0.85,
    gate: StudioBgGate.mappedNotImplemented,
    notes:
        'E03/E08 open (pin & truck crop; 340dp center vs centerRight study included). Scrim 0.85 -> secondary >=5.34:1.',
  ),
  StudioBackgroundMapping(
    id: 'B05',
    version: 'RC1',
    scene: 'analytics',
    label: 'Admin Analytics',
    smallFile: 'bg-admin-analytics-landscape-768.webp',
    smallBytes: 32934,
    smallSha256:
        '863c5dd017c0c8c7eef8fc77a0f8855febcf268a8c18898828b80ae0c1217045',
    largeFile: 'bg-admin-analytics-landscape-1536.webp',
    largeBytes: 84728,
    largeSha256:
        '41f3f1b62d4f5b259051a92bc9b0be5c7df0383710427fb24307b8ca77701f33',
    recommendedScrimOpacity: 0.80,
    gate: StudioBgGate.capabilityGatedNoRuntime,
    notes: 'E09: capability gated; no runtime binding, route, or KPI data.',
  ),
];

/// Layered Signature Studio hero banner implementing the SPR-05/SPR-06
/// proposed placement standard for isolated review:
///
/// 1. Background WebP (`BoxFit.cover`, `Alignment.center`, DPR-aware `768w`/`1536w`)
/// 2. Adaptive localized scrim (`0–55%` constant, linear fade to `0%` by `75%`)
/// 3. Existing foreground artwork (`AssetArtwork`, `BoxFit.contain`, grounded bottom-right)
/// 4. Live text + optional CTA (content-driven height, wraps cleanly)
///
/// At narrow width (`<= 320dp`) or high text scale (`>= 1.6x`, incl. `200%`),
/// decorative background/foreground layers are hidden cleanly so copy and
/// actions stay unobstructed and overflow-free.
class StudioHeroBanner extends StatelessWidget {
  const StudioHeroBanner({
    super.key,
    required this.title,
    required this.subtitle,
    this.eyebrow,
    this.ctaLabel,
    this.onCtaPressed,
    this.smallBackgroundAsset,
    this.largeBackgroundAsset,
    this.backgroundAlignment = Alignment.center,
    this.foregroundAsset,
    this.foregroundSemanticLabel,
    this.scrimOpacity = 0.78,
    this.applyScrim = true,
    this.isDarkHero = false,
    this.contentMinHeightCompact = 156,
    this.contentMinHeightTablet = 196,
    this.contentMinHeightDesktop = 216,
  });

  final String title;
  final String subtitle;
  final String? eyebrow;
  final String? ctaLabel;
  final VoidCallback? onCtaPressed;
  final String? smallBackgroundAsset;
  final String? largeBackgroundAsset;
  final AlignmentGeometry backgroundAlignment;
  final String? foregroundAsset;
  final String? foregroundSemanticLabel;
  final double scrimOpacity;
  final bool applyScrim;
  final bool isDarkHero;
  final double contentMinHeightCompact;
  final double contentMinHeightTablet;
  final double contentMinHeightDesktop;

  /// Chooses `768w` or `1536w` based on rendered physical pixel width.
  static String? selectBackgroundVariant({
    required double logicalWidth,
    required double devicePixelRatio,
    String? smallAsset,
    String? largeAsset,
  }) {
    final physicalWidth = logicalWidth * devicePixelRatio;
    if (physicalWidth > 768) return largeAsset ?? smallAsset;
    return smallAsset ?? largeAsset;
  }

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final titleColor = isDarkHero ? Colors.white : AppColors.navy900;
    final subtitleColor = isDarkHero
        ? const Color(0xFFD9F2E8)
        : UiPalette.textSecondary;
    final eyebrowColor = isDarkHero
        ? const Color(0xFF9CE3CE)
        : AppColors.teal700;
    final scrimColor = isDarkHero
        ? const Color(0xFF0F172A)
        : const Color(0xFFF5FCF7);
    final borderColor = isDarkHero
        ? const Color(0xFF1E3A46)
        : const Color(0xFFC2E3D7);

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        final hideDecorations = w <= 320 || textScale >= 1.6;
        final isDesktop = w >= 900;
        final isTablet = w >= 560 && !isDesktop;
        final minHeight = hideDecorations
            ? 0.0
            : isDesktop
            ? contentMinHeightDesktop
            : isTablet
            ? contentMinHeightTablet
            : contentMinHeightCompact;
        final selectedBg = hideDecorations
            ? null
            : selectBackgroundVariant(
                logicalWidth: w,
                devicePixelRatio: dpr,
                smallAsset: smallBackgroundAsset,
                largeAsset: largeBackgroundAsset,
              );
        final hasForeground =
            !hideDecorations &&
            foregroundAsset != null &&
            foregroundAsset!.trim().isNotEmpty;
        final foregroundBoxHeight = isDesktop
            ? 196.0
            : isTablet
            ? 172.0
            : 132.0;
        final foregroundBoxWidth = isDesktop
            ? 220.0
            : isTablet
            ? 190.0
            : 134.0;
        final baseGradient = isDarkHero
            ? const LinearGradient(
                colors: [
                  Color(0xFF0B5F58),
                  Color(0xFF0D4449),
                  Color(0xFF0F172A),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              )
            : AppGradients.signatureMint;

        final copyBlock = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (eyebrow != null && eyebrow!.trim().isNotEmpty) ...[
              Text(
                eyebrow!.toUpperCase(),
                style: TextStyle(
                  color: eyebrowColor,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.75,
                ),
              ),
              const SizedBox(height: 4),
            ],
            Semantics(
              header: true,
              child: Text(
                title,
                style: TextStyle(
                  color: titleColor,
                  fontSize: isDesktop
                      ? 28
                      : (isTablet ? 24 : (w <= 380 ? 18.5 : 21)),
                  fontWeight: FontWeight.w800,
                  height: 1.14,
                  letterSpacing: -0.4,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              style: TextStyle(
                color: subtitleColor,
                fontSize: 13.5,
                fontWeight: FontWeight.w500,
                height: 1.4,
              ),
            ),
            if (ctaLabel != null && onCtaPressed != null) ...[
              const SizedBox(height: 12),
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: AppSizes.minTouch),
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: isDarkHero
                        ? Colors.white
                        : AppColors.teal700,
                    foregroundColor: isDarkHero
                        ? AppColors.navy900
                        : Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                  ),
                  onPressed: onCtaPressed,
                  icon: const Icon(Icons.arrow_forward_rounded, size: 17),
                  label: Text(ctaLabel!),
                ),
              ),
            ],
          ],
        );

        final effectiveScrimAlpha = applyScrim
            ? (scrimOpacity.clamp(0.0, 1.0) * 255).round()
            : 0;

        return Container(
          constraints: BoxConstraints(minHeight: minHeight),
          decoration: BoxDecoration(
            gradient: baseGradient,
            borderRadius: BorderRadius.circular(AppRadii.card + 4),
            border: Border.all(color: borderColor),
            boxShadow: [
              BoxShadow(
                color: AppColors.teal700.withAlpha(isDarkHero ? 36 : 16),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppRadii.card + 4),
            child: Stack(
              children: [
                // Layer 1: Background WebP (center cover, no stretch)
                if (selectedBg != null)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: Image.asset(
                        selectedBg,
                        key: ValueKey('studio-bg-$selectedBg'),
                        fit: BoxFit.cover,
                        alignment: backgroundAlignment,
                        gaplessPlayback: true,
                        excludeFromSemantics: true,
                        errorBuilder: (_, _, _) => DecoratedBox(
                          key: const ValueKey('studio-bg-fallback'),
                          decoration: BoxDecoration(gradient: baseGradient),
                        ),
                      ),
                    ),
                  ),
                // Layer 2: Adaptive localized scrim (constant over copy zone, fade out smoothly)
                if (!hideDecorations && effectiveScrimAlpha > 0)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: DecoratedBox(
                        key: const ValueKey('studio-hero-scrim'),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              scrimColor.withAlpha(effectiveScrimAlpha),
                              scrimColor.withAlpha(effectiveScrimAlpha),
                              scrimColor.withAlpha(0),
                            ],
                            stops: w <= 380
                                ? const [0.0, 0.62, 0.84]
                                : const [0.0, 0.55, 0.75],
                            begin: Alignment.centerLeft,
                            end: Alignment.centerRight,
                          ),
                        ),
                      ),
                    ),
                  ),
                // Layer 3 & 4: Foreground (bottom-right, contain) + Live copy inside scrim zone
                if (!hasForeground)
                  Padding(
                    padding: EdgeInsets.all(
                      isDesktop ? AppSpacing.xl : AppSpacing.lg,
                    ),
                    child: hideDecorations
                        ? copyBlock
                        : FractionallySizedBox(
                            widthFactor: w <= 380 ? 0.62 : 0.55,
                            alignment: Alignment.centerLeft,
                            child: copyBlock,
                          ),
                  )
                else
                  ConstrainedBox(
                    constraints: BoxConstraints(minHeight: minHeight),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          flex: 55,
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Padding(
                              padding: EdgeInsets.fromLTRB(
                                isDesktop ? AppSpacing.xl : AppSpacing.lg,
                                isDesktop ? AppSpacing.lg : AppSpacing.md + 2,
                                AppSpacing.sm,
                                isDesktop ? AppSpacing.lg : AppSpacing.md + 2,
                              ),
                              child: copyBlock,
                            ),
                          ),
                        ),
                        Expanded(
                          flex: 45,
                          child: Padding(
                            padding: EdgeInsets.only(
                              top: 8,
                              right: isDesktop ? AppSpacing.lg : AppSpacing.xs,
                            ),
                            child: Align(
                              alignment: Alignment.bottomRight,
                              child: SizedBox(
                                width: foregroundBoxWidth,
                                height: foregroundBoxHeight,
                                child: AssetArtwork(
                                  key: ValueKey('studio-fg-$foregroundAsset'),
                                  assetPath: foregroundAsset,
                                  semanticLabel: foregroundSemanticLabel,
                                  fit: BoxFit.contain,
                                  alignment: Alignment.bottomCenter,
                                  fallbackBuilder: (_) => const Icon(
                                    Icons.inventory_2_outlined,
                                    key: ValueKey('studio-fg-fallback'),
                                    size: 40,
                                    color: AppColors.teal700,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
