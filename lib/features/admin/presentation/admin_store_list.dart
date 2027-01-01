import 'package:flutter/material.dart';

import '../../../core/widgets/studio_hero_banner.dart';
import '../../../data/models/checkout_store.dart';
import 'admin_preview_state.dart';
import 'admin_preview_widgets.dart';
import 'admin_tokens.dart';

/// Read-only Shipping Stores page (`ADM-STORES`, disabled in A0).
///
/// Displays zero fabricated store addresses, coordinates, or live quotes.
class AdminStoreList extends StatelessWidget {
  const AdminStoreList({
    super.key,
    required this.phase,
    this.onRetryPreview,
    this.stores,
  });

  final AdminReadPhase phase;
  final VoidCallback? onRetryPreview;
  final List<CheckoutStore>? stores;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StudioHeroBanner(
          key: const ValueKey('admin-stores-studio-hero'),
          eyebrow: 'Titik Kirim',
          eyebrowIcon: Icons.storefront_outlined,
          title: 'Toko pengiriman',
          subtitle:
              'Lokasi asal pengiriman untuk perhitungan ongkir dan pemenuhan pesanan.',
          smallBackgroundAsset:
              'assets/hero_studio_preview/bg-admin-stores-landscape-768.webp',
          largeBackgroundAsset:
              'assets/hero_studio_preview/bg-admin-stores-landscape-1536.webp',
          backgroundAlignment: const Alignment(1.0, -0.55),
          contentMinHeightCompact: 148,
          contentMinHeightTablet: 184,
          contentMinHeightDesktop: 236,
          copyWidthFraction: 0.56,
          metaChips: [
            if (stores != null)
              StudioHeroMetaChip(
                icon: Icons.location_on_outlined,
                label: '${stores!.length} titik aktif',
                emphasized: true,
              ),
          ],
        ),
        const SizedBox(height: 16),
        AdminNoticeBanner(
          title: stores == null
              ? 'Data toko siap disambungkan'
              : 'Titik pengiriman aktif',
          message: stores == null
              ? 'Tampilan ini bekerja dalam mode baca saja tanpa memanggil kuota ongkir. Titik asal resmi dan koordinat akan muncul setelah layanan toko aktif.'
              : 'Lokasi ini digunakan untuk menghitung ongkir saat checkout.',
          icon: Icons.location_on_outlined,
        ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, constraints) {
            final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
            final cols = constraints.maxWidth >= 780 && scale < 1.5 ? 3 : 1;
            const items = [
              (
                Icons.my_location_rounded,
                Color(0xFFE7F6F0),
                AdminTokens.tealDark,
                'Asal Pengiriman',
                'Menentukan kota dan kecamatan awal untuk tarif kurir checkout.',
              ),
              (
                Icons.map_outlined,
                Color(0xFFE8F4FC),
                Color(0xFF0369A1),
                'Cakupan Wilayah',
                'Periksa kecamatan dan kota asal setiap toko.',
              ),
              (
                Icons.sync_rounded,
                Color(0xFFFFF4DE),
                Color(0xFFB45309),
                'Sinkronisasi Layanan',
                'Daftar toko dapat dibuka tanpa meminta tarif kurir.',
              ),
            ];
            if (cols == 1) {
              return Column(
                children: [
                  for (var i = 0; i < items.length; i++) ...[
                    if (i > 0) const SizedBox(height: 10),
                    _StoreCapabilityCard(item: items[i]),
                  ],
                ],
              );
            }
            return IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < items.length; i++) ...[
                    if (i > 0) const SizedBox(width: 12),
                    Expanded(child: _StoreCapabilityCard(item: items[i])),
                  ],
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 16),
        switch (phase) {
          AdminReadPhase.ready when stores != null => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final store in stores!)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: AdminCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(store.name, style: AdminTokens.cardTitleStyle),
                        const SizedBox(height: 4),
                        Text(store.addressLine),
                        Text(store.locationLabel),
                        Text('Berat kemasan ${store.packingWeightGrams} g'),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          AdminReadPhase.loading => const AdminStatePanel(
            phase: AdminReadPhase.loading,
            title: 'Memuat toko pengiriman',
            message: '',
          ),
          AdminReadPhase.denied => const AdminStatePanel(
            phase: AdminReadPhase.denied,
            badgeLabel: 'Akses dibatasi',
            title: 'Akses tidak diizinkan',
            message: 'Akun ini belum memiliki izin untuk membuka daftar toko.',
          ),
          AdminReadPhase.error => AdminStatePanel(
            phase: AdminReadPhase.error,
            badgeLabel: 'Gangguan layanan',
            title: 'Data toko belum dapat dimuat',
            message:
                'Layanan data toko sedang tidak merespons. Coba muat ulang.',
            actionLabel: 'Coba lagi',
            onAction: onRetryPreview,
          ),
          AdminReadPhase.empty => const AdminStatePanel(
            phase: AdminReadPhase.empty,
            title: 'Belum ada toko aktif',
            message: 'Belum ada toko pengiriman aktif.',
          ),
          _ => const AdminStatePanel(
            phase: AdminReadPhase.unavailable,
            icon: Icons.storefront_outlined,
            badgeLabel: 'Menunggu sinkronisasi',
            title: 'Daftar node toko belum terhubung',
            message:
                'Daftar titik asal pengiriman akan tampil di sini begitu layanan backend selesai ditinjau. Belum ada koordinat atau alamat yang ditampilkan.',
          ),
        },
      ],
    );
  }
}

class _StoreCapabilityCard extends StatelessWidget {
  const _StoreCapabilityCard({required this.item});

  final (IconData, Color, Color, String, String) item;

  @override
  Widget build(BuildContext context) {
    return AdminHoverCard(
      padding: const EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: item.$2,
              borderRadius: BorderRadius.circular(11),
            ),
            alignment: Alignment.center,
            child: Icon(item.$1, size: 19, color: item.$3),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.$4, style: AdminTokens.cardTitleStyle),
                const SizedBox(height: 3),
                Text(
                  item.$5,
                  style: const TextStyle(
                    color: AdminTokens.muted,
                    fontSize: 12.5,
                    height: 1.4,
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
