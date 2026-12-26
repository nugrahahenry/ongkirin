import 'package:flutter/material.dart';

import 'admin_preview_state.dart';
import 'admin_preview_widgets.dart';
import 'admin_tokens.dart';

/// Read-only Shipping Stores page (`ADM-STORES`, disabled in A0).
///
/// Displays zero fabricated store addresses, coordinates, or live quotes.
class AdminStoreList extends StatelessWidget {
  const AdminStoreList({super.key, required this.phase, this.onRetryPreview});

  final AdminReadPhase phase;
  final VoidCallback? onRetryPreview;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'OPERASIONAL ONGKIRIN',
          style: TextStyle(
            color: AdminTokens.teal,
            fontSize: 11,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.7,
          ),
        ),
        const SizedBox(height: 2),
        const Text(
          'Toko pengiriman',
          style: TextStyle(
            color: AdminTokens.ink,
            fontSize: 26,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.4,
          ),
        ),
        const SizedBox(height: 2),
        const Text(
          'Node demo aktif untuk asal checkout dan perhitungan ongkos kirim (read-only).',
          style: TextStyle(color: AdminTokens.muted, fontSize: 13.5),
        ),
        const SizedBox(height: 16),
        const AdminNoticeBanner(
          title: 'Mode baca saja',
          message:
              'Tidak ada alamat toko, koordinat, maupun panggilan quote RajaOngkir yang dibuat di tahap A0. Hanya node demo aktif terverifikasi server yang akan ditampilkan setelah ADM-STORES disetujui.',
          icon: Icons.storefront_outlined,
        ),
        const SizedBox(height: 16),
        switch (phase) {
          AdminReadPhase.loading => const AdminStatePanel(
            phase: AdminReadPhase.loading,
            title: 'Memuat toko pengiriman',
            message: '',
          ),
          AdminReadPhase.denied => const AdminStatePanel(
            phase: AdminReadPhase.denied,
            badgeLabel: '403 · preview',
            title: 'Contoh akses ditolak',
            message: 'Akses daftar toko ditolak oleh kontrak server.',
          ),
          AdminReadPhase.error => AdminStatePanel(
            phase: AdminReadPhase.error,
            badgeLabel: '503 · preview',
            title: 'Data toko belum dapat dimuat',
            message: 'Layanan node toko tidak merespons. Coba muat ulang.',
            actionLabel: 'Coba lagi',
            onAction: onRetryPreview,
          ),
          AdminReadPhase.empty => const AdminStatePanel(
            phase: AdminReadPhase.empty,
            title: 'Belum ada toko aktif',
            message:
                'Belum ada node toko demo aktif yang tersedia untuk scope ini.',
          ),
          _ => const AdminStatePanel(
            phase: AdminReadPhase.unavailable,
            icon: Icons.storefront_outlined,
            badgeLabel: 'ADM-STORES · belum aktif',
            title: 'Daftar node toko belum terhubung',
            message:
                'Kontrak pembacaan node toko demo aktif sedang menunggu review backend Codex. Tidak ada koordinat atau alamat fiktif ditampilkan.',
          ),
        },
      ],
    );
  }
}
