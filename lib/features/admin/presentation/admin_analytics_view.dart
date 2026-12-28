import 'package:flutter/material.dart';

import 'admin_preview_state.dart';
import 'admin_preview_widgets.dart';
import 'admin_tokens.dart';

/// Read-only **Analitik Sistem & Pemasaran** planning workspace inside AD-05.
///
/// Strictly follows A0 data-integrity rules:
/// - Zero fabricated live metrics, revenue, sparklines, or conversion numbers.
/// - Every slot displays `—` with explicit contract readiness notes so product
///   and engineering teams can align telemetry schemas before connecting APIs.
class AdminAnalyticsView extends StatelessWidget {
  const AdminAnalyticsView({
    super.key,
    required this.phase,
    this.onRetryPreview,
  });

  final AdminReadPhase phase;
  final VoidCallback? onRetryPreview;

  static const _systemSlots = <_AnalyticsSlot>[
    _AnalyticsSlot(
      icon: Icons.speed_rounded,
      tint: Color(0xFFE7F6F0),
      accent: AdminTokens.tealDark,
      label: 'Latensi Cek Ongkir (p95)',
      source: 'RajaOngkir proxy · edge logs',
      note: 'Pantau waktu respons pencarian tarif & tingkat timeout kurir.',
    ),
    _AnalyticsSlot(
      icon: Icons.payments_outlined,
      tint: Color(0xFFFFF4DE),
      accent: Color(0xFFB45309),
      label: 'Rasio Pembayaran Berhasil',
      source: 'Midtrans webhook · server verified',
      note: 'Persentase pesanan lunas vs kedaluwarsa/gagal verifikasi.',
    ),
    _AnalyticsSlot(
      icon: Icons.inventory_outlined,
      tint: Color(0xFFE8F4FC),
      accent: Color(0xFF0369A1),
      label: 'Stok Kritis & Reserved',
      source: 'Inventory ledger · reserved_stock',
      note: 'Deteksi SKU mendekati habis tanpa mencampur stok terpesan.',
    ),
    _AnalyticsSlot(
      icon: Icons.shield_outlined,
      tint: Color(0xFFFDECF4),
      accent: Color(0xFFBE185D),
      label: 'Anomali & Perlu Review',
      source: 'admin-audit-v2 (belum terhubung)',
      note: 'Jumlah pesanan berstatus tidak sinkron atau menunggu tinjauan.',
    ),
  ];

  static const _marketingSlots = <_AnalyticsSlot>[
    _AnalyticsSlot(
      icon: Icons.filter_alt_outlined,
      tint: Color(0xFFE7F6F0),
      accent: AdminTokens.tealDark,
      label: 'Funnel Katalog → Checkout',
      source: 'Event agregat (tanpa PII)',
      note: 'Pencarian → detail produk → keranjang → checkout selesai.',
    ),
    _AnalyticsSlot(
      icon: Icons.collections_bookmark_outlined,
      tint: Color(0xFFFFF4DE),
      accent: Color(0xFFB45309),
      label: 'Performa Koleksi Editorial',
      source: 'Seller Essentials · Hadiah · Bundling',
      note: 'Bandingkan rasio klik dan kontribusi tiap koleksi di Toko.',
    ),
    _AnalyticsSlot(
      icon: Icons.local_shipping_outlined,
      tint: Color(0xFFE8F4FC),
      accent: Color(0xFF0369A1),
      label: 'Distribusi Pilihan Kurir',
      source: 'Snapshot quote checkout',
      note: 'Kurir & layanan paling sering dipilih per koridor kota.',
    ),
    _AnalyticsSlot(
      icon: Icons.autorenew_rounded,
      tint: Color(0xFFE9F8EE),
      accent: Color(0xFF15803D),
      label: 'Retensi Restock Seller',
      source: 'Order history cohort',
      note: 'Frekuensi pembelian ulang kemasan & perlengkapan seller.',
    ),
  ];

