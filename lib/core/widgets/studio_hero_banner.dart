import 'dart:ui';

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_tokens.dart';
import 'asset_artwork.dart';
import 'ongkirin_refresh.dart';

/// Authorization state mirroring `manifests/integration-mapping.csv` in
/// `Ongkirin-SPR06-Consolidated-Signature-Studio-Background-Library-RC1`.
enum StudioBgGate {
  pilotPreviewIsolated,
  mappedNotImplemented,
  pendingSeparateApproval,
  capabilityGatedNoRuntime,
}

/// Adaptive typography treatment layered directly over natural, unscrimmed
/// Signature Studio artwork.
enum StudioHeroTypography {
  /// Pure image + crisp text halo shadows (no backdrop plate or scrim).
  naturalHalo,

  /// Pure image + compact frosted-glass plate tightly hugging the copy block.
  frostedPlate,
}

/// Lightweight contextual pill displayed inside a [StudioHeroBanner] instead
/// of repeating generic CTA buttons on every page.
class StudioHeroMetaChip {
  const StudioHeroMetaChip({
    required this.label,
    this.icon,
    this.onTap,
    this.emphasized = false,
    this.spinning = false,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onTap;
  final bool emphasized;
  final bool spinning;
}

/// Complete read-only mapping record for all nine approved Signature Studio
/// background assets. Does NOT authorize backend mutations or feature gates.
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
    StudioBgGate.mappedNotImplemented => 'TERINTEGRASI DI APLIKASI',
    StudioBgGate.pendingSeparateApproval => 'PENDING APPROVAL TERPISAH',
    StudioBgGate.capabilityGatedNoRuntime => 'MENUNGGU DATA BACKEND',
  };
}

/// Authoritative mapping table for A01–A04 and B01–B05 (SPR-06 RC1).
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
    notes: 'Natural unscrimmed background + adaptive navy typography halo.',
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
    notes: 'Natural unscrimmed background + adaptive navy typography halo.',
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
    notes: 'Natural background + adaptive typography.',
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
    notes: 'Notifications reuse remains separate (PENDING_PLACEMENT_APPROVAL).',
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
    recommendedScrimOpacity: 0.85,
    gate: StudioBgGate.pendingSeparateApproval,
    notes: 'Menunggu persetujuan penempatan terpisah.',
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
    notes: 'E01 owner budget exception (+8,404 B; Q85 optimized 98,404 B).',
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
    notes: 'Natural background + adaptive typography.',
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
    notes: 'Natural background + adaptive typography.',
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
    notes: 'topRight framing preserves pin & truck on landscape viewports.',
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
    notes: 'Unstaged until analytics backend contract is ready.',
  ),
];

/// Layered Signature Studio hero banner with **natural, unscrimmed** artwork
/// by default and **adaptive typography** for legibility:
///
/// 1. Background WebP (`BoxFit.cover`, DPR-aware `768w`/`1536w`, full color)
/// 2. Optional localized scrim (defaults to `false` so images stay crisp)
/// 3. Existing foreground artwork (`AssetArtwork`, `BoxFit.contain`, bottom-right)
/// 4. Adaptive typography block (halo shadows or tight frosted-glass plate)
///    with composable [metaChips], [bottomSlot], [headerWidget], and strictly
///    optional CTA button.
///
/// At narrow width (`<= 320dp`) or high text scale (`>= 1.6x`, incl. `200%`),
/// decorative layers hide cleanly so live copy and controls stay unobstructed.
class StudioHeroBanner extends StatelessWidget {
  const StudioHeroBanner({
    super.key,
    required this.title,
    required this.subtitle,
    this.eyebrow,
    this.eyebrowIcon,
    this.headerWidget,
    this.metaChips = const [],
    this.bottomSlot,
    this.ctaLabel,
    this.ctaIcon = Icons.arrow_forward_rounded,
    this.onCtaPressed,
    this.smallBackgroundAsset,
    this.largeBackgroundAsset,
    this.backgroundAlignment = Alignment.center,
    this.foregroundAsset,
    this.foregroundSemanticLabel,
    this.foregroundKey,
    this.scrimOpacity = 0.78,
    this.applyScrim = false,
    this.isDarkHero = false,
    this.typography = StudioHeroTypography.naturalHalo,
    this.centered = false,
    this.contentMinHeightCompact = 148,
    this.contentMinHeightTablet = 188,
    this.contentMinHeightDesktop = 216,
    this.copyWidthFraction = 0.56,
    this.hugCopyWidth = false,
  });

  final String title;
  final String subtitle;
  final String? eyebrow;
  final IconData? eyebrowIcon;

  /// Optional widget rendered above [title] (e.g. official [BrandLogo]).
  final Widget? headerWidget;

  /// Contextual status or shortcut chips replacing repetitive hero buttons.
  final List<StudioHeroMetaChip> metaChips;

  /// Optional inline control row (e.g. action chips, route badge, compact button).
  final Widget? bottomSlot;

