import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/ongkirin_components.dart';

/// Public Info & Bantuan screen modeled on `ui-help-info.png` and
/// `UI07/ACCOUNT-ORDERS-UI-SPEC.md`. Contains no fabricated hotline or SLA.
class InfoHelpScreen extends StatelessWidget {
  const InfoHelpScreen({super.key});

  static const _faqs = <({String q, String a})>[
    (
      q: 'Bagaimana cara cek ongkir di Ongkirin?',
      a: 'Buka menu Cek Ongkir, pilih lokasi asal dan tujuan, atur berat paket (gram atau kg), lalu tekan Hitung Ongkos Kirim. Hasil menampilkan perbandingan layanan dan estimasi dari provider.',
    ),
    (
      q: 'Bagaimana cara membeli produk di Ongkirin Supply?',
      a: 'Masuk ke akun terlebih dahulu, buka tab Toko, pilih produk atau koleksi yang dibutuhkan, lalu tambahkan ke keranjang untuk melanjutkan alur checkout.',
    ),
    (
      q: 'Metode pembayaran apa saja yang tersedia?',
      a: 'Pada build demo saat ini, pembayaran hanya melalui Midtrans Sandbox ketika gate pembayaran diaktifkan. Metode pembayaran dipilih langsung pada halaman penyedia.',
    ),
    (
      q: 'Bagaimana status pesanan diperbarui?',
      a: 'Status pembayaran dan fulfillment selalu dibaca dari verifikasi server pada halaman Pesanan Saya dan Detail Pesanan.',
    ),
    (
      q: 'Bagaimana jika mengalami kendala saat transaksi?',
      a: 'Periksa kembali status pesanan di menu Pesanan Saya dan gunakan tombol periksa status jika tersedia. Hindari membuat pesanan duplikat saat status masih diperiksa.',
    ),
  ];

