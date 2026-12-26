import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/ongkirin_components.dart';
import 'store_recommendation_engine.dart';

/// Isolated presentation shell for the Ongkirin Store Locator (`Lokasi Toko`).
///
/// Uses [StoreRecommendationEngine] strictly for straight-line (haversine)
/// distance sorting of verified [StoreCandidate] entries. When no verified
/// stores are injected, displays an honest unavailable notice without
/// fabricating active store locations or GPS access.
class StoreLocatorScreen extends StatefulWidget {
  const StoreLocatorScreen({super.key, this.candidates, this.onBack});

  final List<StoreCandidate>? candidates;
  final VoidCallback? onBack;

  @override
  State<StoreLocatorScreen> createState() => _StoreLocatorScreenState();
}

class _CityPreset {
  const _CityPreset({
    required this.label,
    required this.latitude,
    required this.longitude,
  });

  final String label;
  final double latitude;
  final double longitude;
}

const _cityPresets = <_CityPreset>[
  _CityPreset(label: 'Jakarta Pusat', latitude: -6.1865, longitude: 106.8341),
  _CityPreset(label: 'Bandung', latitude: -6.9175, longitude: 107.6191),
  _CityPreset(label: 'Surabaya', latitude: -7.2575, longitude: 112.7521),
];

/// Strictly synthetic reference points for local layout preview only.
List<StoreCandidate> _localPreviewReferencePoints() => const [
  StoreCandidate(
    id: 'REF-JKT',
    name: 'Titik Referensi Jakarta (Simulasi)',
    latitude: -6.2088,
    longitude: 106.8456,
    isVerified: true,
  ),
  StoreCandidate(
    id: 'REF-BDG',
    name: 'Titik Referensi Bandung (Simulasi)',
    latitude: -6.9147,
    longitude: 107.6098,
    isVerified: true,
  ),
  StoreCandidate(
    id: 'REF-SBY',
    name: 'Titik Referensi Surabaya (Simulasi)',
    latitude: -7.2504,
    longitude: 112.7688,
    isVerified: true,
  ),
];

class _StoreLocatorScreenState extends State<StoreLocatorScreen> {
  static const _engine = StoreRecommendationEngine();

  final _latController = TextEditingController(text: '-6.1865');
  final _lngController = TextEditingController(text: '106.8341');

  bool _useLocalPreviewPoints = false;
  int _selectedPresetIndex = 0;

  @override
  void dispose() {
    _latController.dispose();
    _lngController.dispose();
    super.dispose();
  }

  double? _parseCoord(String raw) {
    final value = double.tryParse(raw.trim().replaceAll(',', '.'));
    if (value == null || !value.isFinite) return null;
    return value;
  }

  List<StoreCandidate> get _effectiveCandidates {
    if (widget.candidates != null) return widget.candidates!;
    return _useLocalPreviewPoints ? _localPreviewReferencePoints() : const [];
  }

  List<StoreRecommendation> get _recommendations {
    return _engine.recommend(
      stores: _effectiveCandidates,
      recipientLatitude: _parseCoord(_latController.text),
      recipientLongitude: _parseCoord(_lngController.text),
    );
  }

  void _selectPreset(int index) {
    final preset = _cityPresets[index];
    setState(() {
      _selectedPresetIndex = index;
      _latController.text = preset.latitude.toStringAsFixed(4);
      _lngController.text = preset.longitude.toStringAsFixed(4);
    });
  }