  final String? ctaLabel;
  final IconData ctaIcon;
  final VoidCallback? onCtaPressed;
  final String? smallBackgroundAsset;
  final String? largeBackgroundAsset;
  final AlignmentGeometry backgroundAlignment;
  final String? foregroundAsset;
  final String? foregroundSemanticLabel;
  final Key? foregroundKey;
  final double scrimOpacity;
  final bool applyScrim;
  final bool isDarkHero;
  final StudioHeroTypography typography;
  final bool centered;
  final double contentMinHeightCompact;
  final double contentMinHeightTablet;
  final double contentMinHeightDesktop;
  final double copyWidthFraction;

  /// When true, the text/frosted plate hugs its content up to [copyWidthFraction]
  /// instead of stretching to the full fractional width.
  final bool hugCopyWidth;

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
        ? const Color(0xFFEAFBF4)
        : const Color(0xFF1E293B);
    final eyebrowColor = isDarkHero
        ? const Color(0xFFCCFAEC)
        : AppColors.teal700;
    final scrimColor = isDarkHero
        ? const Color(0xFF0F172A)
        : const Color(0xFFF5FCF7);
    final borderColor = isDarkHero
        ? const Color(0xFF1E3A46)
        : const Color(0xFFC2E3D7);

    // Crisp adaptive shadows so text stays sharp over natural photos with no scrim.
    final titleShadows = isDarkHero
        ? const [
            Shadow(
              color: Color(0xE605161E),
              blurRadius: 16,
              offset: Offset(0, 2),
            ),
            Shadow(
              color: Color(0xD905161E),
              blurRadius: 6,
              offset: Offset(0, 1),
            ),
            Shadow(
              color: Color(0x9905161E),
              blurRadius: 2,
              offset: Offset(0, 0),
            ),
          ]
        : const [
            Shadow(
              color: Color(0xF5FFFFFF),
              blurRadius: 14,
              offset: Offset(0, 1),
            ),
            Shadow(
              color: Color(0xE6FFFFFF),
              blurRadius: 5,
              offset: Offset(0, 0),
            ),
          ];

