import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/theme/ui_palette.dart';
import '../../core/widgets/asset_artwork.dart';
import '../../core/widgets/ongkirin_components.dart';
import 'packing_rule_engine.dart';

/// Isolated AG-02 preview widget for Phase 5.0-C.7 corrective Packing candidates.
///
/// Strictly for isolated runtime placement review (`lib/main_packing_preview.dart`).
/// - Preserves existing `PackingAssistantScreen` and `assets/packing/` untouched.
/// - Does NOT enable production routing, feature gates, or new rule-engine tiers.
/// - `Ekstra` and `Maksimal` intentionally share the exact same `extraProtection`
///   boolean in [PackingRuleEngine].
/// - CR-04 RC1, donor attempts, and CR-05 Payment Failed are excluded.
/// - Step 2 (`Siapkan Kardus`) previews reuse of existing category icon
///   `ic-commerce-packaging-128.webp` (isolated preview only).
class PackingC7CorrectivePreview extends StatefulWidget {
  const PackingC7CorrectivePreview({
    super.key,
    this.simulateMissingAssets = false,
    this.rowArtSize = const Size(140, 116),
  });

  final bool simulateMissingAssets;
  final Size rowArtSize;

  static const String cr01Standard256 =
      'assets/packing/edu-packing-protection-standard-cr01-rc1-256w.webp';
  static const String cr02Exploded512 =
      'assets/packing/edu-packing-fragile-exploded-cr02-rc1-512w.webp';
  static const String cr03Wrap512 =
      'assets/packing/edu-packing-fragile-wrap-cr03-rc1-512w.webp';
  static const String cr04FillRc2512 =
      'assets/packing/edu-packing-fragile-fill-cr04-rc2-512w.webp';
  static const String step2CategoryIconReuse =
      'assets/category_icons/ic-commerce-packaging-128.webp';
  static const String existingExtra512 =
      'assets/packing/edu-packing-protection-extra-512w.webp';
  static const String existingMaximum512 =
      'assets/packing/edu-packing-protection-maximum-512w.webp';
  static const String existingStep4Seal512 =
      'assets/packing/edu-packing-fragile-seal-512w.webp';
  static const String existingStep5Label512 =
      'assets/packing/edu-packing-fragile-label-512w.webp';

  @override
  State<PackingC7CorrectivePreview> createState() =>
      _PackingC7CorrectivePreviewState();
}

enum _TierChoice { standard, extra, maximum }

