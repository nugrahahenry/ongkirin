import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/theme/ui_palette.dart';
import '../../core/widgets/ongkirin_components.dart';
import 'tools_availability_panel.dart';

/// Isolated visual preview for UI-08 Courier Acquisition Review RC1.
///
/// Does NOT modify `NeutralCourierBadge`, `assets/couriers/`, API mappings,
/// backend, or feature gates. Compares:
/// - 5 existing installed badges (`jne`, `jnt`, `lion`, `pos`, `sap`/`sapx`)
/// - 5 preview candidates (`sicepat`, `ide`, `tiki`, `spx`, `wahana`)
/// - 1 conditional dark badge (`sentral` on `#0F172A`, white wordmark)
/// - 2 HOLD fallbacks (`ninja` 20x8 too low-res, `rex` brand unconfirmed)
/// - 1 unknown code + missing-asset fallback toggle
class CourierLogoUi08Preview extends StatefulWidget {
  const CourierLogoUi08Preview({super.key, this.simulateMissingAssets = false});

  final bool simulateMissingAssets;

  static const String sicepat = 'assets/couriers_ui08_preview/sicepat.png';
  static const String ide = 'assets/couriers_ui08_preview/ide.png';
  static const String tiki = 'assets/couriers_ui08_preview/tiki.png';
  static const String spx = 'assets/couriers_ui08_preview/spx.png';
  static const String wahana = 'assets/couriers_ui08_preview/wahana.png';
  static const String sentral = 'assets/couriers_ui08_preview/sentral.png';

  @override
  State<CourierLogoUi08Preview> createState() => _CourierLogoUi08PreviewState();
}

enum _BadgeGroup { existing, candidate, conditional, hold, unknown }

class _CourierEntry {
  const _CourierEntry({
    required this.code,
    required this.brand,
    required this.group,
    required this.note,
    this.assetPath,
    this.darkBg = false,
    this.padding = 4,
    this.useExistingBadge = false,
  });

  final String code;
  final String brand;
  final _BadgeGroup group;
  final String note;
  final String? assetPath;
  final bool darkBg;
  final double padding;
  final bool useExistingBadge;
}

const _entries = <_CourierEntry>[
  // 5 existing installed (plus sap / sapx alias check)
  _CourierEntry(
    code: 'jne',
    brand: 'JNE',
    group: _BadgeGroup.existing,
    note: 'Existing · assets/couriers/jne.png',
    useExistingBadge: true,
  ),
  _CourierEntry(
    code: 'jnt',
    brand: 'J&T Express',
    group: _BadgeGroup.existing,
    note: 'Existing · assets/couriers/jnt.png',
    useExistingBadge: true,
  ),
  _CourierEntry(
    code: 'lion',
    brand: 'Lion Parcel',
    group: _BadgeGroup.existing,
    note: 'Existing · dark navy #0F172A',
    useExistingBadge: true,
  ),
  _CourierEntry(
    code: 'pos',
    brand: 'Pos Indonesia',
    group: _BadgeGroup.existing,
    note: 'Existing · assets/couriers/pos.png',
    useExistingBadge: true,
  ),
  _CourierEntry(
    code: 'sap',
    brand: 'SAP Express (alias sap)',
    group: _BadgeGroup.existing,
    note: 'Existing · alias sap → sapx.png',
    useExistingBadge: true,
  ),
  _CourierEntry(
    code: 'sapx',
    brand: 'SAP Express (alias sapx)',
    group: _BadgeGroup.existing,
    note: 'Existing · alias sapx → sapx.png',
    useExistingBadge: true,
  ),
  // 5 new UI-08 preview candidates
  _CourierEntry(
    code: 'sicepat',
    brand: 'SiCepat',
    group: _BadgeGroup.candidate,
    note: 'UI-08 preview candidate · 320×85',
    assetPath: CourierLogoUi08Preview.sicepat,
  ),
  _CourierEntry(
    code: 'ide',
    brand: 'ID Express',
    group: _BadgeGroup.candidate,
    note: 'UI-08 preview candidate · 320×267',
    assetPath: CourierLogoUi08Preview.ide,
  ),
  _CourierEntry(
    code: 'tiki',
    brand: 'TIKI',
    group: _BadgeGroup.candidate,
    note: 'UI-08 preview candidate · 320×65',
    assetPath: CourierLogoUi08Preview.tiki,
  ),
  _CourierEntry(
    code: 'spx',
    brand: 'SPX Express',
    group: _BadgeGroup.candidate,
    note: 'UI-08 preview candidate · 320×128',
    assetPath: CourierLogoUi08Preview.spx,
  ),
  _CourierEntry(
    code: 'wahana',
    brand: 'Wahana',
    group: _BadgeGroup.candidate,
    note: 'UI-08 preview candidate · 326×102',
    assetPath: CourierLogoUi08Preview.wahana,
  ),
  // 1 conditional dark badge
  _CourierEntry(
    code: 'sentral',
    brand: 'Sentral Cargo',
    group: _BadgeGroup.conditional,
    note: 'Conditional · navy #0F172A (wordmark putih)',
    assetPath: CourierLogoUi08Preview.sentral,
    darkBg: true,
    padding: 4,
  ),
  // 2 HOLD + 1 unknown fallback
  _CourierEntry(
    code: 'ninja',
    brand: 'Ninja Xpress',
    group: _BadgeGroup.hold,
    note: 'HOLD · original 20×8 px (no upscale/redraw)',
  ),
  _CourierEntry(
    code: 'rex',
    brand: 'REX',
    group: _BadgeGroup.hold,
    note: 'HOLD · identitas brand belum terkonfirmasi',
  ),
  _CourierEntry(
    code: 'kurir_x',
    brand: 'Kurir Tidak Dikenal',
    group: _BadgeGroup.unknown,
    note: 'Unknown code → neutral truck fallback',
  ),
];