    final subtitleShadows = isDarkHero
        ? const [
            Shadow(
              color: Color(0xE605161E),
              blurRadius: 14,
              offset: Offset(0, 1),
            ),
            Shadow(
              color: Color(0xCC05161E),
              blurRadius: 4,
              offset: Offset(0, 1),
            ),
          ]
        : const [
            Shadow(
              color: Color(0xF5FFFFFF),
              blurRadius: 12,
              offset: Offset(0, 1),
            ),
            Shadow(
              color: Color(0xE0FFFFFF),
              blurRadius: 4,
              offset: Offset(0, 0),
            ),
          ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        final hideDecorations = w <= 320 || textScale >= 1.6;
        final isDesktop = w >= 900;
        final isTablet = w >= 560 && !isDesktop;
        final useFrosted =
            !hideDecorations &&
            !applyScrim &&
            typography == StudioHeroTypography.frostedPlate;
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
            ? 192.0
            : isTablet
            ? 168.0
            : 126.0;
        final foregroundBoxWidth = isDesktop
            ? 216.0
            : isTablet
            ? 186.0
            : 128.0;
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

        final textAlign = centered ? TextAlign.center : TextAlign.start;
        final crossAlign = centered
            ? CrossAxisAlignment.center
            : CrossAxisAlignment.start;

        final rawCopyBlock = Column(
          crossAxisAlignment: crossAlign,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (headerWidget != null) ...[
              headerWidget!,
              const SizedBox(height: 10),
            ],
            if (eyebrow != null && eyebrow!.trim().isNotEmpty) ...[
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: isDarkHero
                      ? const Color(0x990F172A)
                      : const Color(0xD8FFFFFF),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: isDarkHero
                        ? Colors.white.withAlpha(64)
                        : const Color(0xFFB6DDD0),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (eyebrowIcon != null) ...[
                      Icon(eyebrowIcon, size: 13, color: eyebrowColor),
                      const SizedBox(width: 5),
                    ],
                    Flexible(
                      child: Text(
                        eyebrow!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: eyebrowColor,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.25,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
            ],
            Semantics(
              header: true,
              child: Text(
                title,
                textAlign: textAlign,
                style: TextStyle(
                  color: titleColor,
                  fontSize: isDesktop
                      ? 28
                      : (isTablet ? 24 : (w <= 380 ? 19 : 21.5)),
                  fontWeight: FontWeight.w800,
                  height: 1.14,
                  letterSpacing: -0.45,
                  shadows: hideDecorations || useFrosted ? null : titleShadows,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: textAlign,
              style: TextStyle(
                color: subtitleColor,
                fontSize: isDesktop ? 14 : 13,
                fontWeight: FontWeight.w600,
                height: 1.4,
                shadows: hideDecorations || useFrosted ? null : subtitleShadows,
              ),
            ),
            if (metaChips.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                alignment: centered
                    ? WrapAlignment.center
                    : WrapAlignment.start,
                children: [
                  for (final chip in metaChips)
                    _HeroPillChip(chip: chip, isDarkHero: isDarkHero),
                ],
              ),
            ],
            if (bottomSlot != null) ...[
              const SizedBox(height: 12),
              bottomSlot!,
            ],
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
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                  ),
                  onPressed: onCtaPressed,
                  icon: Icon(ctaIcon, size: 17),
                  label: Text(ctaLabel!),
                ),
              ),
            ],
          ],
        );

        final copyBlock = useFrosted
            ? ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                  child: Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: isDesktop ? 20 : 14,
                      vertical: isDesktop ? 16 : 12,
                    ),
                    decoration: BoxDecoration(
                      color: isDarkHero
                          ? const Color(0x94081924)
                          : const Color(0xCCFFFFFF),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: isDarkHero
                            ? Colors.white.withAlpha(56)
                            : Colors.white.withAlpha(235),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: isDarkHero
                              ? const Color(0x33041018)
                              : const Color(0x140F766E),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: rawCopyBlock,
                  ),
                ),
              )
            : rawCopyBlock;

        final effectiveScrimAlpha = applyScrim
            ? (scrimOpacity.clamp(0.0, 1.0) * 255).round()
            : 0;
        final widthFactor = w <= 380
            ? 0.64
            : copyWidthFraction.clamp(0.45, 0.72);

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
                // Layer 1: Natural background WebP (full brightness, no scrim by default)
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
                // Layer 2: Optional localized scrim (OFF by default)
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
                // Layer 3 & 4: Foreground (bottom-right, contain) + Adaptive copy
                if (!hasForeground)
                  Padding(
                    padding: EdgeInsets.all(
                      isDesktop
                          ? AppSpacing.lg + 4
                          : (isTablet ? AppSpacing.lg : AppSpacing.md + 2),
                    ),
                    child: hideDecorations || centered
                        ? Align(
                            alignment: centered
                                ? Alignment.center
                                : Alignment.centerLeft,
                            child: copyBlock,
                          )
                        : hugCopyWidth
                        ? Align(
                            alignment: Alignment.centerLeft,
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                maxWidth: w * widthFactor,
                              ),
                              child: copyBlock,
                            ),
                          )
                        : FractionallySizedBox(
                            widthFactor: widthFactor,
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
                          flex: w <= 420 ? 58 : 56,
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Padding(
                              padding: EdgeInsets.fromLTRB(
                                isDesktop
                                    ? AppSpacing.lg + 4
                                    : AppSpacing.md + 2,
                                isDesktop ? AppSpacing.lg : AppSpacing.md,
                                AppSpacing.xs + 2,
                                isDesktop ? AppSpacing.lg : AppSpacing.md,
                              ),
                              child: copyBlock,
                            ),
                          ),
                        ),
                        Expanded(
                          flex: w <= 420 ? 42 : 44,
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
                                  key:
                                      foregroundKey ??
                                      ValueKey('studio-fg-$foregroundAsset'),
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

class _HeroPillChip extends StatefulWidget {
  const _HeroPillChip({required this.chip, required this.isDarkHero});

  final StudioHeroMetaChip chip;
  final bool isDarkHero;

  @override
  State<_HeroPillChip> createState() => _HeroPillChipState();
}

class _HeroPillChipState extends State<_HeroPillChip>
    with RefreshSpinPulse<_HeroPillChip> {
  bool get _isRefresh =>
      widget.chip.spinning ||
      widget.chip.icon == Icons.refresh_rounded ||
      widget.chip.icon == Icons.refresh;

  void _handleTap() {
    final cb = widget.chip.onTap;
    if (cb == null) return;
    if (_isRefresh) triggerRefreshPulse();
    cb();
  }

  @override
  Widget build(BuildContext context) {
    final chip = widget.chip;
    final isDarkHero = widget.isDarkHero;
    final bg = chip.emphasized
        ? (isDarkHero ? Colors.white : AppColors.teal700)
        : (isDarkHero ? const Color(0xAA0F172A) : const Color(0xDBFFFFFF));
    final fg = chip.emphasized
        ? (isDarkHero ? AppColors.navy900 : Colors.white)
        : (isDarkHero ? const Color(0xFFE6F7F1) : AppColors.navy900);
    final border = chip.emphasized
        ? Colors.transparent
        : (isDarkHero ? Colors.white.withAlpha(64) : const Color(0xFFC2E3D7));

    final pill = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5.5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (chip.icon != null) ...[
            if (_isRefresh)
              SpinningRefreshIcon(
                icon: chip.icon!,
                size: 13.5,
                color: fg,
                spinning: chip.spinning || isSpinPulseActive,
              )
            else
              Icon(chip.icon, size: 13.5, color: fg),
            const SizedBox(width: 5),
          ],
          Flexible(
            child: Text(
              chip.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: fg,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );

    if (chip.onTap == null) return pill;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: _handleTap,
        borderRadius: BorderRadius.circular(999),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 32),
          child: Center(widthFactor: 1, child: pill),
        ),
      ),
    );
  }
}
