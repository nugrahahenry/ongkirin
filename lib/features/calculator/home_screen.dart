import 'package:flutter/material.dart';

import '../../core/config/app_config.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/theme/ui_palette.dart';
import '../../core/widgets/asset_artwork.dart';
import '../../core/widgets/ongkirin_components.dart';
import '../../core/widgets/ongkirin_skeleton.dart';
import '../../data/models/location_reference.dart';
import '../location_search/location_search_sheet.dart';
import '../result/result_screen.dart';
import '../tools/tools_availability_panel.dart';
import 'calculator_controller.dart';

class HomeScreen extends StatefulWidget {
  final CalculatorController controller;
  final VoidCallback onOpenApiSetup;
  final VoidCallback? onOpenAccount;
  final VoidCallback? onOpenCommerce;

  const HomeScreen({
    super.key,
    required this.controller,
    required this.onOpenApiSetup,
    this.onOpenAccount,
    this.onOpenCommerce,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final TextEditingController _weightController;

  CalculatorController get controller => widget.controller;
  VoidCallback get onOpenApiSetup => widget.onOpenApiSetup;

  @override
  void initState() {
    super.initState();
    _weightController = TextEditingController(text: controller.weightText);
    controller.addListener(_syncWeightField);
  }

  @override
  void dispose() {
    controller.removeListener(_syncWeightField);
    _weightController.dispose();
    super.dispose();
  }

  void _syncWeightField() {
    final value = controller.weightText;
    if (_weightController.text != value) {
      _weightController.value = TextEditingValue(
        text: value,
        selection: TextSelection.collapsed(offset: value.length),
      );
    }
    if (mounted) setState(() {});
  }

  Future<void> _pickLocation(
    BuildContext context, {
    required bool origin,
  }) async {
    if (!controller.hasApiKey) {
      onOpenApiSetup();
      return;
    }
    final result = await showModalBottomSheet<LocationReference>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.slate50,
      builder: (_) => LocationSearchSheet(
        apiKey: controller.apiKey ?? '',
        service: controller.service,
        title: origin ? 'Pilih kota asal' : 'Pilih kota tujuan',
        recentLocations: origin ? const [] : controller.recentDestinations,
        onUseCurrentLocation: origin ? controller.resolveCurrentOrigin : null,
      ),
    );
    if (result == null) return;
    if (origin) {
      controller.setOrigin(result);
    } else {
      controller.setDestination(result);
    }
  }

  Future<void> _calculate(BuildContext context) async {
    await controller.calculate();
    if (!context.mounted) return;
    if (controller.status == CalculationStatus.success ||
        controller.status == CalculationStatus.empty) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ResultScreen(
            controller: controller,
            snapshot: controller.snapshot,
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final validation = controller.validationMessage;
    final canCalculate = validation == null && !controller.isLoading;

    final isWide = MediaQuery.sizeOf(context).width >= AppSizes.wideBreakpoint;
    return Scaffold(
      backgroundColor: AppColors.slate50,
      appBar: OngkirinHeader(
        title: 'Cek Ongkir',
        titleWidget: isWide
            ? const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Cek Ongkir',
                    style: TextStyle(
                      color: AppColors.navy900,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      height: 1.1,
                    ),
                  ),
                  Text(
                    'Bandingkan tarif dan estimasi pengiriman',
                    style: TextStyle(
                      color: AppColors.slate500,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              )
            : const OngkirinBrandMark(compact: true),
        light: true,
        backgroundAsset: 'assets/brand/motifs/brand-bg-header-wave-mint.png',
        onBack: () => Navigator.of(context).maybePop(),
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final horizontalPadding = width >= AppSizes.formMaxWidth
                ? (width - AppSizes.formMaxWidth) / 2
                : AppSpacing.lg;
            return ListView(
              padding: EdgeInsets.fromLTRB(
                horizontalPadding,
                AppSpacing.lg,
                horizontalPadding,
                AppSpacing.xxl,
              ),
              children: [
                _buildIntro(),
                if (!controller.hasApiKey) ...[
                  const SizedBox(height: AppSpacing.md),
                  _buildApiWarning(),
                ],
                const SizedBox(height: AppSpacing.lg),
                _buildLocationCard(context),
                const SizedBox(height: AppSpacing.md),
                _buildWeightCard(),
                const SizedBox(height: AppSpacing.md),
                _buildCourierCard(),
                if (controller.origin != null ||
                    controller.destination != null ||
                    controller.weightText.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.md),
                  _buildSummaryCard(),
                ],
                if (controller.errorMessage != null &&
                    controller.status == CalculationStatus.failure) ...[
                  const SizedBox(height: AppSpacing.md),
                  _buildErrorCard(context),
                ],
                const SizedBox(height: AppSpacing.lg),
                _buildCalculateButton(context, canCalculate),
                if (controller.isLoading) ...[
                  const SizedBox(height: AppSpacing.lg),
                  const OngkirinShippingResultsSkeleton(count: 3),
                ],
                if (validation != null && controller.hasApiKey) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    validation,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppColors.slate500,
                      fontSize: 12,
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildIntro() {
    return LayoutBuilder(
      builder: (context, constraints) {
        const copy = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Cek Ongkir',
              style: TextStyle(
                color: AppColors.navy900,
                fontSize: 25,
                fontWeight: FontWeight.w900,
              ),
            ),
            SizedBox(height: AppSpacing.sm),
            Text(
              'Hitung estimasi ongkos kirim paketmu dengan cepat dan mudah.',
              style: TextStyle(
                color: AppColors.slate500,
                height: 1.35,
                fontSize: 14,
              ),
            ),
          ],
        );
        final largeText =
            MediaQuery.textScalerOf(context).scale(14) / 14 >= 1.5;
        final showArt = constraints.maxWidth >= 340 && !largeText;
        final artSize = constraints.maxWidth < 400 ? 84.0 : 108.0;
        final content = !showArt
            ? copy
            : Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const Expanded(child: copy),
                  const SizedBox(width: AppSpacing.sm),
                  SizedBox(
                    width: artSize,
                    height: artSize,
                    child: AssetArtwork(
                      key: const ValueKey('rin-calculator-artwork'),
                      assetPath: 'assets/hero/rin-calculator-branded-512.webp',
                      semanticLabel: 'Ilustrasi Rin untuk Cek Ongkir',
                      fit: BoxFit.contain,
                      fallbackBuilder: (_) =>
                          const OngkirinParcelIllustration(compact: true),
                    ),
                  ),
                ],
              );
        return DecoratedBox(
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFFD8F2E8), Color(0xFFF3FAF7), Color(0xFFFFF8EC)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(AppRadii.card + 4),
            border: Border.all(color: const Color(0xFFC8E7DC)),
            boxShadow: [
              BoxShadow(
                color: AppColors.teal700.withAlpha(18),
                blurRadius: 16,
                offset: const Offset(0, 6),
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
                      opacity: .22,
                      child: Image.asset(
                        'assets/brand/motifs/brand-bg-editorial-journey-warm.png',
                        fit: BoxFit.cover,
                        alignment: Alignment.bottomRight,
                        excludeFromSemantics: true,
                        errorBuilder: (_, _, _) => const SizedBox.shrink(),
                      ),
                    ),
                  ),
                ),
                const Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Color(0xFAD8F2E8),
                          Color(0xE6EAF6F0),
                          Color(0x00FFF8EC),
                        ],
                        stops: [0, .58, .92],
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.lg,
                    AppSpacing.md,
                    AppSpacing.lg,
                  ),
                  child: content,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildApiWarning() {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF3D6),
        borderRadius: BorderRadius.circular(AppRadii.input),
        border: Border.all(color: AppColors.amber500.withAlpha(100)),
      ),
      child: Row(
        children: [
          const Icon(Icons.cloud_off_rounded, color: Color(0xFFA16207)),
          const SizedBox(width: AppSpacing.md),
          const Expanded(
            child: Text(
              'Layanan cek ongkir belum terhubung.',
              style: TextStyle(
                color: Color(0xFF854D0E),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          TextButton(onPressed: onOpenApiSetup, child: const Text('Atur')),
        ],
      ),
    );
  }

  Widget _buildLocationCard(BuildContext context) {
    return _FormCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _SectionLabel(
            icon: Icons.location_on_rounded,
            title: 'Lokasi pengiriman',
          ),
          const SizedBox(height: AppSpacing.md),
          _buildLocationField(
            context,
            label: 'Lokasi asal',
            value: controller.origin,
            icon: Icons.trip_origin_rounded,
            onTap: () => _pickLocation(context, origin: true),
          ),
          const SizedBox(height: AppSpacing.sm),
          Center(
            child: IconButton.filledTonal(
              tooltip: 'Tukar asal dan tujuan',
              onPressed:
                  controller.origin == null && controller.destination == null
                  ? null
                  : controller.swapLocations,
              icon: const Icon(Icons.swap_vert_rounded),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          _buildLocationField(
            context,
            label: 'Lokasi tujuan',
            value: controller.destination,
            icon: Icons.location_on_rounded,
            onTap: () => _pickLocation(context, origin: false),
            accent: AppColors.amber500,
          ),
        ],
      ),
    );
  }

