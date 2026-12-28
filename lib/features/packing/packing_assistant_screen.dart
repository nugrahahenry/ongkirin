import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/theme/ui_palette.dart';
import '../../core/widgets/asset_artwork.dart';
import '../../core/widgets/ongkirin_components.dart';
import 'packing_rule_engine.dart';

/// Isolated presentation shell for the Ongkirin Packing Assistant.
///
/// Uses [PackingRuleEngine] with reference box candidates strictly for
/// dimension-only guidance. Does not register a production route and never
/// claims protection ratings, load capacity, or safety guarantees.
class PackingAssistantScreen extends StatefulWidget {
  const PackingAssistantScreen({super.key, this.candidates, this.onBack});

  final List<PackingCandidate>? candidates;
  final VoidCallback? onBack;

  @override
  State<PackingAssistantScreen> createState() => _PackingAssistantScreenState();
}

enum _ProtectionChoice { standard, extra, maximum }

class _PackingAssistantScreenState extends State<PackingAssistantScreen> {
  final _lengthController = TextEditingController(text: '20');
  final _widthController = TextEditingController(text: '15');
  final _heightController = TextEditingController(text: '10');
  final _weightController = TextEditingController(text: '500');

  PackingItemKind _itemKind = PackingItemKind.fragile;
  _ProtectionChoice _protection = _ProtectionChoice.extra;
  late PackingRecommendation _recommendation;

  late final PackingRuleEngine _engine = PackingRuleEngine(
    widget.candidates ?? e8PackingReferenceCandidates(),
  );

  @override
  void initState() {
    super.initState();
    _recompute();
  }

  @override
  void dispose() {
    _lengthController.dispose();
    _widthController.dispose();
    _heightController.dispose();
    _weightController.dispose();
    super.dispose();
  }

  int? _parseStrictPositiveInt(String raw) {
    final trimmed = raw.trim();
    if (!RegExp(r'^[0-9]+$').hasMatch(trimmed)) return null;
    final parsed = int.tryParse(trimmed);
    if (parsed == null || parsed <= 0) return null;
    return parsed;
  }

  void _recompute() {
    final l = _parseStrictPositiveInt(_lengthController.text) ?? -1;
    final w = _parseStrictPositiveInt(_widthController.text) ?? -1;
    final h = _parseStrictPositiveInt(_heightController.text) ?? -1;
    final weight = _parseStrictPositiveInt(_weightController.text) ?? -1;
    _recommendation = _engine.recommend(
      PackingInput(
        dimensionsCm: [l, w, h],
        weightGrams: weight,
        itemKind: _itemKind,
        extraProtection: _protection != _ProtectionChoice.standard,
      ),
    );
  }