  @override
  Widget build(BuildContext context) {
    final hasInjected = widget.candidates != null;
    final lat = _parseCoord(_latController.text);
    final lng = _parseCoord(_lngController.text);
    final validCoords =
        lat != null &&
        lng != null &&
        lat >= -90 &&
        lat <= 90 &&
        lng >= -180 &&
        lng <= 180;
    final results = _recommendations;
    final reduced = MediaQuery.disableAnimationsOf(context);

    return Scaffold(
      appBar: OngkirinHeader(
        title: 'Lokasi Toko',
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
                _buildHero(),
                const SizedBox(height: AppSpacing.md),
                _buildOriginCard(validCoords),
                if (!hasInjected) ...[
                  const SizedBox(height: AppSpacing.md),
                  _buildPreviewToggle(),
                ],
                const SizedBox(height: AppSpacing.md),
                AnimatedSwitcher(
                  duration: reduced
                      ? Duration.zero
                      : const Duration(milliseconds: 240),
                  child: _buildResultsSection(
                    results: results,
                    validCoords: validCoords,
                    hasInjected: hasInjected,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHero() {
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
        image: const DecorationImage(
          image: AssetImage(
            'assets/brand/motifs/brand-bg-header-wave-mint.png',
          ),
          fit: BoxFit.cover,
          alignment: Alignment.topRight,
          opacity: .22,
        ),
      ),
      child: Row(
        children: [
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'LOKASI TOKO · PRATINJAU',
                  style: TextStyle(
                    color: AppColors.teal700,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: .7,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Cari titik toko terdekat',
                  style: TextStyle(
                    color: AppColors.navy900,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -.35,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Perhitungan memakai jarak garis lurus dari koordinat yang kamu pilih.',
                  style: TextStyle(color: AppColors.slate500, height: 1.4),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: Colors.white.withAlpha(220),
              shape: BoxShape.circle,
              border: Border.all(color: const Color(0xFFC8E7DC)),
            ),
            alignment: Alignment.center,
            child: const Icon(
              Icons.storefront_rounded,
              color: AppColors.teal700,
              size: 28,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOriginCard(bool validCoords) {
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
          const Row(
            children: [
              Icon(
                Icons.my_location_rounded,
                size: 19,
                color: AppColors.teal700,
              ),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Titik lokasi penerima',
                  style: TextStyle(
                    color: AppColors.navy900,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              for (var i = 0; i < _cityPresets.length; i++)
                ChoiceChip(
                  label: Text(_cityPresets[i].label),
                  selected: _selectedPresetIndex == i,
                  onSelected: (_) => _selectPreset(i),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          LayoutBuilder(
            builder: (context, constraints) {
              final stack = constraints.maxWidth < 420;
              final latField = TextField(
                controller: _latController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                  signed: true,
                ),
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  labelText: 'Latitude',
                  prefixIcon: Icon(Icons.north_rounded, size: 18),
                ),
              );
              final lngField = TextField(
                controller: _lngController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                  signed: true,
                ),
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  labelText: 'Longitude',
                  prefixIcon: Icon(Icons.east_rounded, size: 18),
                ),
              );
              if (stack) {
                return Column(
                  children: [
                    latField,
                    const SizedBox(height: AppSpacing.sm),
                    lngField,
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: latField),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(child: lngField),
                ],
              );
            },
          ),
          if (!validCoords) ...[
            const SizedBox(height: AppSpacing.sm),
            const Text(
              'Masukkan latitude (-90 sampai 90) dan longitude (-180 sampai 180) yang valid.',
              style: TextStyle(
                color: AppColors.error,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPreviewToggle() {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: AppColors.mint.withAlpha(110),
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: const Color(0xFFC8E7DC)),
      ),
      child: SwitchListTile.adaptive(
        contentPadding: EdgeInsets.zero,
        title: const Text(
          'Tampilkan contoh referensi (simulasi lokal)',
          style: TextStyle(
            color: AppColors.navy900,
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
          ),
        ),
        subtitle: const Text(
          'Hanya untuk melihat urutan jarak. Bukan alamat toko aktif.',
          style: TextStyle(color: AppColors.slate500, fontSize: 12),
        ),
        value: _useLocalPreviewPoints,
        onChanged: (value) => setState(() => _useLocalPreviewPoints = value),
      ),
    );
  }

  Widget _buildResultsSection({
    required List<StoreRecommendation> results,
    required bool validCoords,
    required bool hasInjected,
  }) {
    if (!validCoords) {
      return const EmptyState(
        key: ValueKey('store-invalid-coords'),
        title: 'Koordinat belum valid',
        message: 'Pilih salah satu kota preset atau perbaiki angka koordinat.',
        icon: Icons.wrong_location_outlined,
      );
    }
    if (results.isEmpty) {
      return EmptyState(
        key: const ValueKey('store-empty'),
        title: hasInjected
            ? 'Belum ada toko terverifikasi'
            : 'Lokasi toko sedang disiapkan',
        message: hasInjected
            ? 'Tidak ada titik toko terverifikasi dengan koordinat valid saat ini.'
            : 'Daftar toko resmi belum dihubungkan ke halaman ini. Aktifkan contoh referensi di atas untuk mencoba urutan jarak.',
        icon: Icons.store_mall_directory_outlined,
      );
    }
    return Column(
      key: ValueKey(
        'store-results-${results.length}-${_useLocalPreviewPoints ? "sim" : "live"}',
      ),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
          child: Text(
            '${results.length} titik terurut berdasarkan jarak garis lurus',
            style: const TextStyle(
              color: AppColors.slate500,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        for (var i = 0; i < results.length; i++)
          _StoreRecommendationCard(
            recommendation: results[i],
            rank: i + 1,
            isSimulation: !hasInjected,
          ),
      ],
    );
  }
}

class _StoreRecommendationCard extends StatelessWidget {
  const _StoreRecommendationCard({
    required this.recommendation,
    required this.rank,
    required this.isSimulation,
  });

  final StoreRecommendation recommendation;
  final int rank;
  final bool isSimulation;

  @override
  Widget build(BuildContext context) {
    final isNearest = rank == 1;
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm + 2),
      padding: const EdgeInsets.all(AppSpacing.md + 2),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadii.card + 2),
        border: Border.all(
          color: isNearest
              ? AppColors.teal700.withAlpha(110)
              : const Color(0xFFE2ECE8),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: isNearest ? AppColors.mint : AppColors.slate50,
              borderRadius: BorderRadius.circular(11),
            ),
            alignment: Alignment.center,
            child: Icon(
              Icons.storefront_outlined,
              size: 20,
              color: isNearest ? AppColors.teal700 : AppColors.slate500,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      recommendation.store.name,
                      style: const TextStyle(
                        color: AppColors.navy900,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (isNearest)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.mint,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: const Text(
                          'Terdekat',
                          style: TextStyle(
                            color: AppColors.teal700,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${recommendation.distanceLabel}${isSimulation ? " · simulasi lokal" : ""}',
                  style: const TextStyle(
                    color: AppColors.slate500,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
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