  Widget _buildWeightCard() {
    final validDraft = controller.weightInGrams != null;
    return _FormCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionLabel(
            icon: Icons.scale_rounded,
            title: 'Berat paket',
            trailing: TextButton.icon(
              onPressed: () => controller.setWeightPreset(1000),
              icon: const Icon(Icons.refresh_rounded, size: 17),
              label: const Text('Reset berat'),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          LayoutBuilder(
            builder: (context, constraints) {
              final input = TextField(
                controller: _weightController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                onChanged: controller.setWeight,
                decoration: InputDecoration(
                  labelText: 'Berat',
                  suffixText: controller.weightUnit,
                ),
              );
              final units = SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'gram', label: Text('gram')),
                  ButtonSegment(value: 'kg', label: Text('kg')),
                ],
                selected: {controller.weightUnit},
                onSelectionChanged: validDraft
                    ? (selection) => controller.setWeightUnit(selection.first)
                    : null,
                showSelectedIcon: false,
              );
              final largeText =
                  MediaQuery.textScalerOf(context).scale(14) / 14 >= 1.5;
              if (constraints.maxWidth < 340 || largeText) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    input,
                    const SizedBox(height: AppSpacing.sm),
                    Align(alignment: Alignment.centerLeft, child: units),
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: input),
                  const SizedBox(width: AppSpacing.sm),
                  units,
                ],
              );
            },
          ),
          const SizedBox(height: AppSpacing.md),
          _buildWeightPresets(enabled: validDraft),
        ],
      ),
    );
  }

  Widget _buildCourierCard() {
    final selected = controller.selectedCourier;
    return _FormCard(
      child: Semantics(
        button: true,
        label: 'Kurir ${selected.label}. Ubah pilihan kurir.',
        child: InkWell(
          onTap: _openCourierSelection,
          borderRadius: BorderRadius.circular(AppRadii.input),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
            child: Row(
              children: [
                NeutralCourierBadge(
                  courierName: selected.label,
                  courierCode: selected.code,
                  size: 48,
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Pilih kurir',
                        style: TextStyle(
                          color: AppColors.slate500,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        selected.label,
                        style: const TextStyle(
                          color: AppColors.navy900,
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        selected.code == AppConfig.allCouriers
                            ? 'Bandingkan layanan kurir yang dikonfigurasi.'
                            : 'Tarif dihitung untuk layanan kurir ini.',
                        style: const TextStyle(
                          color: AppColors.slate500,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.slate500,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openCourierSelection() async {
    final selected = await showModalBottomSheet<CourierChoice>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _CourierSelectionSheet(
        choices: AppConfig.courierOptions,
        selectedCode: controller.selectedCourier.code,
        isAvailable: controller.isCourierAvailable,
      ),
    );
    if (selected == null || !mounted) return;
    controller.setCourier(selected);
  }

  Widget _buildWeightPresets({required bool enabled}) {
    const presets = <({String label, int grams})>[
      (label: '250 g', grams: 250),
      (label: '500 g', grams: 500),
      (label: '1 kg', grams: 1000),
      (label: '2 kg', grams: 2000),
    ];
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: presets
          .map(
            (preset) => OutlinedButton.icon(
              onPressed: enabled
                  ? () => controller.addWeight(preset.grams)
                  : null,
              icon: const Icon(Icons.add_rounded, size: 17),
              label: Text(preset.label),
            ),
          )
          .toList(),
    );
  }

  Widget _buildCalculateButton(BuildContext context, bool canCalculate) {
    return ConstrainedBox(
      constraints: const BoxConstraints(
        minHeight: AppSizes.primaryActionMinHeight,
      ),
      child: FilledButton.icon(
        onPressed: canCalculate ? () => _calculate(context) : null,
        icon: controller.isLoading
            ? const SizedBox(
                height: 20,
                width: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.calculate_rounded),
        label: Text(
          controller.isLoading ? 'Menghitung...' : 'Hitung Ongkos Kirim',
          textAlign: TextAlign.center,
        ),
      ),
    );
  }

  Widget _buildSummaryCard() {
    final weight = controller.weightInGrams;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.infoSurface,
        borderRadius: BorderRadius.circular(AppRadii.input),
        border: Border.all(color: AppColors.teal500.withAlpha(65)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.receipt_long_rounded, color: AppColors.teal700),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              '${controller.origin?.name ?? 'Asal belum dipilih'} → '
              '${controller.destination?.name ?? 'Tujuan belum dipilih'}\n'
              'Berat ${weight == null ? 'belum diisi' : '$weight gram'} · '
              '${controller.selectedCourier.label}',
              style: const TextStyle(
                color: AppColors.teal700,
                height: 1.4,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLocationField(
    BuildContext context, {
    required String label,
    required LocationReference? value,
    required IconData icon,
    required VoidCallback onTap,
    Color? accent,
  }) {
    return Semantics(
      button: true,
      label: '$label ${value?.name ?? 'Pilih lokasi'}',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadii.input),
        child: InputDecorator(
          decoration: InputDecoration(
            labelText: label,
            prefixIcon: Icon(icon, color: accent ?? AppColors.teal700),
            suffixIcon: const Icon(Icons.keyboard_arrow_down_rounded),
          ),
          child: value == null
              ? const Text(
                  'Pilih kota / kecamatan',
                  style: TextStyle(color: AppColors.slate500),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      value.name,
                      style: const TextStyle(
                        color: AppColors.navy900,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (value.hierarchyLabel != value.name) ...[
                      const SizedBox(height: 2),
                      Text(
                        value.hierarchyLabel,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.slate500,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ],
                ),
        ),
      ),
    );
  }

  Widget _buildErrorCard(BuildContext context) {
    final isKeyError = controller.errorMessage!.toLowerCase().contains(
      'api key',
    );
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: const Color(0xFFFEE2E2),
        borderRadius: BorderRadius.circular(AppRadii.input),
        border: Border.all(color: AppColors.coral600.withAlpha(70)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.error_outline_rounded,
                color: AppColors.coral600,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  controller.errorMessage!,
                  style: const TextStyle(
                    color: Color(0xFF991B1B),
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              OutlinedButton.icon(
                onPressed: controller.isLoading
                    ? null
                    : () => _calculate(context),
                icon: const Icon(Icons.refresh_rounded, size: 17),
                label: const Text('Coba lagi'),
              ),
              if (isKeyError && !AppConfig.usesWebProxy)
                OutlinedButton.icon(
                  onPressed: onOpenApiSetup,
                  icon: const Icon(Icons.settings_outlined, size: 17),
                  label: const Text('Atur API'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _FormCard extends StatelessWidget {
  final Widget child;

  const _FormCard({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadii.card + 2),
        border: Border.all(color: const Color(0xFFE2ECE8)),
        boxShadow: [
          BoxShadow(
            color: AppColors.navy900.withAlpha(10),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final IconData icon;
  final String title;
  final Widget? trailing;

  const _SectionLabel({required this.icon, required this.title, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.xs,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppColors.mint, Color(0xFFCCEBE0)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(11),
              ),
              alignment: Alignment.center,
              child: Icon(icon, color: AppColors.teal700, size: 21),
            ),
            const SizedBox(width: AppSpacing.sm + 2),
            Flexible(
              child: Text(
                title,
                style: const TextStyle(
                  color: UiPalette.navy,
                  fontSize: 17.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
        ?trailing,
      ],
    );
  }
}

class _CourierSelectionSheet extends StatelessWidget {
  final List<CourierChoice> choices;
  final String selectedCode;
  final bool Function(CourierChoice) isAvailable;

  const _CourierSelectionSheet({
    required this.choices,
    required this.selectedCode,
    required this.isAvailable,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.slate50,
      borderRadius: const BorderRadius.vertical(
        top: Radius.circular(AppRadii.sheet),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.md,
          AppSpacing.lg,
          AppSpacing.lg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.slate200,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            const Row(
              children: [
                Icon(Icons.local_shipping_outlined, color: AppColors.teal700),
                SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text(
                    'Pilih kurir',
                    style: TextStyle(
                      color: AppColors.navy900,
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            const Text(
              'Pilih satu kurir atau Semua kurir yang didukung provider.',
              style: TextStyle(color: AppColors.slate500),
            ),
            const SizedBox(height: AppSpacing.md),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: choices.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(height: AppSpacing.sm),
                itemBuilder: (context, index) {
                  final choice = choices[index];
                  final available = isAvailable(choice);
                  final selected = choice.code == selectedCode;
                  return Semantics(
                    selected: selected,
                    button: true,
                    label: choice.label,
                    child: ListTile(
                      minTileHeight: AppSizes.minTouch,
                      enabled: available,
                      onTap: available
                          ? () => Navigator.of(context).pop(choice)
                          : null,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadii.input),
                        side: BorderSide(
                          color: selected
                              ? AppColors.teal700
                              : AppColors.slate200,
                          width: selected ? 1.5 : 1,
                        ),
                      ),
                      tileColor: selected ? AppColors.mint : Colors.white,
                      leading: NeutralCourierBadge(
                        courierName: choice.label,
                        courierCode: choice.code,
                        size: 40,
                      ),
                      title: Text(choice.label),
                      subtitle: available
                          ? null
                          : const Text('Belum tersedia untuk rute ini.'),
                      trailing: Icon(
                        selected
                            ? Icons.radio_button_checked_rounded
                            : Icons.radio_button_unchecked_rounded,
                        color: available
                            ? AppColors.teal700
                            : AppColors.slate500,
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              'Tarif tetap berasal dari respons RajaOngkir. Logo kurir belum ditampilkan karena aset resmi runtime belum tersedia.',
              style: const TextStyle(
                color: AppColors.slate500,
                fontSize: 12,
                height: 1.35,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