  void _applyAndRecompute(VoidCallback mutate) {
    setState(() {
      mutate();
      _recompute();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: OngkirinHeader(
        title: 'Asisten Packing',
        light: true,
        backgroundAsset: 'assets/brand/motifs/brand-bg-header-wave-mint.png',
        onBack: widget.onBack,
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
                _buildIntroBanner(),
                const SizedBox(height: AppSpacing.md),
                _buildFormCard(),
                const SizedBox(height: AppSpacing.md),
                _buildProtectionSelector(),
                const SizedBox(height: AppSpacing.md),
                _buildRecommendationCard(),
                const SizedBox(height: AppSpacing.md),
                _buildExplodedLayerGuide(),
                const SizedBox(height: AppSpacing.lg),
                _buildFragileGuide(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildIntroBanner() {
    return Container(
      decoration: BoxDecoration(
        gradient: AppGradients.signatureMint,
        borderRadius: BorderRadius.circular(AppRadii.card + 4),
        border: Border.all(color: const Color(0xFFC2E3D7)),
        boxShadow: [
          BoxShadow(
            color: AppColors.teal700.withAlpha(14),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadii.card + 4),
        child: Stack(
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: Opacity(
                  opacity: 0.24,
                  child: Image.asset(
                    'assets/brand/motifs/brand-bg-header-wave-mint.png',
                    fit: BoxFit.cover,
                    alignment: Alignment.topRight,
                    excludeFromSemantics: true,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: Colors.white.withAlpha(224),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFC2E3D7)),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.teal700.withAlpha(18),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    alignment: Alignment.center,
                    child: const Icon(
                      Icons.inventory_2_rounded,
                      color: AppColors.teal700,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'ASISTEN PACKING · PREVIEW',
                          style: TextStyle(
                            color: AppColors.teal700,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.7,
                          ),
                        ),
                        SizedBox(height: 3),
                        Text(
                          'Panduan ukuran kemasan',
                          style: TextStyle(
                            color: AppColors.navy900,
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.3,
                          ),
                        ),
                        SizedBox(height: 5),
                        Text(
                          PackingRecommendation.sizeOnlyNotice,
                          style: TextStyle(
                            color: UiPalette.textSecondary,
                            fontSize: 13.5,
                            height: 1.42,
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
      ),
    );
  }

  Widget _card({required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadii.card + 2),
        border: Border.all(color: const Color(0xFFDDEAE5)),
        boxShadow: [
          BoxShadow(
            color: AppColors.navy900.withAlpha(9),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _buildFormCard() {
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Ukuran & jenis barang',
            style: TextStyle(
              color: AppColors.navy900,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          LayoutBuilder(
            builder: (context, constraints) {
              final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
              final fields = [
                _intField(
                  key: const ValueKey('packing-length'),
                  label: 'Panjang (cm)',
                  controller: _lengthController,
                ),
                _intField(
                  key: const ValueKey('packing-width'),
                  label: 'Lebar (cm)',
                  controller: _widthController,
                ),
                _intField(
                  key: const ValueKey('packing-height'),
                  label: 'Tinggi (cm)',
                  controller: _heightController,
                ),
                _intField(
                  key: const ValueKey('packing-weight'),
                  label: 'Berat (gram)',
                  controller: _weightController,
                ),
              ];
              if (constraints.maxWidth >= 600 && scale < 1.5) {
                return Row(
                  children: [
                    for (var i = 0; i < fields.length; i++) ...[
                      if (i > 0) const SizedBox(width: 10),
                      Expanded(child: fields[i]),
                    ],
                  ],
                );
              }
              return Column(
                children: [
                  for (var i = 0; i < fields.length; i++) ...[
                    if (i > 0) const SizedBox(height: 10),
                    fields[i],
                  ],
                ],
              );
            },
          ),
          const SizedBox(height: AppSpacing.md),
          const Text(
            'Jenis barang',
            style: TextStyle(
              color: AppColors.navy900,
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final kind in PackingItemKind.values)
                ChoiceChip(
                  label: Text(_kindLabel(kind)),
                  selected: _itemKind == kind,
                  onSelected: (_) => _applyAndRecompute(() => _itemKind = kind),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _intField({
    required Key key,
    required String label,
    required TextEditingController controller,
  }) {
    return TextField(
      key: key,
      controller: controller,
      keyboardType: TextInputType.number,
      onChanged: (_) => _applyAndRecompute(() {}),
      decoration: InputDecoration(labelText: label, isDense: true),
    );
  }

  Widget _buildProtectionSelector() {
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Preferensi bantalan (preview)',
            style: TextStyle(
              color: AppColors.navy900,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Ilustrasi hanya membantu perbandingan visual ruang dalam; logika ukuran memakai buffer standar atau ekstra.',
            style: TextStyle(color: AppColors.slate500, fontSize: 12.5),
          ),
          const SizedBox(height: AppSpacing.md),
          LayoutBuilder(
            builder: (context, constraints) {
              final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
              final rowMode = constraints.maxWidth >= 560 && scale < 1.4;
              final cards = [
                _protectionCard(
                  choice: _ProtectionChoice.standard,
                  title: 'Standar',
                  subtitle: 'Buffer dasar · kardus standar',
                  assetPath:
                      'assets/packing/edu-packing-protection-standard-cr01-rc1-256w.webp',
                  fallbackIcon: Icons.inventory_2_outlined,
                ),
                _protectionCard(
                  choice: _ProtectionChoice.extra,
                  title: 'Ekstra',
                  subtitle: 'Buffer ekstra · bubble + kraft',
                  assetPath:
                      'assets/packing/edu-packing-protection-extra-512w.webp',
                  fallbackIcon: Icons.layers_outlined,
                ),
                _protectionCard(
                  choice: _ProtectionChoice.maximum,
                  title: 'Maksimal',
                  subtitle: 'Buffer ekstra · bantalan sudut',
                  assetPath:
                      'assets/packing/edu-packing-protection-maximum-512w.webp',
                  fallbackIcon: Icons.shield_outlined,
                ),
              ];
              if (!rowMode) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < cards.length; i++) ...[
                      if (i > 0) const SizedBox(height: 10),
                      cards[i],
                    ],
                  ],
                );
              }
              return IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < cards.length; i++) ...[
                      if (i > 0) const SizedBox(width: 10),
                      Expanded(child: cards[i]),
                    ],
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _protectionCard({
    required _ProtectionChoice choice,
    required String title,
    required String subtitle,
    required String? assetPath,
    required IconData fallbackIcon,
  }) {
    final selected = _protection == choice;
    final subtitleColor = selected
        ? UiPalette.textSecondary
        : UiPalette.textMuted;
    return Semantics(
      button: true,
      selected: selected,
      label: '$title. $subtitle',
      excludeSemantics: true,
      onTap: () => _applyAndRecompute(() => _protection = choice),
      child: Material(
        color: selected ? const Color(0xFFEAF7F2) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          key: ValueKey('protection-${choice.name}'),
          borderRadius: BorderRadius.circular(14),
          onTap: () => _applyAndRecompute(() => _protection = choice),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: selected ? AppColors.teal700 : const Color(0xFFDCE6E2),
                width: selected ? 1.6 : 1,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                SizedBox(
                  width: 84,
                  height: 84,
                  child: assetPath == null
                      ? DecoratedBox(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFFDCE6E2)),
                          ),
                          child: Icon(
                            fallbackIcon,
                            size: 34,
                            color: UiPalette.textSecondary,
                          ),
                        )
                      : AssetArtwork(
                          assetPath: assetPath,
                          semanticLabel: '',
                          fit: BoxFit.contain,
                          fallbackBuilder: (_) => Center(
                            child: Icon(
                              fallbackIcon,
                              size: 34,
                              color: UiPalette.textSecondary,
                            ),
                          ),
                        ),
                ),
                const SizedBox(height: 10),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppColors.navy900,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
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
    );
  }

  Widget _buildRecommendationCard() {
    final rec = _recommendation;
    final req = rec.requiredDimensionsCm;
    final dimText = req.length == 3
        ? '${req[0]} × ${req[1]} × ${req[2]} cm'
        : '—';
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                rec.isFit ? Icons.check_circle_outline : Icons.info_outline,
                color: rec.isFit ? AppColors.teal700 : AppColors.warning,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  rec.isFit
                      ? 'Kandidat referensi: ${rec.candidate!.sku}'
                      : 'Belum ada kandidat cocok',
                  style: const TextStyle(
                    color: AppColors.navy900,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Ruang dalam minimum (dengan buffer): $dimText',
            style: const TextStyle(
              color: AppColors.navy900,
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            rec.message,
            style: const TextStyle(
              color: AppColors.slate500,
              fontSize: 13,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildExplodedLayerGuide() {
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final showArt = scale < 1.6;
    const layers = <String>[
      '1. Barang rapuh di tengah (ilustrasi)',
      '2. Lapisan bubble wrap',
      '3. Kertas kraft / pengisi rongga',
      '4. Kardus luar pelindung',
    ];
    final labels = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Ilustrasi susunan lapisan untuk membantu pemahaman posisi pelindung (tanpa klaim ukuran atau jaminan kekuatan):',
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
            'Susunan lapisan ilustratif',
            style: TextStyle(
              color: AppColors.navy900,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          LayoutBuilder(
            builder: (context, constraints) {
              final art = showArt
                  ? Center(
                      child: ConstrainedBox(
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
                              assetPath:
                                  'assets/packing/edu-packing-fragile-exploded-cr02-rc1-512w.webp',
                              semanticLabel: '',
                              fit: BoxFit.contain,
                              fallbackBuilder: (_) => const Center(
                                child: Padding(
                                  padding: EdgeInsets.all(24),
                                  child: Icon(
                                    Icons.layers_outlined,
                                    size: 36,
                                    color: UiPalette.textSecondary,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    )
                  : const SizedBox.shrink();
              if (!showArt) return labels;
              if (constraints.maxWidth >= 560) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    art,
                    const SizedBox(width: AppSpacing.lg),
                    Expanded(child: labels),
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  art,
                  const SizedBox(height: AppSpacing.md),
                  labels,
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildFragileGuide() {
    const steps = <_GuideStepData>[
      _GuideStepData(
        step: 1,
        title: 'Bungkus Barang',
        body:
            'Lapisi barang dengan pelindung sesuai bentuk sebelum masuk kardus.',
        icon: Icons.layers_outlined,
        assetPath: 'assets/packing/edu-packing-fragile-wrap-cr03-rc1-512w.webp',
        holdNote: null,
      ),
      _GuideStepData(
        step: 2,
        title: 'Siapkan Kardus',
        body: 'Gunakan kardus dengan ruang buffer di seluruh sisi dalam.',
        icon: Icons.inventory_2_outlined,
        assetPath: null,
        holdNote: 'Ilustrasi menunggu persetujuan reuse icon.',
      ),
      _GuideStepData(
        step: 3,
        title: 'Isi Ruang Kosong',
        body:
            'Tambahkan pengisi rongga agar barang tidak bergeser saat pengiriman.',
        icon: Icons.grid_view_rounded,
        assetPath: 'assets/packing/edu-packing-fragile-fill-cr04-rc2-512w.webp',
        holdNote: null,
      ),
      _GuideStepData(
        step: 4,
        title: 'Tutup dan Rekatkan',
        body:
            'Rekatkan lipatan kardus dengan lakban secara rata di sepanjang sambungan.',
        icon: Icons.inventory_outlined,
        assetPath: 'assets/packing/edu-packing-fragile-seal-512w.webp',
        holdNote: null,
      ),
      _GuideStepData(
        step: 5,
        title: 'Beri Tanda Fragile',
        body:
            'Tempel label barang pecah belah di sisi kardus yang mudah terlihat.',
        icon: Icons.warning_amber_rounded,
        assetPath: 'assets/packing/edu-packing-fragile-label-512w.webp',
        holdNote: null,
      ),
    ];

    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Panduan 5 langkah (barang fragile)',
            style: TextStyle(
              color: AppColors.navy900,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Langkah 2 memakai fallback teks menunggu persetujuan reuse icon; langkah 1, 3, 4, dan 5 memakai ilustrasi panduan.',
            style: TextStyle(color: AppColors.slate500, fontSize: 12.5),
          ),
          const SizedBox(height: AppSpacing.md),
          for (var i = 0; i < steps.length; i++) ...[
            if (i > 0) const SizedBox(height: 10),
            _buildGuideStep(steps[i]),
          ],
        ],
      ),
    );
  }

  Widget _buildGuideStep(_GuideStepData data) {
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
            color: AppColors.slate500,
            fontSize: 13,
            height: 1.4,
          ),
        ),
        if (data.holdNote != null) ...[
          const SizedBox(height: 4),
          Text(
            data.holdNote!,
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
                final art = Container(
                  width: sideBySide ? 116 : double.infinity,
                  height: sideBySide ? 92 : 120,
                  color: const Color(0xFFEAF7F2),
                  alignment: Alignment.bottomCenter,
                  child: ExcludeSemantics(
                    child: AssetArtwork(
                      assetPath: data.assetPath,
                      semanticLabel: '',
                      fit: BoxFit.contain,
                      alignment: Alignment.bottomCenter,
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

  String _kindLabel(PackingItemKind kind) => switch (kind) {
    PackingItemKind.regular => 'Reguler',
    PackingItemKind.soft => 'Lunak',
    PackingItemKind.gift => 'Hadiah',
    PackingItemKind.fragile => 'Fragile',
  };
}

class _GuideStepData {
  const _GuideStepData({
    required this.step,
    required this.title,
    required this.body,
    required this.icon,
    required this.assetPath,
    required this.holdNote,
  });

  final int step;
  final String title;
  final String body;
  final IconData icon;
  final String? assetPath;
  final String? holdNote;
}