  void _showGuide(
    BuildContext context, {
    required IconData icon,
    required String title,
    required List<String> steps,
  }) {
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Material(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AppRadii.sheet),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.md,
            AppSpacing.lg,
            AppSpacing.xl,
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
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: AppColors.mint,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    alignment: Alignment.center,
                    child: Icon(icon, color: AppColors.teal700, size: 22),
                  ),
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
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              for (var i = 0; i < steps.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm + 2),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 22,
                        height: 22,
                        decoration: const BoxDecoration(
                          color: AppColors.mint,
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          '${i + 1}',
                          style: const TextStyle(
                            color: AppColors.teal700,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm + 2),
                      Expanded(
                        child: Text(
                          steps[i],
                          style: const TextStyle(
                            color: AppColors.navy900,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: AppSpacing.sm),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Mengerti'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: OngkirinHeader(
        title: 'Info & Bantuan',
        light: true,
        backgroundAsset: 'assets/brand/motifs/brand-bg-header-wave-mint.png',
        onBack: () => Navigator.of(context).pop(),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 800),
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
                _buildQuickGuides(context),
                const SizedBox(height: AppSpacing.lg),
                _buildFaqCard(),
                const SizedBox(height: AppSpacing.md),
                _buildDemoSupportNote(),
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
        boxShadow: [
          BoxShadow(
            color: AppColors.teal700.withAlpha(16),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
        image: const DecorationImage(
          image: AssetImage(
            'assets/brand/motifs/brand-bg-header-wave-mint.png',
          ),
          fit: BoxFit.cover,
          alignment: Alignment.topRight,
          opacity: .24,
        ),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Info & Bantuan',
                  style: TextStyle(
                    color: AppColors.navy900,
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -.4,
                  ),
                ),
                SizedBox(height: AppSpacing.xs),
                Text(
                  'Temukan panduan, jawaban pertanyaan, dan informasi penting seputar Ongkirin.',
                  style: TextStyle(
                    color: AppColors.slate500,
                    height: 1.4,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(width: AppSpacing.sm),
          OngkirinParcelIllustration(compact: true),
        ],
      ),
    );
  }

  Widget _buildQuickGuides(BuildContext context) {
    final guides = <({IconData icon, String title, Color tint, Color fg, List<String> steps})>[
      (
        icon: Icons.calculate_outlined,
        title: 'Panduan\nCek Ongkir',
        tint: AppColors.mint,
        fg: AppColors.teal700,
        steps: const [
          'Pilih kota atau kecamatan asal dan tujuan pengiriman.',
          'Masukkan berat paket dalam satuan gram atau kg.',
          'Pilih semua kurir atau satu kurir tertentu lalu hitung ongkos kirim.',
          'Bandingkan hasil berdasarkan opsi Termurah atau Tercepat.',
        ],
      ),
      (
        icon: Icons.shopping_cart_outlined,
        title: 'Panduan\nBelanja',
        tint: const Color(0xFFFFF3DC),
        fg: const Color(0xFFD97706),
        steps: const [
          'Masuk ke akun Ongkirin untuk menyimpan keranjang dan alamat.',
          'Jelajahi produk berdasarkan kategori, pencarian, atau koleksi di tab Toko.',
          'Buka detail produk untuk melihat deskripsi, berat, dan ketersediaan.',
          'Lanjutkan checkout saat gate transaksi sudah diaktifkan.',
        ],
      ),
      (
        icon: Icons.credit_card_outlined,
        title: 'Informasi\nPembayaran',
        tint: const Color(0xFFE8F6FC),
        fg: const Color(0xFF0284C7),
        steps: const [
          'Build demo menggunakan Midtrans Sandbox saat fitur pembayaran diaktifkan.',
          'Jangan pernah menganggap halaman redirect sebagai bukti lunas.',
          'Status terverifikasi hanya berasal dari rekonsiliasi backend di Detail Pesanan.',
        ],
      ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
        final stack = constraints.maxWidth < 340 || textScale >= 1.5;
        if (stack) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < guides.length; i++) ...[
                if (i > 0) const SizedBox(height: AppSpacing.sm),
                _guideCard(context, guides[i], stacked: true),
              ],
            ],
          );
        }
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < guides.length; i++) ...[
                if (i > 0) const SizedBox(width: AppSpacing.sm),
                Expanded(child: _guideCard(context, guides[i])),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _guideCard(
    BuildContext context,
    ({IconData icon, String title, Color tint, Color fg, List<String> steps})
    g, {
    bool stacked = false,
  }) {
    final singleLineTitle = g.title.replaceAll('\n', ' ');
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadii.card + 2),
        border: Border.all(color: const Color(0xFFE2ECE8)),
        boxShadow: [
          BoxShadow(
            color: AppColors.navy900.withAlpha(8),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(AppRadii.card + 2),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadii.card + 2),
          onTap: () => _showGuide(
            context,
            icon: g.icon,
            title: singleLineTitle,
            steps: g.steps,
          ),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: stacked
                ? Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: g.tint,
                          borderRadius: BorderRadius.circular(11),
                        ),
                        alignment: Alignment.center,
                        child: Icon(g.icon, color: g.fg, size: 21),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Text(
                          singleLineTitle,
                          style: const TextStyle(
                            color: AppColors.navy900,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            height: 1.25,
                          ),
                        ),
                      ),
                      const Icon(
                        Icons.chevron_right_rounded,
                        size: 20,
                        color: AppColors.slate500,
                      ),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: g.tint,
                              borderRadius: BorderRadius.circular(11),
                            ),
                            alignment: Alignment.center,
                            child: Icon(g.icon, color: g.fg, size: 20),
                          ),
                          const Spacer(),
                          const Icon(
                            Icons.chevron_right_rounded,
                            size: 18,
                            color: AppColors.slate500,
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm + 2),
                      Text(
                        g.title,
                        style: const TextStyle(
                          color: AppColors.navy900,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          height: 1.25,
                          letterSpacing: -.2,
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  Widget _buildFaqCard() {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadii.card + 2),
        border: Border.all(color: const Color(0xFFE2ECE8)),
        boxShadow: [
          BoxShadow(
            color: AppColors.navy900.withAlpha(9),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: AppColors.mint,
                  borderRadius: BorderRadius.circular(11),
                ),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.help_outline_rounded,
                  color: AppColors.teal700,
                  size: 21,
                ),
              ),
              const SizedBox(width: AppSpacing.sm + 2),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Pertanyaan Umum (FAQ)',
                      style: TextStyle(
                        color: AppColors.navy900,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      'Jawaban singkat seputar penggunaan Ongkirin.',
                      style: TextStyle(
                        color: AppColors.slate500,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          for (var i = 0; i < _faqs.length; i++) ...[
            if (i > 0) const SizedBox(height: AppSpacing.sm),
            Container(
              decoration: BoxDecoration(
                color: AppColors.slate50,
                borderRadius: BorderRadius.circular(AppRadii.input),
                border: Border.all(color: const Color(0xFFE2ECE8)),
              ),
              clipBehavior: Clip.antiAlias,
              child: Theme(
                data: ThemeData(dividerColor: Colors.transparent),
                child: ExpansionTile(
                  tilePadding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: 2,
                  ),
                  childrenPadding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    0,
                    AppSpacing.md,
                    AppSpacing.md,
                  ),
                  iconColor: AppColors.teal700,
                  collapsedIconColor: AppColors.slate500,
                  title: Text(
                    _faqs[i].q,
                    style: const TextStyle(
                      color: AppColors.navy900,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        _faqs[i].a,
                        style: const TextStyle(
                          color: AppColors.slate500,
                          fontSize: 13,
                          height: 1.45,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDemoSupportNote() {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md + 2),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.mint, Color(0xFFF3FAF7)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(AppRadii.card + 2),
        border: Border.all(color: const Color(0xFFC8E7DC)),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.support_agent_rounded, color: AppColors.teal700, size: 24),
          SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Kanal dukungan langsung belum tersedia',
                  style: TextStyle(
                    color: AppColors.navy900,
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                  ),
                ),
                SizedBox(height: 3),
                Text(
                  'Ongkirin berjalan sebagai demo akademik & simulasi toko. Belum ada hotline, SLA, atau pemesanan pengiriman operasional.',
                  style: TextStyle(
                    color: AppColors.slate500,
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
