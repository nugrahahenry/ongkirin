import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/config/supabase_config.dart';
import '../../core/maps/route_map_preview.dart';
import '../../core/navigation/route_launcher.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/theme/ui_palette.dart';
import '../../core/widgets/asset_artwork.dart';
import '../../core/widgets/ongkirin_components.dart';
import '../../data/models/calculation_snapshot.dart';
import '../../data/models/shipping_option.dart';
import '../../data/models/shipping_result_tools.dart';
import '../calculator/calculator_controller.dart';
import '../tools/tools_availability_panel.dart';

enum _ResultFocus { all, cheapest, fastest }

class ResultScreen extends StatefulWidget {
  final CalculatorController controller;
  final CalculationSnapshot? snapshot;

  const ResultScreen({super.key, required this.controller, this.snapshot});

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> {
  _ResultFocus _focus = _ResultFocus.all;
  String? _courierFilterCode;
  late final CalculationSnapshot? _snapshot;

  CalculatorController get controller => widget.controller;

  @override
  void initState() {
    super.initState();
    _snapshot = widget.snapshot ?? controller.snapshot;
  }

  List<ShippingOption> get _sourceOptions =>
      _snapshot?.options ?? controller.options;

  String? get _originName => _snapshot?.origin.name ?? controller.origin?.name;
  String? get _originHierarchy =>
      _snapshot?.origin.hierarchyLabel ?? controller.origin?.hierarchyLabel;
  String? get _destinationName =>
      _snapshot?.destination.name ?? controller.destination?.name;
  String? get _destinationHierarchy =>
      _snapshot?.destination.hierarchyLabel ??
      controller.destination?.hierarchyLabel;
  int? get _weightGrams => _snapshot?.weightGrams ?? controller.weightInGrams;

  String get _focusDescription => switch (_focus) {
    _ResultFocus.all =>
      'Semua layanan ditampilkan sesuai urutan provider. Badge menandai pilihan terbaik.',
    _ResultFocus.cheapest => 'Semua layanan diurutkan dari biaya terendah.',
    _ResultFocus.fastest =>
      'Semua layanan dengan ETA valid diurutkan paling cepat. ETA yang tidak dikenali berada di bawah.',
  };

  List<({String code, String label})> get _courierFilters {
    final labelsByCode = <String, String>{};
    for (final option in _sourceOptions) {
      final code = option.courierCode.trim().toLowerCase();
      if (code.isEmpty) continue;
      labelsByCode.putIfAbsent(
        code,
        () => option.courierName.trim().isEmpty
            ? code.toUpperCase()
            : option.courierName.trim(),
      );
    }
    final filters = [
      (code: 'all', label: 'Semua kurir'),
      ...labelsByCode.entries.map(
        (entry) => (code: entry.key, label: entry.value),
      ),
    ];
    filters.sort((left, right) {
      if (left.code == 'all') return -1;
      if (right.code == 'all') return 1;
      return left.label.compareTo(right.label);
    });
    return filters;
  }

  String get _effectiveCourierFilterCode {
    final filters = _courierFilters.map((item) => item.code).toSet();
    return _courierFilterCode != null && filters.contains(_courierFilterCode)
        ? _courierFilterCode!
        : 'all';
  }

  String get _effectiveCourierFilterLabel {
    final code = _effectiveCourierFilterCode;
    return _courierFilters.firstWhere((item) => item.code == code).label;
  }

  List<ShippingOption> get _courierOptions {
    final activeFilter = _effectiveCourierFilterCode;
    return _sourceOptions
        .where(
          (option) =>
              activeFilter == 'all' || option.courierCode == activeFilter,
        )
        .toList();
  }

  int? get _cheapestCost {
    return ShippingResultTools.cheapestCost(_courierOptions);
  }

  ShippingEtaRange? get _fastestEta {
    return ShippingResultTools.fastestEta(_courierOptions);
  }

  List<ShippingOption> get _visibleOptions {
    final filteredByCourier = _courierOptions;
    if (filteredByCourier.isEmpty) return filteredByCourier;
    final mode = switch (_focus) {
      _ResultFocus.all => ShippingSortMode.all,
      _ResultFocus.cheapest => ShippingSortMode.cheapest,
      _ResultFocus.fastest => ShippingSortMode.fastest,
    };
    return ShippingResultTools.sort(filteredByCourier, mode);
  }

  @override
  Widget build(BuildContext context) {
    final formatter = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    );
    final visibleOptions = _visibleOptions;
    final isWide = MediaQuery.sizeOf(context).width >= AppSizes.wideBreakpoint;
    return Scaffold(
      appBar: OngkirinHeader(
        title: 'Hasil Ongkos Kirim',
        titleWidget: isWide
            ? const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Hasil Ongkos Kirim',
                    style: TextStyle(
                      color: AppColors.navy900,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      height: 1.1,
                    ),
                  ),
                  Text(
                    'Perbandingan layanan & estimasi provider',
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
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: ListView(
              cacheExtent: 2000,
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.md,
                AppSpacing.lg,
                AppSpacing.xxl,
              ),
              children: [
                _buildIntro(),
                _buildSummary(),
                const SizedBox(height: AppSpacing.md),
                if (controller.status == CalculationStatus.empty)
                  _buildEmpty(context)
                else ...[
                  _buildControls(),
                  const SizedBox(height: AppSpacing.md),
                  if (visibleOptions.isEmpty)
                    _buildFilteredEmpty()
                  else ...[
                    _buildResultCount(visibleOptions.length),
                    const SizedBox(height: AppSpacing.sm),
                    ...visibleOptions.map(
                      (option) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _buildOptionCard(option, formatter),
                      ),
                    ),
                  ],
                ],
                const SizedBox(height: AppSpacing.md),
                _buildRouteCard(),
                const SizedBox(height: AppSpacing.md),
                ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: AppSizes.minTouch,
                  ),
                  child: OutlinedButton.icon(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.edit_rounded),
                    label: const Text('Ubah parameter'),
                  ),
                ),
              ],
            ),
          ),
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
              'Hasil Ongkos Kirim',
              style: TextStyle(
                color: AppColors.navy900,
                fontSize: 24,
                fontWeight: FontWeight.w900,
              ),
            ),
            SizedBox(height: AppSpacing.xs),
            Text(
              'Bandingkan layanan berdasarkan tarif dan estimasi provider.',
              style: TextStyle(color: AppColors.slate500, height: 1.35),
            ),
          ],
        );
        final largeText =
            MediaQuery.textScalerOf(context).scale(14) / 14 >= 1.5;
        final content = constraints.maxWidth < 360 || largeText
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  copy,
                  const Align(
                    alignment: Alignment.centerRight,
                    child: OngkirinParcelIllustration(compact: true),
                  ),
                ],
              )
            : Row(
                children: [
                  const Expanded(child: copy),
                  const SizedBox(width: AppSpacing.sm),
                  const OngkirinParcelIllustration(compact: true),
                ],
              );
        return Container(
          margin: const EdgeInsets.only(bottom: AppSpacing.md),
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
                blurRadius: 14,
                offset: const Offset(0, 5),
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
                      opacity: .20,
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
                          Color(0xE0EAF6F0),
                          Color(0x00FFF8EC),
                        ],
                        stops: [0, .54, .90],
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.md,
                    AppSpacing.md,
                    AppSpacing.md,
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

  Widget _buildSummary() {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadii.card + 2),
        border: Border.all(color: const Color(0xFFE2ECE8)),
        boxShadow: [
          BoxShadow(
            color: AppColors.navy900.withAlpha(8),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _summaryLocation(
            icon: Icons.trip_origin_rounded,
            label: 'Asal',
            name: _originName,
            hierarchy: _originHierarchy,
            color: AppColors.teal700,
          ),
          const SizedBox(height: AppSpacing.sm),
          _summaryLocation(
            icon: Icons.location_on_rounded,
            label: 'Tujuan',
            name: _destinationName,
            hierarchy: _destinationHierarchy,
            color: AppColors.amber500,
          ),
          const Divider(height: AppSpacing.lg),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.xs,
            children: [
              const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.scale_outlined, color: AppColors.teal700),
                  SizedBox(width: AppSpacing.sm),
                  Text(
                    'Berat paket',
                    style: TextStyle(color: AppColors.slate500),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppColors.mint,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${_weightGrams ?? 0} g',
                  style: const TextStyle(
                    color: AppColors.teal700,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _summaryLocation({
    required IconData icon,
    required String label,
    required String? name,
    required String? hierarchy,
    required Color color,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: color),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(color: AppColors.slate500)),
              const SizedBox(height: AppSpacing.xs),
              Text(
                name ?? '-',
                style: const TextStyle(
                  color: AppColors.navy900,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (hierarchy != null && hierarchy != name) ...[
                const SizedBox(height: 2),
                Text(
                  hierarchy,
                  style: const TextStyle(
                    color: AppColors.slate500,
                    fontSize: 12,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildRouteCard() {
    final origin = _originHierarchy ?? _originName;
    final destination = _destinationHierarchy ?? _destinationName;
    final canOpenRoute = origin != null && destination != null;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFEFF6FF), Color(0xFFF8FBFF)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(AppRadii.card + 2),
        border: Border.all(color: const Color(0xFFBFDBFE)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.map_outlined, color: Color(0xFF1D4ED8)),
              SizedBox(width: 8),
              Text(
                'Rute perjalanan',
                style: TextStyle(
                  color: Color(0xFF1E3A8A),
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'Lihat gambaran rute kendaraan dan estimasi perjalanan. Estimasi paket tetap mengikuti RajaOngkir.',
            style: TextStyle(color: Color(0xFF334155), height: 1.4),
          ),
          if (canOpenRoute && SupabaseConfig.e8RouteMapEnabled) ...[
            const SizedBox(height: 12),
            RouteMapPreview(origin: origin, destination: destination),
            const SizedBox(height: 8),
            const Text(
              'Rute mobil memakai Leaflet dan OpenStreetMap. Estimasi ongkir tetap mengikuti RajaOngkir.',
              style: TextStyle(color: Color(0xFF64748B), fontSize: 12),
            ),
          ] else ...[
            const SizedBox(height: 12),
            _buildMapSetupHint(),
          ],
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: canOpenRoute
                  ? () => openDrivingRoute(
                      origin: origin,
                      destination: destination,
                    )
                  : null,
              icon: const Icon(Icons.open_in_new_rounded),
              label: const Text('Buka rute di Google Maps'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMapSetupHint() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withAlpha(170),
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline_rounded, size: 19, color: Color(0xFF1D4ED8)),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'Peta interaktif masih dikunci untuk review E8. Tombol rute eksternal hanya berjalan setelah Anda menekannya.',
              style: TextStyle(
                color: Color(0xFF334155),
                fontSize: 12,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildControls() {
    final formatter = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    );
    final cheapestOption = _courierOptions
        .where((option) => option.cost == _cheapestCost)
        .firstOrNull;
    final fastestEta = _fastestEta;
    final fastestOption = fastestEta == null
        ? null
        : _courierOptions
              .where(
                (option) =>
                    option.eta?.lowerMinutes == fastestEta.lowerMinutes &&
                    option.eta?.upperMinutes == fastestEta.upperMinutes,
              )
              .firstOrNull;
    String compactCourier(ShippingOption option) {
      final raw = option.courierName.trim();
      if (raw.length <= 14) return raw;
      return option.courierCode.trim().toUpperCase();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (cheapestOption != null || fastestOption != null) ...[
          LayoutBuilder(
            builder: (context, constraints) {
              final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
              final stack = constraints.maxWidth < 340 || textScale >= 1.45;
              final cards = <Widget>[
                if (cheapestOption != null)
                  _RecommendationCard(
                    badge: 'Hemat',
                    courierName: compactCourier(cheapestOption),
                    service: cheapestOption.service,
                    priceLabel: formatter.format(cheapestOption.cost),
                    etaLabel: cheapestOption.etd.trim().isEmpty
                        ? 'Estimasi belum tersedia'
                        : cheapestOption.etd,
                    accent: const Color(0xFFB45309),
                    gradient: const LinearGradient(
                      colors: [Color(0xFFFFF8E6), Color(0xFFFFF0C7)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderColor: AppColors.amber500.withAlpha(110),
                    icon: Icons.savings_outlined,
                    onTap: () => _showServiceDetail(cheapestOption, formatter),
                  ),
                if (fastestOption != null)
                  _RecommendationCard(
                    badge: 'Cepat',
                    courierName: compactCourier(fastestOption),
                    service: fastestOption.service,
                    priceLabel: formatter.format(fastestOption.cost),
                    etaLabel: fastestOption.etd.trim().isEmpty
                        ? 'Estimasi belum tersedia'
                        : fastestOption.etd,
                    accent: AppColors.teal700,
                    gradient: const LinearGradient(
                      colors: [Color(0xFFE5FAF3), Color(0xFFCDEEE3)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderColor: AppColors.teal700.withAlpha(85),
                    icon: Icons.bolt_rounded,
                    onTap: () => _showServiceDetail(fastestOption, formatter),
                  ),
              ];
              if (stack || cards.length == 1) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < cards.length; i++) ...[
                      if (i > 0) const SizedBox(height: AppSpacing.sm),
                      cards[i],
                    ],
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: cards[0]),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(child: cards[1]),
                ],
              );
            },
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        const Text(
          'Bandingkan pilihan',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _FilterPill(
              label: 'Semua hasil',
              icon: Icons.list_alt_rounded,
              selected: _focus == _ResultFocus.all,
              onTap: () => setState(() {
                _focus = _ResultFocus.all;
              }),
            ),
            _FilterPill(
              label: 'Termurah',
              icon: Icons.payments_outlined,
              selected: _focus == _ResultFocus.cheapest,
              onTap: () => setState(() {
                _focus = _ResultFocus.cheapest;
              }),
            ),
            _FilterPill(
              label: 'Tercepat',
              icon: Icons.bolt_rounded,
              selected: _focus == _ResultFocus.fastest,
              onTap: () => setState(() {
                _focus = _ResultFocus.fastest;
              }),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          _focusDescription,
          style: const TextStyle(color: Color(0xFF64748B), fontSize: 12),
        ),
        const SizedBox(height: 16),
        DropdownButtonFormField<String>(
          key: ValueKey(_effectiveCourierFilterCode),
          initialValue: _effectiveCourierFilterCode,
          decoration: const InputDecoration(
            labelText: 'Filter kurir',
            prefixIcon: Icon(Icons.filter_alt_outlined),
          ),
          items: _courierFilters
              .map(
                (courier) => DropdownMenuItem(
                  value: courier.code,
                  child: Text(courier.label),
                ),
              )
              .toList(),
          onChanged: (value) {
            if (value == null) return;
            setState(() {
              _courierFilterCode = value == 'all' ? null : value;
            });
          },
        ),
      ],
    );
  }

  Widget _buildOptionCard(ShippingOption option, NumberFormat formatter) {
    final isCheapest = option.cost == _cheapestCost;
    final eta = option.eta;
    final fastestEta = _fastestEta;
    final isFastest =
        eta != null &&
        fastestEta != null &&
        eta.lowerMinutes == fastestEta.lowerMinutes &&
        eta.upperMinutes == fastestEta.upperMinutes;
    final labels = _labelsFor(isCheapest: isCheapest, isFastest: isFastest);
    final highlighted = isFastest || isCheapest;
    final highlightColor = isFastest ? AppColors.teal700 : AppColors.amber500;
    return Semantics(
      button: true,
      label: '${option.courierName} ${option.service}. Buka detail layanan.',
      child: InkWell(
        onTap: () => _showServiceDetail(option, formatter),
        borderRadius: BorderRadius.circular(AppRadii.card + 2),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            gradient: isFastest
                ? const LinearGradient(
                    colors: [Color(0xFFE8FAF4), Color(0xFFF6FDFA)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  )
                : highlighted
                ? const LinearGradient(
                    colors: [Color(0xFFFFF8E6), Color(0xFFFFFCF3)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  )
                : null,
            color: highlighted ? null : Colors.white,
            borderRadius: BorderRadius.circular(AppRadii.card + 2),
            border: Border.all(
              color: highlighted ? highlightColor : const Color(0xFFE2ECE8),
              width: highlighted ? 1.5 : 1,
            ),
            boxShadow: [
              BoxShadow(
                color: AppColors.navy900.withAlpha(highlighted ? 12 : 7),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
              final wide = constraints.maxWidth >= 560 && textScale < 1.35;
              final info = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${option.courierName} · ${option.service}',
                    style: const TextStyle(
                      color: AppColors.navy900,
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                    ),
                  ),
                  if (labels.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: labels
                          .map(
                            (label) => _Badge(
                              label: label,
                              accent: label.toLowerCase().contains('cepat'),
                            ),
                          )
                          .toList(),
                    ),
                  ],
                  if (!wide) ...[
                    const SizedBox(height: 8),
                    Text(
                      formatter.format(option.cost),
                      style: const TextStyle(
                        color: AppColors.navy900,
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -.3,
                      ),
                    ),
                  ],
                  const SizedBox(height: 4),
                  Text(
                    'Estimasi kirim ${option.etd}',
                    style: const TextStyle(color: Color(0xFF64748B)),
                  ),
                  if (option.description.trim().isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      option.description,
                      style: const TextStyle(
                        color: Color(0xFF64748B),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ],
              );
              return Row(
                crossAxisAlignment: wide
                    ? CrossAxisAlignment.center
                    : CrossAxisAlignment.start,
                children: [
                  NeutralCourierBadge(
                    courierName: option.courierName,
                    courierCode: option.courierCode,
                    size: 46,
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: info),
                  if (wide) ...[
                    const SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          formatter.format(option.cost),
                          style: const TextStyle(
                            color: AppColors.navy900,
                            fontSize: 21,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -.3,
                          ),
                        ),
                        const SizedBox(height: 2),
                        const Text(
                          'Lihat detail',
                          style: TextStyle(
                            color: AppColors.teal700,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(width: 4),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.slate500,
                    size: 20,
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Future<void> _showServiceDetail(
    ShippingOption option,
    NumberFormat formatter,
  ) async {
    final eta = option.etd.trim().isEmpty
        ? 'Estimasi belum tersedia'
        : option.etd.trim();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Material(
          color: Colors.white,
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
              crossAxisAlignment: CrossAxisAlignment.start,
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
                Row(
                  children: [
                    NeutralCourierBadge(
                      courierName: option.courierName,
                      courierCode: option.courierCode,
                      size: 44,
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Text(
                        '${option.courierName} · ${option.service}',
                        style: const TextStyle(
                          color: AppColors.navy900,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),
                _detailFact(
                  label: 'Estimasi ongkir',
                  value: formatter.format(option.cost),
                ),
                const SizedBox(height: AppSpacing.md),
                _detailFact(label: 'Estimasi tiba', value: eta),
                if (option.description.trim().isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.md),
                  _detailFact(
                    label: 'Keterangan provider',
                    value: option.description.trim(),
                  ),
                ],
                const SizedBox(height: AppSpacing.lg),
                const Text(
                  'Tarif dan estimasi mengikuti respons RajaOngkir dan dapat berubah sesuai provider.',
                  style: TextStyle(
                    color: AppColors.slate500,
                    fontSize: 12,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Kembali ke perbandingan'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _detailFact({required String label, required String value}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: AppColors.slate500)),
        const SizedBox(height: AppSpacing.xs),
        Text(
          value,
          style: const TextStyle(
            color: AppColors.navy900,
            fontSize: 17,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }

  List<String> _labelsFor({required bool isCheapest, required bool isFastest}) {
    switch (_focus) {
      case _ResultFocus.cheapest:
        return isCheapest ? const ['Pilihan termurah'] : const [];
      case _ResultFocus.fastest:
        return isFastest ? const ['Pilihan tercepat'] : const [];
      case _ResultFocus.all:
        if (isCheapest && isFastest) return const ['Termurah & tercepat'];
        return [if (isCheapest) 'Termurah', if (isFastest) 'Tercepat'];
    }
  }

  Widget _buildEmpty(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        children: [
          if (scale < 1.8)
            SizedBox(
              width: 120,
              height: 120,
              child: AssetArtwork(
                key: const ValueKey('no-courier-artwork'),
                assetPath: 'assets/states/state-no-courier-512.webp',
                semanticLabel: 'Ilustrasi belum ada layanan kurir tersedia',
                fit: BoxFit.contain,
                fallbackBuilder: (_) => const Icon(
                  Icons.inventory_2_outlined,
                  color: Color(0xFF64748B),
                  size: 42,
                ),
              ),
            )
          else
            const Icon(
              Icons.inventory_2_outlined,
              color: Color(0xFF64748B),
              size: 42,
            ),
          const SizedBox(height: 12),
          const Text(
            'Belum ada layanan tersedia',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
          ),
          const SizedBox(height: 6),
          const Text(
            'Coba ubah rute, berat, atau pilihan kurir.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Color(0xFF64748B)),
          ),
        ],
      ),
    );
  }

  Widget _buildFilteredEmpty() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        children: [
          const Text(
            'Tidak ada layanan yang cocok dengan filter ini.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Color(0xFF64748B)),
          ),
          const SizedBox(height: 12),
          TextButton.icon(
            onPressed: () => setState(() {
              _focus = _ResultFocus.all;
              _courierFilterCode = null;
            }),
            icon: const Icon(Icons.restart_alt_rounded),
            label: const Text('Reset filter'),
          ),
        ],
      ),
    );
  }

  Widget _buildResultCount(int count) {
    final activeFilter = _effectiveCourierFilterCode;
    final courierText = activeFilter == 'all'
        ? 'semua kurir'
        : _effectiveCourierFilterLabel;
    return Row(
      children: [
        const Icon(
          Icons.check_circle_outline_rounded,
          size: 17,
          color: AppColors.teal700,
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            '$count layanan · $courierText',
            style: const TextStyle(
              color: UiPalette.textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

class _RecommendationCard extends StatelessWidget {
  final String badge;
  final String courierName;
  final String service;
  final String priceLabel;
  final String etaLabel;
  final Color accent;
  final LinearGradient gradient;
  final Color borderColor;
  final IconData icon;
  final VoidCallback onTap;

  const _RecommendationCard({
    required this.badge,
    required this.courierName,
    required this.service,
    required this.priceLabel,
    required this.etaLabel,
    required this.accent,
    required this.gradient,
    required this.borderColor,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: gradient,
        borderRadius: BorderRadius.circular(AppRadii.card + 2),
        border: Border.all(color: borderColor, width: 1.2),
        boxShadow: [
          BoxShadow(
            color: accent.withAlpha(20),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(AppRadii.card + 2),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadii.card + 2),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: 10,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(icon, size: 14, color: accent),
                    const SizedBox(width: 4),
                    Text(
                      badge,
                      style: TextStyle(
                        color: accent,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '$courierName $service',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.end,
                        style: const TextStyle(
                          color: AppColors.slate500,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  priceLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.navy900,
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -.2,
                  ),
                ),
                Text(
                  etaLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.slate500,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  final String label;
  final bool accent;

  const _Badge({required this.label, this.accent = false});

  @override
  Widget build(BuildContext context) {
    final fg = accent ? const Color(0xFF115E59) : const Color(0xFF92400E);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: accent ? const Color(0xFFCCFBF1) : const Color(0xFFFFF3C4),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: fg.withAlpha(45)),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: fg),
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _FilterPill({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final foreground = selected
        ? const Color(0xFF0F766E)
        : const Color(0xFF475569);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
          decoration: BoxDecoration(
            color: selected ? const Color(0xFFD9F6F0) : Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected
                  ? const Color(0xFF0F766E)
                  : const Color(0xFFCBD5E1),
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 18, color: foreground),
              const SizedBox(width: 8),
              Text(
                label,
                style: TextStyle(
                  color: foreground,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                ),
              ),
              if (selected) ...[
                const SizedBox(width: 8),
                const Icon(
                  Icons.check_rounded,
                  size: 17,
                  color: Color(0xFF0F766E),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
