import 'package:flutter/material.dart';

import '../../core/config/supabase_config.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';

/// Neutral courier badge per UI08 Courier Logo Reference Pack v0.1.
///
/// Original standalone courier logo binaries and usage rights are not yet
/// confirmed. Displays a neutral truck icon + real text label until verified
/// logo files are approved and bundled.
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
    return Semantics(
      label: 'Kurir $label',
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: AppColors.mint,
          borderRadius: BorderRadius.circular(AppRadii.input),
          border: Border.all(color: AppColors.slate200),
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
    return Card(
      child: InkWell(
        onTap: active ? onOpen : null,
        borderRadius: BorderRadius.circular(AppRadii.card),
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
                      color: active ? AppColors.mint : AppColors.slate200,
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
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: badgeSurface,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                active ? 'Tersedia' : 'Belum aktif',
                                style: TextStyle(
                                  color: badgeColor,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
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
                const SizedBox(height: AppSpacing.sm),
                Text(
                  disclaimer!,
                  style: const TextStyle(
                    color: AppColors.slate500,
                    fontSize: 12,
                    fontStyle: FontStyle.italic,
                    height: 1.35,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
