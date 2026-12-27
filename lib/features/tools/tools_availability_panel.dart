import 'package:flutter/material.dart';

import '../../core/config/supabase_config.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';

class _CourierLogoSpec {
  const _CourierLogoSpec({
    required this.assetPath,
    required this.backgroundColor,
    required this.borderColor,
    this.padding = 4,
    this.fit = BoxFit.contain,
  });

  final String assetPath;
  final Color backgroundColor;
  final Color borderColor;
  final double padding;
  final BoxFit fit;
}

/// Resolves user-supplied courier PNG badges by normalized provider code.
///
/// Only verified local assets staged under `assets/couriers/` are mapped.
/// Unmapped or missing codes (e.g. `rex`) keep the neutral truck icon fallback.
_CourierLogoSpec? _resolveCourierLogo(String? rawCode) {
  final code = rawCode?.trim().toLowerCase() ?? '';
  return switch (code) {
    'jne' => const _CourierLogoSpec(
      assetPath: 'assets/couriers/jne.png',
      backgroundColor: Colors.white,
      borderColor: Color(0xFFE2E8F0),
      padding: 4,
    ),
    'jnt' || 'j&t' => const _CourierLogoSpec(
      assetPath: 'assets/couriers/jnt.png',
      backgroundColor: Colors.white,
      borderColor: Color(0xFFE2E8F0),
      padding: 2,
    ),
    'lion' || 'lion_parcel' => const _CourierLogoSpec(
      // White wordmark requires a dark container for legibility on light UI.
      assetPath: 'assets/couriers/lion.png',
      backgroundColor: AppColors.navy900,
      borderColor: AppColors.navy900,
      padding: 4,
    ),
    'pos' || 'posindonesia' => const _CourierLogoSpec(
      // Matching navy backdrop prevents white pillarboxes on wide badges.
      assetPath: 'assets/couriers/pos.png',
      backgroundColor: Color(0xFF1B2B5A),
      borderColor: Color(0xFF1B2B5A),
      padding: 2,
      fit: BoxFit.contain,
    ),
    'sap' || 'sapx' => const _CourierLogoSpec(
      assetPath: 'assets/couriers/sapx.png',
      backgroundColor: Colors.white,
      borderColor: Color(0xFFE2E8F0),
      padding: 3,
    ),
    'sicepat' => const _CourierLogoSpec(
      assetPath: 'assets/couriers/sicepat.png',
      backgroundColor: Colors.white,
      borderColor: Color(0xFFE2E8F0),
      padding: 4,
    ),
    'ide' || 'idexpress' || 'id_express' => const _CourierLogoSpec(
      assetPath: 'assets/couriers/ide.png',
      backgroundColor: Colors.white,
      borderColor: Color(0xFFE2E8F0),
      padding: 4,
    ),
    'tiki' => const _CourierLogoSpec(
      assetPath: 'assets/couriers/tiki.png',
      backgroundColor: Colors.white,
      borderColor: Color(0xFFE2E8F0),
      padding: 4,
    ),
    'spx' || 'shopee' || 'shopee_express' => const _CourierLogoSpec(
      assetPath: 'assets/couriers/spx.png',
      backgroundColor: Colors.white,
      borderColor: Color(0xFFE2E8F0),
      padding: 4,
    ),
    'wahana' => const _CourierLogoSpec(
      assetPath: 'assets/couriers/wahana.png',
      backgroundColor: Colors.white,
      borderColor: Color(0xFFE2E8F0),
      padding: 4,
    ),
    'sentral' || 'sentralcargo' || 'sentral_cargo' => const _CourierLogoSpec(
      // Conditional white wordmark requires a dark navy container (#0F172A).
      assetPath: 'assets/couriers/sentral.png',
      backgroundColor: Color(0xFF0F172A),
      borderColor: Color(0xFF0F172A),
      padding: 4,
    ),
    'ninja' || 'ninjaxpress' || 'ninja_xpress' => const _CourierLogoSpec(
      assetPath: 'assets/couriers/ninja.png',
      backgroundColor: Colors.white,
      borderColor: Color(0xFFE2E8F0),
      padding: 4,
    ),
    _ => null,
  };
}

/// Courier badge displaying a staged logo asset when available, or a neutral
/// truck icon fallback for unmapped/missing couriers.
class NeutralCourierBadge extends StatelessWidget {
  final String courierName;
  final String? courierCode;
  final double size;

  const NeutralCourierBadge({
    super.key,
    required this.courierName,
    this.courierCode,
    this.size = 40,
  });

  @override
  Widget build(BuildContext context) {
    final label = courierName.trim().isNotEmpty
        ? courierName.trim()
        : (courierCode?.trim().toUpperCase() ?? 'Kurir');
    final spec = _resolveCourierLogo(courierCode);

    if (spec != null) {
      final width = size * 2.0;
      final isDark =
          spec.backgroundColor == AppColors.navy900 ||
          spec.backgroundColor == const Color(0xFF0F172A) ||
          spec.backgroundColor == const Color(0xFF1B2B5A);
      return Semantics(
        label: 'Kurir $label',
        child: Container(
          width: width,
          height: size,
          decoration: BoxDecoration(
            color: spec.backgroundColor,
            borderRadius: BorderRadius.circular(AppRadii.input),
            border: Border.all(color: spec.borderColor),
          ),
          clipBehavior: Clip.antiAlias,
          padding: EdgeInsets.all(spec.padding),
          alignment: Alignment.center,
          child: Image.asset(
            spec.assetPath,
            fit: spec.fit,
            excludeFromSemantics: true,
            errorBuilder: (_, _, _) => Icon(
              Icons.local_shipping_outlined,
              size: size * .52,
              color: isDark ? Colors.white : AppColors.teal700,
            ),
          ),
        ),
      );
    }

    return Semantics(
      label: 'Kurir $label',
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [AppColors.mint, Color(0xFFD5F0E6)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(AppRadii.input),
          border: Border.all(color: const Color(0xFFC8E7DC)),
        ),
        alignment: Alignment.center,
        child: Icon(
          Icons.local_shipping_outlined,
          size: size * .52,
          color: AppColors.teal700,
        ),
      ),
    );
  }
}

