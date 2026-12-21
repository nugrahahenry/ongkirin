import 'package:flutter/material.dart';

import '../../core/config/app_config.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/ongkirin_components.dart';
import '../../data/models/location_reference.dart';
import '../location_search/location_search_sheet.dart';
import '../result/result_screen.dart';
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
        MaterialPageRoute(builder: (_) => ResultScreen(controller: controller)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final validation = controller.validationMessage;
    final canCalculate = validation == null && !controller.isLoading;

    return Scaffold(
      backgroundColor: AppColors.slate50,
      appBar: OngkirinHeader(
        title: 'Cek Ongkir',
        titleWidget: const OngkirinBrandMark(compact: true),
        light: true,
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
    return Container(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
      ),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.mint, Color(0xFFF7FCFA)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: AppColors.teal500.withAlpha(35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const Expanded(
            child: Column(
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
            ),
          ),
          const OngkirinParcelIllustration(compact: true),
        ],
      ),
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
          const Icon(Icons.key_rounded, color: Color(0xFFA16207)),
          const SizedBox(width: AppSpacing.md),
          const Expanded(
            child: Text(
              'API key RajaOngkir belum diatur.',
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
    return _FormCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionLabel(
            icon: Icons.scale_rounded,
            title: 'Berat paket',
            trailing: TextButton.icon(
              onPressed: () => controller.setWeight('1'),
              icon: const Icon(Icons.refresh_rounded, size: 17),
              label: const Text('Reset berat'),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: TextField(
                  controller: _weightController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  onChanged: controller.setWeight,
                  decoration: InputDecoration(
                    labelText: 'Berat',
                    suffixText: controller.weightUnit,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'gram', label: Text('gram')),
                  ButtonSegment(value: 'kg', label: Text('kg')),
                ],
                selected: {controller.weightUnit},
                onSelectionChanged: (selection) {
                  controller.setWeightUnit(selection.first);
                },
                showSelectedIcon: false,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          _buildWeightPresets(),
        ],
      ),
    );
  }

  Widget _buildCourierCard() {
    return _FormCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _SectionLabel(
            icon: Icons.local_shipping_rounded,
            title: 'Pilih kurir',
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: AppConfig.courierOptions.map((courier) {
              final available = controller.isCourierAvailable(courier);
              return ChoiceChip(
                label: Text(courier.label),
                selected: controller.selectedCourier.code == courier.code,
                onSelected: available
                    ? (_) => controller.setCourier(courier)
                    : null,
              );
            }).toList(),
          ),
          if (controller.hasAvailabilitySnapshot) ...[
            const SizedBox(height: AppSpacing.sm),
            _buildCourierAvailabilityHint(),
          ],
        ],
      ),
    );
  }

  Widget _buildWeightPresets() {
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
              onPressed: () => controller.addWeight(preset.grams),
              icon: const Icon(Icons.add_rounded, size: 17),
              label: Text(preset.label),
            ),
          )
          .toList(),
    );
  }

  Widget _buildCourierAvailabilityHint() {
    final availableCount = AppConfig.courierOptions
        .where(
          (courier) =>
              courier.code == AppConfig.allCouriers ||
              controller.isCourierAvailable(courier),
        )
        .length;
    return Row(
      children: [
        const Icon(
          Icons.info_outline_rounded,
          size: 15,
          color: AppColors.slate500,
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Text(
            '$availableCount pilihan kurir tersedia untuk rute dan berat ini.',
            style: const TextStyle(color: AppColors.slate500, fontSize: 11),
          ),
        ),
      ],
    );
  }

  Widget _buildCalculateButton(BuildContext context, bool canCalculate) {
    return SizedBox(
      height: AppSizes.primaryActionMinHeight,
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
          child: Text(
            value?.name ?? 'Pilih kota / kecamatan',
            style: TextStyle(
              color: value == null ? AppColors.slate500 : AppColors.navy900,
              fontWeight: value == null ? FontWeight.w400 : FontWeight.w600,
            ),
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
        borderRadius: BorderRadius.circular(AppRadii.card),
        boxShadow: [
          BoxShadow(
            color: AppColors.navy900.withAlpha(10),
            blurRadius: 18,
            offset: const Offset(0, 5),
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
    return Row(
      children: [
        Icon(icon, color: AppColors.teal700, size: 26),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              color: AppColors.navy900,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        ?trailing,
      ],
    );
  }
}