class _PackingC7CorrectivePreviewState
    extends State<PackingC7CorrectivePreview> {
  final _engine = PackingRuleEngine(e8PackingReferenceCandidates());
  _TierChoice _tier = _TierChoice.standard;
  bool _missingOverride = false;

  bool get _hideAssets => widget.simulateMissingAssets || _missingOverride;

  PackingRecommendation get _recommendation => _engine.recommend(
    PackingInput(
      dimensionsCm: const [20, 15, 10],
      weightGrams: 500,
      itemKind: PackingItemKind.fragile,
      extraProtection: _tier != _TierChoice.standard,
    ),
  );

  String _maybeMissing(String path) =>
      _hideAssets ? 'assets/packing/__missing_probe__.webp' : path;

  @override
  Widget build(BuildContext context) {
    final rec = _recommendation;
    return Scaffold(
      appBar: const OngkirinHeader(
        title: 'Packing Corrective Preview · 5.0-C.7',
        light: true,
        backgroundAsset: 'assets/brand/motifs/brand-bg-header-wave-mint.png',
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 920),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.xxl,
              ),
              children: [
                _buildBanner(),
                const SizedBox(height: AppSpacing.md),
                _buildProtectionSelector(),
                const SizedBox(height: AppSpacing.md),
                _buildRecommendationNotice(rec),
                const SizedBox(height: AppSpacing.md),
                _buildCr02ExplodedProposal(),
                const SizedBox(height: AppSpacing.md),
                _buildFragileGuide(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _card({required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadii.card + 2),
        border: Border.all(color: const Color(0xFFE2ECE8)),
      ),
      child: child,
    );
  }

  Widget _buildBanner() {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFD8F2E8), Color(0xFFF3FAF7), Color(0xFFFFF8EC)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(AppRadii.card + 4),
        border: Border.all(color: const Color(0xFFC8E7DC)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'ISOLATED PREVIEW · AG-02 · NO DEPLOYMENT',
            style: TextStyle(
              color: AppColors.teal700,
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.7,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Validasi placement CR-01 s/d CR-04 RC2',
            style: TextStyle(
              color: AppColors.navy900,
              fontSize: 21,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            PackingRecommendation.sizeOnlyNotice,
            style: TextStyle(
              color: UiPalette.textSecondary,
              fontSize: 13.5,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 10),
          FilterChip(
            key: const ValueKey('c7-toggle-missing'),
            label: const Text('Uji fallback aset hilang'),
            selected: _hideAssets,
            onSelected: widget.simulateMissingAssets
                ? null
                : (v) => setState(() => _missingOverride = v),
          ),
        ],
      ),
    );
  }

  Widget _buildProtectionSelector() {
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'CR-01 · Preferensi bantalan (84 × 84 dp)',
            style: TextStyle(
              color: AppColors.navy900,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'CR-01 256w (Standar) dibandingkan dengan aset existing Ekstra & Maksimal. Ekstra dan Maksimal memakai boolean extraProtection yang sama.',
            style: TextStyle(
              color: UiPalette.textSecondary,
              fontSize: 12.5,
              height: 1.4,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          LayoutBuilder(
            builder: (context, constraints) {
              final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
              final rowMode = constraints.maxWidth >= 560 && scale < 1.4;
              final cards = [
                _tierCard(
                  choice: _TierChoice.standard,
                  title: 'Standar',
                  subtitle: 'Buffer dasar · CR-01 RC1 256w',
                  assetPath: PackingC7CorrectivePreview.cr01Standard256,
                  fallbackIcon: Icons.inventory_2_outlined,
                ),
                _tierCard(
                  choice: _TierChoice.extra,
                  title: 'Ekstra',
                  subtitle: 'Buffer ekstra · bubble + kraft',
                  assetPath: PackingC7CorrectivePreview.existingExtra512,
                  fallbackIcon: Icons.layers_outlined,
                ),
                _tierCard(
                  choice: _TierChoice.maximum,
                  title: 'Maksimal',
                  subtitle: 'Buffer ekstra · bantalan sudut',
                  assetPath: PackingC7CorrectivePreview.existingMaximum512,
                  fallbackIcon: Icons.shield_outlined,
                ),
              ];
              if (!rowMode) {
                return Semantics(
                  container: true,
                  label: 'Pilihan tingkat bantalan',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = 0; i < cards.length; i++) ...[
                        if (i > 0) const SizedBox(height: 10),
                        cards[i],
                      ],
                    ],
                  ),
                );
              }
              return Semantics(
                container: true,
                label: 'Pilihan tingkat bantalan',
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = 0; i < cards.length; i++) ...[
                        if (i > 0) const SizedBox(width: 10),
                        Expanded(child: cards[i]),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _tierCard({
    required _TierChoice choice,
    required String title,
    required String subtitle,
    required String assetPath,
    required IconData fallbackIcon,
  }) {
    final selected = _tier == choice;
    return _TierOptionCard(
      key: ValueKey('c7-tier-wrapper-${choice.name}'),
      inkWellKey: ValueKey('c7-tier-${choice.name}'),
      artKey: ValueKey('c7-tier-art-${choice.name}'),
      title: title,
      subtitle: subtitle,
      selected: selected,
      assetPath: _maybeMissing(assetPath),
      fallbackIcon: fallbackIcon,
      onSelect: () => setState(() => _tier = choice),
    );
  }

  Widget _buildRecommendationNotice(PackingRecommendation rec) {
    final dimText = rec.requiredDimensionsCm.length == 3
        ? '${rec.requiredDimensionsCm[0]} × ${rec.requiredDimensionsCm[1]} × ${rec.requiredDimensionsCm[2]} cm'
        : '—';
    return _card(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            rec.isFit ? Icons.check_circle_outline : Icons.info_outline,
            color: AppColors.teal700,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  rec.isFit
                      ? 'Simulasi 20 × 15 × 10 cm (500 g) → ${rec.candidate!.sku}'
                      : 'Belum ada kandidat cocok',
                  style: const TextStyle(
                    color: AppColors.navy900,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'Ruang dalam minimum (buffer ${_tier == _TierChoice.standard ? "standar" : "ekstra"}): $dimText',
                  style: const TextStyle(
                    color: UiPalette.textSecondary,
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCr02ExplodedProposal() {
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final showArt = scale < 1.6;
    const layers = <String>[
      '1. Gelas / barang rapuh (ilustrasi)',
      '2. Lapisan bubble wrap',
      '3. Kertas kraft / pengisi rongga',
      '4. Kardus luar pelindung',
    ];
    final labelsCol = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Susunan lapisan ilustratif (tanpa ukuran atau jaminan kekuatan):',
          style: TextStyle(
            color: UiPalette.textSecondary,
            fontSize: 12.5,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 10),
        for (final layer in layers)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.layers_outlined,
                  size: 16,
                  color: AppColors.teal700,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    layer,
                    style: const TextStyle(
                      color: AppColors.navy900,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );

    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'CR-02 · Diagram terpisah (proposal max 240 × 300 dp)',
            style: TextStyle(
              color: AppColors.navy900,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'G02: APPROVED (isolated preview only · bukan production) — tidak dimasukkan ke selector 84 dp maupun thumbnail panduan.',
            style: TextStyle(
              color: Color(0xFF8A5A00),
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          LayoutBuilder(
            builder: (context, constraints) {
              final artBox = showArt
                  ? Center(
                      child: ConstrainedBox(
                        key: const ValueKey('c7-cr02-bounds'),
                        constraints: const BoxConstraints(
                          maxWidth: 240,
                          maxHeight: 300,
                        ),
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FBFA),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: const Color(0xFFDCE6E2)),
                          ),
                          child: ExcludeSemantics(
                            child: AssetArtwork(
                              assetPath: _maybeMissing(
                                PackingC7CorrectivePreview.cr02Exploded512,
                              ),
                              semanticLabel: '',
                              fit: BoxFit.contain,
                              fallbackBuilder: (_) => const Padding(
                                padding: EdgeInsets.all(24),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.layers_clear_outlined,
                                      size: 36,
                                      color: UiPalette.textSecondary,
                                    ),
                                    SizedBox(height: 8),
                                    Text(
                                      'Fallback diagram teks aktif',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: UiPalette.textSecondary,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    )
                  : const SizedBox.shrink();

              if (!showArt) return labelsCol;
              if (constraints.maxWidth >= 560) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    artBox,
                    const SizedBox(width: AppSpacing.lg),
                    Expanded(child: labelsCol),
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  artBox,
                  const SizedBox(height: AppSpacing.md),
                  labelsCol,
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildFragileGuide() {
    const steps = <_C7StepData>[
      _C7StepData(
        step: 1,
        title: 'Bungkus Barang',
        body:
            'Lapisi barang dengan pelindung sesuai bentuk sebelum masuk kardus.',
        icon: Icons.layers_outlined,
        assetPath: PackingC7CorrectivePreview.cr03Wrap512,
        note: 'CR-03 RC1 · 512w (isolated preview)',
      ),
      _C7StepData(
        step: 2,
        title: 'Siapkan Kardus',
        body: 'Gunakan kardus dengan ruang buffer di seluruh sisi dalam.',
        icon: Icons.inventory_2_outlined,
        assetPath: PackingC7CorrectivePreview.step2CategoryIconReuse,
        note: 'Reuse preview · ic-commerce-packaging-128.webp (isolated only).',
      ),
      _C7StepData(
        step: 3,
        title: 'Isi Ruang Kosong',
        body:
            'Tambahkan pengisi rongga agar barang tidak bergeser saat pengiriman.',
        icon: Icons.grid_view_rounded,
        assetPath: PackingC7CorrectivePreview.cr04FillRc2512,
        note: 'CR-04 RC2 · 512w (RC1 historical excluded)',
      ),
      _C7StepData(
        step: 4,
        title: 'Tutup dan Rekatkan',
        body:
            'Rekatkan lipatan kardus dengan lakban secara rata di sepanjang sambungan.',
        icon: Icons.inventory_outlined,
        assetPath: PackingC7CorrectivePreview.existingStep4Seal512,
        note: null,
      ),
      _C7StepData(
        step: 5,
        title: 'Beri Tanda Fragile',
        body:
            'Tempel label barang pecah belah di sisi kardus yang mudah terlihat.',
        icon: Icons.warning_amber_rounded,
        assetPath: PackingC7CorrectivePreview.existingStep5Label512,
        note: null,
      ),
    ];

    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Panduan 5 langkah (barang fragile) · CR-03 & CR-04 RC2',
            style: TextStyle(
              color: AppColors.navy900,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Row: ${widget.rowArtSize.width.toInt()} × ${widget.rowArtSize.height.toInt()} dp · Stack (< 340 dp): lebar penuh × 120 dp · Text scale ≥ 1.6x kembali ke ikon + teks.',
            style: const TextStyle(
              color: UiPalette.textSecondary,
              fontSize: 12.5,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          for (var i = 0; i < steps.length; i++) ...[
            if (i > 0) const SizedBox(height: 10),
            _buildStepCard(steps[i]),
          ],
        ],
      ),
    );
  }

  Widget _buildStepCard(_C7StepData data) {
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final showArt = data.assetPath != null && scale < 1.6;
    final textCol = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${data.step}. ${data.title}',
          style: const TextStyle(
            color: AppColors.navy900,
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          data.body,
          style: const TextStyle(
            color: UiPalette.textSecondary,
            fontSize: 13,
            height: 1.4,
          ),
        ),
        if (data.note != null) ...[
          const SizedBox(height: 4),
          Text(
            data.note!,
            style: const TextStyle(
              color: Color(0xFF8A5A00),
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ],
    );

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFF8FBFA),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFDCE6E2)),
      ),
      clipBehavior: Clip.antiAlias,
      child: showArt
          ? LayoutBuilder(
              builder: (context, constraints) {
                final sideBySide = constraints.maxWidth >= 340;
                final art = ExcludeSemantics(
                  child: Container(
                    key: ValueKey('c7-step-art-${data.step}'),
                    width: sideBySide
                        ? widget.rowArtSize.width
                        : double.infinity,
                    height: sideBySide ? widget.rowArtSize.height : 120,
                    color: const Color(0xFFEAF7F2),
                    alignment: Alignment.bottomCenter,
                    padding: data.step == 2
                        ? const EdgeInsets.all(14)
                        : EdgeInsets.zero,
                    child: AssetArtwork(
                      assetPath: _maybeMissing(data.assetPath!),
                      semanticLabel: '',
                      fit: BoxFit.contain,
                      alignment: data.step == 2
                          ? Alignment.center
                          : Alignment.bottomCenter,
                      fallbackBuilder: (_) => Center(
                        child: Icon(
                          data.icon,
                          size: 32,
                          color: AppColors.teal700,
                        ),
                      ),
                    ),
                  ),
                );
                if (!sideBySide) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(14),
                        child: textCol,
                      ),
                      art,
                    ],
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: textCol,
                      ),
                    ),
                    art,
                  ],
                );
              },
            )
          : Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: const Color(0xFFEAF7F2),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    alignment: Alignment.center,
                    child: Icon(data.icon, size: 20, color: AppColors.teal700),
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: textCol),
                ],
              ),
            ),
    );
  }
}

