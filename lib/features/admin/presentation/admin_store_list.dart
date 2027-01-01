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
          typography: StudioHeroTypography.frostedPlate,
          contentMinHeightCompact: 148,
          contentMinHeightTablet: 176,
          contentMinHeightDesktop: 204,
          copyWidthFraction: 0.50,
          hugCopyWidth: true,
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
              AdminCard(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AdminSectionHeader(
                      icon: Icons.hub_outlined,
                      title: 'Titik asal terdaftar',
                      subtitle:
                          '${stores!.length} lokasi aktif digunakan sebagai asal pengiriman saat checkout.',
                    ),
                    const SizedBox(height: 14),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final scale =
                            MediaQuery.textScalerOf(context).scale(14) / 14;
                        final twoCol =
                            constraints.maxWidth >= 760 && scale < 1.45;
                        final gap = 12.0;
                        if (!twoCol) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (var i = 0; i < stores!.length; i++) ...[
                                if (i > 0) SizedBox(height: gap),
                                _StoreNodeCard(store: stores![i]),
                              ],
                            ],
                          );
                        }
                        final cardWidth = (constraints.maxWidth - gap) / 2;
                        return Wrap(
                          spacing: gap,
                          runSpacing: gap,
                          children: [
                            for (final store in stores!)
                              SizedBox(
                                width: cardWidth,
                                child: _StoreNodeCard(store: store),
                              ),
                          ],
                        );
                      },
                    ),
                  ],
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

class _StoreNodeCard extends StatefulWidget {
  const _StoreNodeCard({required this.store});

  final CheckoutStore store;

  @override
  State<_StoreNodeCard> createState() => _StoreNodeCardState();
}

class _StoreNodeCardState extends State<_StoreNodeCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final reduced = MediaQuery.disableAnimationsOf(context);
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: reduced ? Duration.zero : const Duration(milliseconds: 160),
        curve: Curves.easeOutCubic,
        transform: (!reduced && _hovered)
            ? Matrix4.translationValues(0, -1.5, 0)
            : Matrix4.identity(),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              Colors.white,
              Color.alphaBlend(
                AdminTokens.teal.withAlpha(_hovered ? 20 : 10),
                Colors.white,
              ),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: _hovered ? AdminTokens.mintBorder : AdminTokens.border,
          ),
          boxShadow: [
            BoxShadow(
              color: AdminTokens.teal.withAlpha(_hovered ? 24 : 8),
              blurRadius: _hovered ? 14 : 8,
              offset: Offset(0, _hovered ? 5 : 2),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                height: 3.5,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [AdminTokens.teal, AdminTokens.teal.withAlpha(110)],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(15),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: AdminTokens.mintSoft,
                            borderRadius: BorderRadius.circular(11),
                            border: Border.all(color: AdminTokens.mintBorder),
                          ),
                          alignment: Alignment.center,
                          child: const Icon(
                            Icons.storefront_rounded,
                            size: 20,
                            color: AdminTokens.tealDark,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                store.name,
                                style: const TextStyle(
                                  color: AdminTokens.ink,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  height: 1.2,
                                ),
                              ),
                              const SizedBox(height: 5),
                              const AdminStatusPill(
                                label: 'Aktif',
                                tone: AdminPillTone.success,
                                compact: true,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.location_on_outlined,
                          size: 16,
                          color: AdminTokens.muted,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            store.addressLine,
                            style: const TextStyle(
                              color: AdminTokens.inkSecondary,
                              fontSize: 13,
                              height: 1.38,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        _StoreMetaPill(
                          icon: Icons.map_outlined,
                          label: store.locationLabel,
                        ),
                        _StoreMetaPill(
                          icon: Icons.scale_outlined,
                          label: 'Kemasan ${store.packingWeightGrams} g',
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StoreMetaPill extends StatelessWidget {
  const _StoreMetaPill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: AdminTokens.surfaceMuted,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AdminTokens.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13.5, color: AdminTokens.tealDark),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              style: const TextStyle(
                color: AdminTokens.inkSecondary,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StoreCapabilityCard extends StatelessWidget {
  const _StoreCapabilityCard({required this.item});

  final (IconData, Color, Color, String, String) item;

  @override
  Widget build(BuildContext context) {
    final accent = item.$3;
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Colors.white,
            Color.alphaBlend(accent.withAlpha(12), Colors.white),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(AdminTokens.cardRadius),
        border: Border.all(color: AdminTokens.border),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AdminTokens.cardRadius),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              height: 3,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [accent, accent.withAlpha(90)],
                ),
              ),
            ),
            Padding(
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
                      border: Border.all(color: accent.withAlpha(36)),
                    ),
                    alignment: Alignment.center,
                    child: Icon(item.$1, size: 19, color: accent),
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
            ),
          ],
        ),
      ),
    );
  }
}
