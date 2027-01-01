import 'package:flutter/material.dart';

import '../../../core/widgets/brand_logo.dart';
import 'admin_preview_widgets.dart';
import 'admin_tokens.dart';

/// Friendly About & System Info view replacing the duplicate sidebar profile card.
class AdminAboutView extends StatelessWidget {
  const AdminAboutView({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AdminEntrance(
          child: AdminCard(
            padding: const EdgeInsets.all(24),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
                final wide = constraints.maxWidth >= 520 && scale < 1.5;
                final info = const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'TENTANG WORKSPACE',
                      style: TextStyle(
                        color: AdminTokens.teal,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.7,
                      ),
                    ),
                    SizedBox(height: 6),
                    Text(
                      'Ongkirin Admin',
                      style: TextStyle(
                        color: AdminTokens.ink,
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.4,
                      ),
                    ),
                    SizedBox(height: 6),
                    Text(
                      'Ruang kerja operasional internal Ongkirin untuk katalog kemasan, pemantauan reservasi stok, tinjauan pesanan, dan pengelolaan toko pengiriman.',
                      style: TextStyle(
                        color: AdminTokens.muted,
                        fontSize: 13.5,
                        height: 1.5,
                      ),
                    ),
                    SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        AdminStatusPill(
                          label: 'Ruang Kerja Operasional',
                          tone: AdminPillTone.teal,
                          compact: true,
                        ),
                        AdminStatusPill(
                          label: 'Tampilan Terang',
                          tone: AdminPillTone.neutral,
                          compact: true,
                        ),
                      ],
                    ),
                  ],
                );
                if (!wide) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const BrandLogo(
                        variant: BrandLogoVariant.horizontal,
                        width: 170,
                      ),
                      const SizedBox(height: 18),
                      info,
                    ],
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: info),
                    const SizedBox(width: 24),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AdminTokens.mintSoft,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AdminTokens.mintBorder),
                      ),
                      child: const BrandLogo(
                        variant: BrandLogoVariant.horizontal,
                        width: 148,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 16),
        AdminEntrance(
          delayMs: 80,
          child: const AdminNoticeBanner(
            title: 'Akses ruang kerja',
            message:
                'Setiap operator memiliki izin tersendiri. Riwayat pesanan hanya dapat dibaca untuk menjaga keutuhan catatan pembayaran.',
            icon: Icons.cloud_sync_outlined,
            tone: AdminPillTone.teal,
          ),
        ),
        const SizedBox(height: 16),
        AdminEntrance(
          delayMs: 140,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
              final twoCol = constraints.maxWidth >= 640 && scale < 1.5;
              const items = [
                _AboutPillar(
                  icon: Icons.inventory_2_outlined,
                  title: 'Katalog & Stok Aman',
                  body:
                      'Stok tersedia adalah stok fisik setelah dikurangi jumlah yang sudah dipesan.',
                ),
                _AboutPillar(
                  icon: Icons.shield_outlined,
                  title: 'Izin akses',
                  body:
                      'Sistem memeriksa sesi dan izin Anda setiap kali Anda meminta data.',
                ),
                _AboutPillar(
                  icon: Icons.privacy_tip_outlined,
                  title: 'Privasi Transaksi',
                  body:
                      'Nama dan kontak penerima tidak ditampilkan pada laporan pesanan.',
                ),
                _AboutPillar(
                  icon: Icons.devices_rounded,
                  title: 'Responsif Lintas Perangkat',
                  body:
                      'Sidebar penuh di desktop, rail ikon di tablet, dan navigasi bawah lega untuk operasional lewat HP.',
                ),
              ];
              if (!twoCol) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < items.length; i++) ...[
                      if (i > 0) const SizedBox(height: 12),
                      items[i],
                    ],
                  ],
                );
              }
              return Column(
                children: [
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: items[0]),
                        const SizedBox(width: 12),
                        Expanded(child: items[1]),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: items[2]),
                        const SizedBox(width: 12),
                        Expanded(child: items[3]),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
        const SizedBox(height: 16),
        const AdminEntrance(
          delayMs: 180,
          child: AdminNoticeBanner(
            title: 'Aturan stok & reservasi',
            message:
                'Stok tersedia dihitung dari stok fisik dikurangi stok yang sedang dipesan pelanggan. Stok fisik tidak boleh diturunkan di bawah jumlah reservasi aktif, dan setiap perubahan harga, berat, maupun status tayang diverifikasi oleh server.',
            icon: Icons.inventory_2_outlined,
            tone: AdminPillTone.teal,
          ),
        ),
      ],
    );
  }
}

class _AboutPillar extends StatelessWidget {
  const _AboutPillar({
    required this.icon,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return AdminCard(
      padding: const EdgeInsets.all(18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: AdminTokens.mintSoft,
              borderRadius: BorderRadius.circular(11),
            ),
            alignment: Alignment.center,
            child: Icon(icon, size: 20, color: AdminTokens.teal),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: AdminTokens.ink,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  body,
                  style: const TextStyle(
                    color: AdminTokens.muted,
                    fontSize: 13,
                    height: 1.45,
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