  static const _funnelStages = <(String, String, IconData, Color)>[
    (
      '1. Pencarian & Jelajah',
      'Kueri populer & filter kategori',
      Icons.search_rounded,
      AdminTokens.teal,
    ),
    (
      '2. Detail Produk',
      'Lihat spesifikasi ukuran & harga',
      Icons.visibility_outlined,
      Color(0xFF0284C7),
    ),
    (
      '3. Tambah ke Keranjang',
      'Konversi SKU & bundle hemat',
      Icons.shopping_bag_outlined,
      Color(0xFFD97706),
    ),
    (
      '4. Checkout & Lunas',
      'Terverifikasi server / Midtrans',
      Icons.task_alt_rounded,
      Color(0xFF15803D),
    ),
  ];

  static const _campaignItems = <(String, String, Color)>[
    (
      'Seller Essentials',
      'Perlengkapan cetak resi & timbangan seller aktif',
      Color(0xFF0F766E),
    ),
    (
      'Koleksi Hadiah',
      'Pita, box premium, dan kartu ucapan musiman',
      Color(0xFFB45309),
    ),
    (
      'Bundling Pilihan',
      'Paket hemat untuk seller pemula & repeat order',
      Color(0xFF9F1239),
    ),
    (
      'Saatnya Restock',
      'Pengingat pengisian ulang kardus & bubble wrap',
      Color(0xFF0D9488),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const AdminPageHeading(
          eyebrow: 'Analitik & Strategi',
          title: 'Analitik & Pemasaran',
          subtitle:
              'Bahan evaluasi kesehatan sistem, funnel belanja, dan performa koleksi Ongkirin Supply.',
          icon: Icons.insights_rounded,
          gradient: LinearGradient(
            colors: [Color(0xFFD8F1EC), Color(0xFFF3FAF7), Color(0xFFFFF5E2)],
            stops: [0.0, 0.56, 1.0],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderColor: Color(0xFFBCE1D8),
          motifAsset: 'assets/brand/motifs/brand-bg-header-wave-mint.png',
        ),
        const SizedBox(height: 16),
        const AdminNoticeBanner(
          title: 'Menunggu kontrak telemetri server',
          message:
              'Seluruh kartu menampilkan tanda “—” tanpa angka simulasi. Agregasi sistem dan pemasaran siap diisi setelah endpoint analitik disetujui tanpa membuka PII pelanggan.',
          icon: Icons.analytics_outlined,
          tone: AdminPillTone.warning,
        ),
        const SizedBox(height: 18),
        if (phase == AdminReadPhase.loading)
          const AdminStatePanel(
            phase: AdminReadPhase.loading,
            title: 'Memuat kerangka analitik',
            message: '',
          )
        else if (phase == AdminReadPhase.denied)
          const AdminStatePanel(
            phase: AdminReadPhase.denied,
            badgeLabel: '403 · preview',
            title: 'Contoh akses ditolak',
            message: 'Sesi tidak memiliki izin membaca laporan analitik.',
          )
        else if (phase == AdminReadPhase.error)
          AdminStatePanel(
            phase: AdminReadPhase.error,
            badgeLabel: '503 · preview',
            title: 'Data analitik belum dapat dimuat',
            message: 'Layanan agregasi belum merespons. Coba muat ulang.',
            actionLabel: 'Coba lagi',
            onAction: onRetryPreview,
          )
        else ...[
          AdminEntrance(
            child: _buildSlotSection(
              icon: Icons.monitor_heart_outlined,
              title: 'Kesehatan Sistem & Operasional',
              subtitle:
                  'Indikator keandalan API ongkir, verifikasi pembayaran, dan kontrol stok.',
              slots: _systemSlots,
            ),
          ),
          const SizedBox(height: 20),
          AdminEntrance(
            delayMs: 60,
            child: _buildSlotSection(
              icon: Icons.campaign_outlined,
              title: 'Kinerja Pemasaran & Konversi',
              subtitle:
                  'Metrik agregat funnel belanja, koleksi editorial, dan loyalitas restock seller.',
              slots: _marketingSlots,
              tint: const Color(0xFFFFF4DE),
              iconColor: const Color(0xFFB45309),
            ),
          ),
          const SizedBox(height: 20),
          AdminEntrance(
            delayMs: 110,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
                if (constraints.maxWidth >= 820 && scale < 1.5) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: _buildFunnelBlueprintCard()),
                      const SizedBox(width: 14),
                      Expanded(child: _buildCampaignReadinessCard()),
                    ],
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildFunnelBlueprintCard(),
                    const SizedBox(height: 14),
                    _buildCampaignReadinessCard(),
                  ],
                );
              },
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildSlotSection({
    required IconData icon,
    required String title,
    required String subtitle,
    required List<_AnalyticsSlot> slots,
    Color tint = AdminTokens.mintSoft,
    Color iconColor = AdminTokens.teal,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AdminSectionHeader(
          icon: icon,
          title: title,
          subtitle: subtitle,
          tint: tint,
          iconColor: iconColor,
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
            final cols = constraints.maxWidth >= 960 && scale < 1.4
                ? 4
                : constraints.maxWidth >= 560 && scale < 1.6
                ? 2
                : 1;
            const gap = 12.0;
            final width = (constraints.maxWidth - gap * (cols - 1)) / cols;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final slot in slots)
                  SizedBox(
                    width: width,
                    child: _AnalyticsSlotCard(slot: slot),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildFunnelBlueprintCard() {
    return AdminCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const AdminSectionHeader(
            icon: Icons.timeline_rounded,
            title: 'Skema Funnel Konversi',
            subtitle: 'Tahapan pengukuran agregat tanpa melacak data pribadi.',
          ),
          const SizedBox(height: 14),
          for (var i = 0; i < _funnelStages.length; i++) ...[
            if (i > 0) const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: AdminTokens.surfaceMuted,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AdminTokens.border),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: _funnelStages[i].$4.withAlpha(24),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    alignment: Alignment.center,
                    child: Icon(
                      _funnelStages[i].$3,
                      size: 18,
                      color: _funnelStages[i].$4,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _funnelStages[i].$1,
                          style: AdminTokens.cardTitleStyle,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _funnelStages[i].$2,
                          style: const TextStyle(
                            color: AdminTokens.muted,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 6),
                        const AdminStatusPill(
                          label: '—',
                          tone: AdminPillTone.neutral,
                          compact: true,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCampaignReadinessCard() {
    return AdminCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const AdminSectionHeader(
            icon: Icons.auto_awesome_outlined,
            title: 'Evaluasi Koleksi Toko',
            subtitle: 'Kesiapan atribut tracking per kampanye editorial RC3.',
            tint: Color(0xFFFFF4DE),
            iconColor: Color(0xFFB45309),
          ),
          const SizedBox(height: 14),
          for (var i = 0; i < _campaignItems.length; i++) ...[
            if (i > 0) const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: AdminTokens.surfaceMuted,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AdminTokens.border),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 4,
                    height: 36,
                    margin: const EdgeInsets.only(top: 2),
                    decoration: BoxDecoration(
                      color: _campaignItems[i].$3,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _campaignItems[i].$1,
                          style: AdminTokens.cardTitleStyle,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _campaignItems[i].$2,
                          style: const TextStyle(
                            color: AdminTokens.muted,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 6),
                        const AdminStatusPill(
                          label: 'Menunggu API',
                          tone: AdminPillTone.warning,
                          compact: true,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _AnalyticsSlot {
  const _AnalyticsSlot({
    required this.icon,
    required this.tint,
    required this.accent,
    required this.label,
    required this.source,
    required this.note,
  });

  final IconData icon;
  final Color tint;
  final Color accent;
  final String label;
  final String source;
  final String note;
}

class _AnalyticsSlotCard extends StatelessWidget {
  const _AnalyticsSlotCard({required this.slot});

  final _AnalyticsSlot slot;

  @override
  Widget build(BuildContext context) {
    return AdminHoverCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: slot.tint,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  alignment: Alignment.center,
                  child: Icon(slot.icon, size: 20, color: slot.accent),
                ),
                const AdminStatusPill(
                  label: 'Belum aktif',
                  tone: AdminPillTone.neutral,
                  compact: true,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            '—',
            style: TextStyle(
              color: AdminTokens.ink,
              fontSize: 28,
              fontWeight: FontWeight.w800,
              height: 1.05,
            ),
          ),
          const SizedBox(height: 6),
          Text(slot.label, style: AdminTokens.cardTitleStyle),
          const SizedBox(height: 3),
          Text(
            slot.source,
            style: TextStyle(
              color: slot.accent,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            slot.note,
            style: const TextStyle(
              color: AdminTokens.muted,
              fontSize: 12,
              height: 1.38,
            ),
          ),
        ],
      ),
    );
  }
}