class _CourierLogoUi08PreviewState extends State<CourierLogoUi08Preview> {
  bool _missingOverride = false;
  bool get _simulateMissing => widget.simulateMissingAssets || _missingOverride;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const OngkirinHeader(
        title: 'UI-08 Courier Logo Preview · RC1',
        light: true,
        backgroundAsset: 'assets/brand/motifs/brand-bg-header-wave-mint.png',
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 960),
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
                _buildComparisonCard(),
                const SizedBox(height: AppSpacing.md),
                _buildSampleResultCards(),
              ],
            ),
          ),
        ),
      ),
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
            'ISOLATED PREVIEW · UI-08 RC1 · NO PRODUCTION CHANGE',
            style: TextStyle(
              color: AppColors.teal700,
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.7,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Perbandingan badge 52 × 40 dp vs 80 × 40 dp',
            style: TextStyle(
              color: AppColors.navy900,
              fontSize: 21,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            '5 logo existing dipertahankan · 5 kandidat PNG baru · Sentral Cargo conditional (#0F172A) · Ninja Xpress & REX tetap HOLD (neutral fallback). Tanpa dependency SVG.',
            style: TextStyle(
              color: UiPalette.textSecondary,
              fontSize: 13,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 10),
          FilterChip(
            key: const ValueKey('ui08-toggle-missing'),
            label: const Text('Uji fallback aset hilang'),
            selected: _simulateMissing,
            onSelected: widget.simulateMissingAssets
                ? null
                : (v) => setState(() => _missingOverride = v),
          ),
        ],
      ),
    );
  }

  Widget _buildComparisonCard() {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadii.card + 2),
        border: Border.all(color: const Color(0xFFE2ECE8)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Daftar semua kurir & alias',
            style: TextStyle(
              color: AppColors.navy900,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Seluruh logo memakai BoxFit.contain, accessible label live, dan fallback ikon truk netral.',
            style: TextStyle(color: UiPalette.textSecondary, fontSize: 12.5),
          ),
          const SizedBox(height: AppSpacing.md),
          for (var i = 0; i < _entries.length; i++) ...[
            if (i > 0) const Divider(height: 18, color: Color(0xFFE8EFEC)),
            _buildEntryRow(_entries[i]),
          ],
        ],
      ),
    );
  }

  Widget _buildEntryRow(_CourierEntry entry) {
    final badge52 = _renderBadge(entry, width: 52, height: 40);
    final badge80 = _renderBadge(entry, width: 80, height: 40);
    final (chipText, chipBg, chipFg) = switch (entry.group) {
      _BadgeGroup.existing => (
        'Existing',
        const Color(0xFFE6F6EE),
        const Color(0xFF166534),
      ),
      _BadgeGroup.candidate => (
        'Candidate',
        const Color(0xFFE0F2FE),
        const Color(0xFF075985),
      ),
      _BadgeGroup.conditional => (
        'Conditional',
        const Color(0xFFFFF3DC),
        const Color(0xFF92400E),
      ),
      _BadgeGroup.hold => (
        'HOLD',
        const Color(0xFFFDECEC),
        const Color(0xFF991B1B),
      ),
      _BadgeGroup.unknown => (
        'Fallback',
        const Color(0xFFF1F5F9),
        const Color(0xFF334155),
      ),
    };

    return LayoutBuilder(
      builder: (context, constraints) {
        final stack = constraints.maxWidth < 460;
        final info = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  entry.brand,
                  style: const TextStyle(
                    color: AppColors.navy900,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: chipBg,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    chipText,
                    style: TextStyle(
                      color: chipFg,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              'code: ${entry.code} · ${entry.note}',
              style: const TextStyle(
                color: UiPalette.textSecondary,
                fontSize: 12,
              ),
            ),
          ],
        );

        final badges = Wrap(
          spacing: 12,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _labeledBadge('52×40', badge52),
            _labeledBadge('80×40', badge80),
          ],
        );

        if (stack) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [info, const SizedBox(height: 10), badges],
          );
        }
        return Row(
          children: [
            Expanded(child: info),
            const SizedBox(width: 12),
            badges,
          ],
        );
      },
    );
  }

  Widget _labeledBadge(String label, Widget badge) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        badge,
        const SizedBox(height: 3),
        Text(
          label,
          style: const TextStyle(
            color: UiPalette.textMuted,
            fontSize: 10,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }

  Widget _renderBadge(
    _CourierEntry entry, {
    required double width,
    required double height,
  }) {
    if (entry.useExistingBadge && !_simulateMissing) {
      if (width <= 52) {
        return NeutralCourierBadge(
          courierName: entry.brand,
          courierCode: entry.code,
          size: height,
        );
      }
      // Show wider comparison container reusing the existing installed PNG.
      final path = switch (entry.code) {
        'jne' => 'assets/couriers/jne.png',
        'jnt' => 'assets/couriers/jnt.png',
        'lion' => 'assets/couriers/lion.png',
        'pos' => 'assets/couriers/pos.png',
        'sap' || 'sapx' => 'assets/couriers/sapx.png',
        _ => null,
      };
      return _customPreviewBadge(
        label: entry.brand,
        assetPath: path,
        width: width,
        height: height,
        darkBg: entry.code == 'lion',
        padding: entry.code == 'pos' ? 0 : 4,
      );
    }

    final path = _simulateMissing
        ? 'assets/couriers_ui08_preview/__missing__.png'
        : entry.assetPath;
    if (path == null) {
      return NeutralCourierBadge(
        courierName: entry.brand,
        courierCode: entry.code,
        size: height,
      );
    }
    return _customPreviewBadge(
      label: entry.brand,
      assetPath: path,
      width: width,
      height: height,
      darkBg: entry.darkBg,
      padding: entry.padding,
    );
  }

  Widget _customPreviewBadge({
    required String label,
    required String? assetPath,
    required double width,
    required double height,
    required bool darkBg,
    required double padding,
  }) {
    final fallback = Icon(
      Icons.local_shipping_outlined,
      size: height * 0.52,
      color: darkBg ? Colors.white : AppColors.teal700,
    );
    return Semantics(
      label: 'Kurir $label',
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: darkBg ? AppColors.navy900 : Colors.white,
          borderRadius: BorderRadius.circular(AppRadii.input),
          border: Border.all(
            color: darkBg ? AppColors.navy900 : const Color(0xFFE2E8F0),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        padding: EdgeInsets.all(padding),
        alignment: Alignment.center,
        child: assetPath == null
            ? fallback
            : Image.asset(
                assetPath,
                fit: BoxFit.contain,
                excludeFromSemantics: true,
                errorBuilder: (_, _, _) => fallback,
              ),
      ),
    );
  }

  Widget _buildSampleResultCards() {
    final samples = <(_CourierEntry, String, String)>[
      (_entries.firstWhere((e) => e.code == 'sicepat'), 'REG', '2–3 hari'),
      (_entries.firstWhere((e) => e.code == 'sentral'), 'DARAT', '3–5 hari'),
      (_entries.firstWhere((e) => e.code == 'ninja'), 'STANDARD', '2–4 hari'),
    ];
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadii.card + 2),
        border: Border.all(color: const Color(0xFFE2ECE8)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Simulasi kartu hasil ongkir (tanpa harga/API)',
            style: TextStyle(
              color: AppColors.navy900,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Memeriksa ruang horizontal 80 × 40 dp di viewport sempit (320 dp) dan text scale besar.',
            style: TextStyle(color: UiPalette.textSecondary, fontSize: 12.5),
          ),
          const SizedBox(height: AppSpacing.md),
          for (final (entry, service, eta) in samples)
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FBFA),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFDCE6E2)),
              ),
              child: Row(
                children: [
                  _renderBadge(entry, width: 80, height: 40),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${entry.brand} · $service',
                          style: const TextStyle(
                            color: AppColors.navy900,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          'ETA ilustratif: $eta',
                          style: const TextStyle(
                            color: UiPalette.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