class _TierOptionCard extends StatefulWidget {
  const _TierOptionCard({
    super.key,
    required this.inkWellKey,
    required this.artKey,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.assetPath,
    required this.fallbackIcon,
    required this.onSelect,
  });

  final Key inkWellKey;
  final Key artKey;
  final String title;
  final String subtitle;
  final bool selected;
  final String assetPath;
  final IconData fallbackIcon;
  final VoidCallback onSelect;

  @override
  State<_TierOptionCard> createState() => _TierOptionCardState();
}

class _TierOptionCardState extends State<_TierOptionCard> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final selected = widget.selected;
    final bg = selected ? const Color(0xFFEAF7F2) : const Color(0xFFF8FAFC);
    // Uses UiPalette.textSecondary (#475569) on selected mint (#EAF7F2) so
    // contrast stays comfortably above WCAG AA 4.5:1 (fixes 4.325:1 finding).
    final subtitleColor = selected
        ? UiPalette.textSecondary
        : UiPalette.textMuted;

    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      label: '${widget.title}. ${widget.subtitle}',
      excludeSemantics: true,
      onTap: widget.onSelect,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          boxShadow: _focused
              ? const [
                  BoxShadow(
                    color: Color(0x550F766E),
                    blurRadius: 0,
                    spreadRadius: 3,
                  ),
                ]
              : const [],
        ),
        child: Material(
          color: bg,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            key: widget.inkWellKey,
            borderRadius: BorderRadius.circular(14),
            onFocusChange: (value) {
              if (mounted) setState(() => _focused = value);
            },
            onTap: widget.onSelect,
            child: Container(
              constraints: const BoxConstraints(minHeight: 48),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: _focused || selected
                      ? AppColors.teal700
                      : const Color(0xFFDCE6E2),
                  width: _focused ? 2.2 : (selected ? 1.6 : 1),
                ),
              ),
              child: Column(
                children: [
                  SizedBox(
                    key: widget.artKey,
                    width: 84,
                    height: 84,
                    child: AssetArtwork(
                      assetPath: widget.assetPath,
                      semanticLabel: '',
                      fit: BoxFit.contain,
                      fallbackBuilder: (_) => DecoratedBox(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFDCE6E2)),
                        ),
                        child: Icon(
                          widget.fallbackIcon,
                          size: 34,
                          color: UiPalette.textSecondary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    widget.title,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppColors.navy900,
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    widget.subtitle,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: subtitleColor,
                      fontSize: 12,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _C7StepData {
  const _C7StepData({
    required this.step,
    required this.title,
    required this.body,
    required this.icon,
    required this.assetPath,
    required this.note,
  });

  final int step;
  final String title;
  final String body;
  final IconData icon;
  final String? assetPath;
  final String? note;
}