/// Honest, capability-gated presentation card for E8 shipping tools.
///
/// Never triggers network requests, camera permissions, or fake timelines.
class ShippingToolStatusCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String description;
  final bool enabled;
  final String disabledReason;
  final String? disclaimer;
  final VoidCallback? onOpen;

  const ShippingToolStatusCard({
    super.key,
    required this.icon,
    required this.title,
    required this.description,
    required this.enabled,
    required this.disabledReason,
    this.disclaimer,
    this.onOpen,
  });

  factory ShippingToolStatusCard.routeMap({VoidCallback? onOpen}) {
    return ShippingToolStatusCard(
      icon: Icons.map_outlined,
      title: 'Peta Rute',
      description: 'Tampilkan perkiraan jalur pengiriman dari snapshot aktif.',
      enabled: SupabaseConfig.e8RouteMapEnabled,
      disabledReason:
          'Peta rute menunggu verifikasi provider peta dan privasi lokasi.',
      disclaimer:
          'Durasi berkendara pada peta terpisah dari ETA layanan kurir.',
      onOpen: onOpen,
    );
  }

  factory ShippingToolStatusCard.tracking({VoidCallback? onOpen}) {
    return ShippingToolStatusCard(
      icon: Icons.track_changes_outlined,
      title: 'Lacak Resi',
      description: 'Pantau status kiriman setelah adapter kurir terverifikasi.',
      enabled: SupabaseConfig.e8TrackingEnabled,
      disabledReason:
          'Pelacakan belum diaktifkan sampai adapter provider resmi siap.',
      onOpen: onOpen,
    );
  }

  factory ShippingToolStatusCard.packingAssistant({VoidCallback? onOpen}) {
    return ShippingToolStatusCard(
      icon: Icons.inventory_2_outlined,
      title: 'Asisten Packing',
      description:
          'Rekomendasi kemasan berbasis dimensi dalam SKU terverifikasi.',
      enabled: SupabaseConfig.e8PackingAssistantEnabled,
      disabledReason:
          'Asisten packing menunggu verifikasi dimensi dalam dan stok aktif.',
      disclaimer:
          'Rekomendasi hanya berdasarkan ukuran (bukan jaminan beban atau perlindungan).',
      onOpen: onOpen,
    );
  }

  factory ShippingToolStatusCard.storeLocator({VoidCallback? onOpen}) {
    return ShippingToolStatusCard(
      icon: Icons.store_mall_directory_outlined,
      title: 'Lokasi Toko',
      description:
          'Cari titik layanan Ongkirin terdekat setelah data terverifikasi.',
      enabled: SupabaseConfig.e8StoresEnabled,
      disabledReason:
          'Direktori toko menunggu verifikasi data lokasi dan izin peta.',
      onOpen: onOpen,
    );
  }

  @override
  Widget build(BuildContext context) {
    final active = enabled && onOpen != null;
    final badgeColor = active ? AppColors.success : AppColors.slate500;
    final badgeSurface = active ? AppColors.successSurface : AppColors.slate200;
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm + 2),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadii.card + 2),
        border: Border.all(
          color: active ? const Color(0xFFC8E7DC) : const Color(0xFFE2ECE8),
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.navy900.withAlpha(9),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(AppRadii.card + 2),
        child: InkWell(
          onTap: active ? onOpen : null,
          borderRadius: BorderRadius.circular(AppRadii.card + 2),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        gradient: active
                            ? const LinearGradient(
                                colors: [AppColors.mint, Color(0xFFCCEBE0)],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              )
                            : null,
                        color: active ? null : const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(AppRadii.input),
                      ),
                      alignment: Alignment.center,
                      child: Icon(
                        icon,
                        color: active ? AppColors.teal700 : AppColors.slate500,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: AppSpacing.sm,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                title,
                                style: const TextStyle(
                                  color: AppColors.navy900,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: badgeSurface,
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: badgeColor.withAlpha(45),
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 6,
                                      height: 6,
                                      decoration: BoxDecoration(
                                        color: badgeColor,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      active ? 'Tersedia' : 'Belum aktif',
                                      style: TextStyle(
                                        color: badgeColor,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            active ? description : disabledReason,
                            style: const TextStyle(
                              color: AppColors.slate500,
                              fontSize: 13,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (disclaimer != null && disclaimer!.trim().isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.sm + 2),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.slate50,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFE2ECE8)),
                    ),
                    child: Text(
                      disclaimer!,
                      style: const TextStyle(
                        color: AppColors.slate500,
                        fontSize: 12,
                        fontStyle: FontStyle.italic,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
