import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/ongkirin_components.dart';
import '../../core/widgets/studio_hero_banner.dart';

/// Expanded isolated preview harness covering ALL approved non-gated SPR-06
/// RC1 Signature Studio backgrounds (`A01–A04` Consumer & `B01–B04` Admin):
///
/// - `A01 RC3` — Cek Ongkir (existing pilot WebPs in `assets/hero_bg01_preview/`)
/// - `A02 RC2` — Riwayat Pesanan (`assets/hero_studio_preview/`)
/// - `A03 RC2` — Login, Register, Akun Saya (existing pilot WebPs)
/// - `A04 RC2` — Info & Bantuan, Tentang Ongkirin (**Notifications excluded — E10**)
/// - `B01 RC3` — Admin Dashboard (local dark hero, **E01** `98,404 B` exception)
/// - `B02 RC2` — Admin Produk
/// - `B03 RC1` — Admin Pesanan
/// - `B04 RC1` — Admin Toko (+ `340dp` `center` vs `centerRight` crop study for **E08**)
/// - `B05 RC1` — Admin Analytics (**NOT staged; capability-gated placeholder only — E09**)
class Spr06AllPreviewScreen extends StatefulWidget {
  const Spr06AllPreviewScreen({
    super.key,
    this.initialTab = 0,
    this.initialMissingFallback = false,
    this.initialScrimEnabled = true,
  });

  /// `0` = Consumer (`A01–A04`), `1` = Admin (`B01–B04` + `B05` gate notice).
  final int initialTab;
  final bool initialMissingFallback;
  final bool initialScrimEnabled;

  @override
  State<Spr06AllPreviewScreen> createState() => _Spr06AllPreviewScreenState();
}

class _Spr06AllPreviewScreenState extends State<Spr06AllPreviewScreen> {
  late int _tab = widget.initialTab.clamp(0, 1);
  late bool _simulateMissing = widget.initialMissingFallback;
  late bool _scrimEnabled = widget.initialScrimEnabled;
  Alignment _b04Alignment = const Alignment(1.0, -0.55);

  static const _missingBg = 'assets/hero_studio_preview/does-not-exist.webp';
  static const _missingFg = 'assets/hero_studio_preview/missing-fg.webp';

  void _noopSnack(String label) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$label (aksi simulasi preview SPR-06).')),
    );
  }

  String _bg(String path) => _simulateMissing ? _missingBg : path;
  String _fg(String path) => _simulateMissing ? _missingFg : path;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const OngkirinHeader(
        title: 'SPR-06 Studio Preview · A01–A04 & B01–B04',
        light: true,
        backgroundAsset: 'assets/brand/motifs/brand-bg-header-wave-mint.png',
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1080),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.xxl,
              ),
              children: [
                _buildToolbar(),
                const SizedBox(height: AppSpacing.lg),
                if (_tab == 0)
                  ..._buildConsumerList()
                else
                  ..._buildAdminList(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildToolbar() {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: const Color(0xFFD5E8E1)),
      ),
      child: Wrap(
        spacing: 12,
        runSpacing: 10,
        crossAxisAlignment: WrapCrossAlignment.center,
        alignment: WrapAlignment.spaceBetween,
        children: [
          const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Isolated Preview · SPR-06 RC1 (Full Approved Suite)',
                style: TextStyle(
                  color: AppColors.navy900,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                'A04 Notifikasi tetap pending (E10) · B05 Analytics tetap gated (E09) · assets/hero/ utuh.',
                style: TextStyle(color: AppColors.slate500, fontSize: 12.5),
              ),
            ],
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ChoiceChip(
                key: const ValueKey('tab-consumer'),
                label: const Text('Consumer (A01–A04)'),
                selected: _tab == 0,
                onSelected: (_) => setState(() => _tab = 0),
              ),
              ChoiceChip(
                key: const ValueKey('tab-admin'),
                label: const Text('Admin (B01–B04)'),
                selected: _tab == 1,
                onSelected: (_) => setState(() => _tab = 1),
              ),
              FilterChip(
                key: const ValueKey('toggle-scrim'),
                label: const Text('Adaptive scrim'),
                selected: _scrimEnabled,
                onSelected: (v) => setState(() => _scrimEnabled = v),
              ),
              FilterChip(
                key: const ValueKey('toggle-missing-fallback'),
                label: const Text('Uji fallback hilang'),
                selected: _simulateMissing,
                onSelected: (v) => setState(() => _simulateMissing = v),
              ),
            ],
          ),
        ],
      ),
    );
  }

  List<Widget> _buildConsumerList() {
    return [
      _sectionLabel(
        'A01 RC3 · Cek Ongkir',
        'Scrim #F5FCF7 0.78 · foreground existing rin-calculator-branded-512.webp',
      ),
      const SizedBox(height: AppSpacing.sm),
      StudioHeroBanner(
        key: const ValueKey('preview-a01-calculator'),
        eyebrow: 'A01 RC3 · Kalkulator Ongkir',
        title: 'Cek Ongkir',
        subtitle:
            'Hitung estimasi ongkos kirim paketmu dengan cepat dan mudah.',
        ctaLabel: 'Pilih kota tujuan',
        onCtaPressed: () => _noopSnack('Pilih kota tujuan'),
        smallBackgroundAsset: _bg(
          'assets/hero_bg01_preview/bg-hero-calculator-landscape-768.webp',
        ),
        largeBackgroundAsset: _bg(
          'assets/hero_bg01_preview/bg-hero-calculator-landscape-1536.webp',
        ),
        foregroundAsset: _fg('assets/hero/rin-calculator-branded-512.webp'),
        foregroundSemanticLabel: 'Ilustrasi Rin untuk Cek Ongkir',
        scrimOpacity: 0.78,
        applyScrim: _scrimEnabled,
      ),
      const SizedBox(height: AppSpacing.xl),
      _sectionLabel(
        'A02 RC2 · Riwayat Pesanan',
        'Scrim #F5FCF7 0.78 (darkest px 95,116,86 -> >=5.19:1 secondary)',
      ),
      const SizedBox(height: AppSpacing.sm),
      StudioHeroBanner(
        key: const ValueKey('preview-a02-orders'),
        eyebrow: 'A02 RC2 · Riwayat Pesanan',
        title: 'Pantau pesananmu',
        subtitle:
            'Lihat status pembayaran, detail paket, dan bukti pengiriman di satu tempat.',
        ctaLabel: 'Lihat pesanan',
        onCtaPressed: () => _noopSnack('Lihat pesanan'),
        smallBackgroundAsset: _bg(
          'assets/hero_studio_preview/bg-hero-orders-landscape-768.webp',
        ),
        largeBackgroundAsset: _bg(
          'assets/hero_studio_preview/bg-hero-orders-landscape-1536.webp',
        ),
        scrimOpacity: 0.78,
        applyScrim: _scrimEnabled,
      ),
      const SizedBox(height: AppSpacing.xl),
      _sectionLabel(
        'A03 RC2 · Akun, Login & Register',
        'Scrim #F5FCF7 0.85 · foreground existing rin-account-branded-512.webp',
      ),
      const SizedBox(height: AppSpacing.sm),
      StudioHeroBanner(
        key: const ValueKey('preview-a03-account'),
        eyebrow: 'A03 RC2 · Profil Pengguna',
        title: 'Akun Saya',
        subtitle:
            'Kelola profil, alamat pengiriman, dan riwayat pesanan dari satu tempat.',
        ctaLabel: 'Kelola alamat',
        onCtaPressed: () => _noopSnack('Kelola alamat'),
        smallBackgroundAsset: _bg(
          'assets/hero_bg01_preview/bg-hero-account-auth-landscape-768.webp',
        ),
        largeBackgroundAsset: _bg(
          'assets/hero_bg01_preview/bg-hero-account-auth-landscape-1536.webp',
        ),
        foregroundAsset: _fg('assets/hero/rin-account-branded-512.webp'),
        foregroundSemanticLabel: 'Ilustrasi Rin untuk Akun Saya',
        scrimOpacity: 0.85,
        applyScrim: _scrimEnabled,
      ),
      const SizedBox(height: AppSpacing.xl),
      _sectionLabel(
        'A04 RC2 · Info & Bantuan',
        'Scrim #F5FCF7 0.85 (darkest px 0,32,0 -> 12.54:1 title / 5.32:1 secondary)',
      ),
      const SizedBox(height: AppSpacing.sm),
      StudioHeroBanner(
        key: const ValueKey('preview-a04-help'),
        eyebrow: 'A04 RC2 · Pusat Bantuan',
        title: 'Info & Bantuan',
        subtitle:
            'Temukan panduan pengiriman, cara pembayaran, dan jawaban atas pertanyaan umum.',
        ctaLabel: 'Buka panduan',
        onCtaPressed: () => _noopSnack('Buka panduan'),
        smallBackgroundAsset: _bg(
          'assets/hero_studio_preview/bg-hero-help-about-landscape-768.webp',
        ),
        largeBackgroundAsset: _bg(
          'assets/hero_studio_preview/bg-hero-help-about-landscape-1536.webp',
        ),
        scrimOpacity: 0.85,
        applyScrim: _scrimEnabled,
      ),
      const SizedBox(height: AppSpacing.xl),
      _sectionLabel(
        'A04 RC2 · Tentang Ongkirin',
        'Menggunakan bg-hero-help-about yang sama · Notifikasi tetap terpisah (E10)',
      ),
      const SizedBox(height: AppSpacing.sm),
      StudioHeroBanner(
        key: const ValueKey('preview-a04-about'),
        eyebrow: 'A04 RC2 · Tentang Kami',
        title: 'Tentang Ongkirin',
        subtitle:
            'Solusi hitung ongkir dan perlengkapan packing untuk membantu seller kirim lebih tenang.',
        ctaLabel: 'Kenali Ongkirin',
        onCtaPressed: () => _noopSnack('Kenali Ongkirin'),
        smallBackgroundAsset: _bg(
          'assets/hero_studio_preview/bg-hero-help-about-landscape-768.webp',
        ),
        largeBackgroundAsset: _bg(
          'assets/hero_studio_preview/bg-hero-help-about-landscape-1536.webp',
        ),
        scrimOpacity: 0.85,
        applyScrim: _scrimEnabled,
      ),
      const SizedBox(height: AppSpacing.lg),
      _gateNotice(
        key: const ValueKey('notice-a04-notifications'),
        badge: 'PENDING APPROVAL · E10',
        title: 'A04 Notifikasi — belum dipetakan',
        body:
            'Reuse aset A04 pada halaman Notifikasi membutuhkan persetujuan placement terpisah dari project owner sebelum diaktifkan.',
      ),
    ];
  }

  List<Widget> _buildAdminList() {
    return [
      _sectionLabel(
        'B01 RC3 · Admin Dashboard (Dark Hero Lokal)',
        'Q85 98,404 B (exception E01 +8,404 B) · Scrim #0F172A 0.78 -> 8.47:1 / 5.97:1 · Tema global tetap light',
      ),
      const SizedBox(height: AppSpacing.sm),
      StudioHeroBanner(
        key: const ValueKey('preview-b01-dashboard'),
        eyebrow: 'B01 RC3 · Operasional Harian',
        title: 'Ringkasan Operasional',
        subtitle:
            'Pantau kesiapan katalog, pesanan aktif, dan asal pengiriman dari satu ruang kerja.',
        ctaLabel: 'Kelola produk',
        onCtaPressed: () => _noopSnack('Kelola produk'),
        smallBackgroundAsset: _bg(
          'assets/hero_studio_preview/bg-admin-dashboard-landscape-768.webp',
        ),
        largeBackgroundAsset: _bg(
          'assets/hero_studio_preview/bg-admin-dashboard-landscape-1536.webp',
        ),
        isDarkHero: true,
        backgroundAlignment: const Alignment(1.0, -0.25),
        contentMinHeightDesktop: 256,
        scrimOpacity: 0.78,
        applyScrim: _scrimEnabled,
      ),
      const SizedBox(height: AppSpacing.xl),
      _sectionLabel(
        'B02 RC2 · Admin Produk',
        'Scrim #F5FCF7 0.78 (darkest px 89,120,96 -> >=5.23:1 secondary)',
      ),
      const SizedBox(height: AppSpacing.sm),
      StudioHeroBanner(
        key: const ValueKey('preview-b02-products'),
        eyebrow: 'B02 RC2 · Katalog & Stok',
        title: 'Manajemen Produk',
        subtitle:
            'Atur status tayang SKU, pantau stok tersedia vs tercadang, dan perbarui deskripsi.',
        ctaLabel: 'Tambah produk (preview)',
        onCtaPressed: () => _noopSnack('Tambah produk'),
        smallBackgroundAsset: _bg(
          'assets/hero_studio_preview/bg-admin-products-landscape-768.webp',
        ),
        largeBackgroundAsset: _bg(
          'assets/hero_studio_preview/bg-admin-products-landscape-1536.webp',
        ),
        scrimOpacity: 0.78,
        applyScrim: _scrimEnabled,
      ),
      const SizedBox(height: AppSpacing.xl),
      _sectionLabel(
        'B03 RC1 · Admin Pesanan',
        'Scrim #F5FCF7 0.82 (darkest px 29,46,0 -> 12.07:1 / 5.12:1)',
      ),
      const SizedBox(height: AppSpacing.sm),
      StudioHeroBanner(
        key: const ValueKey('preview-b03-orders'),
        eyebrow: 'B03 RC1 · Pemrosesan',
        title: 'Daftar Pesanan',
        subtitle:
            'Tinjau filter status, rincian transaksi read-only, dan kesiapan serah terima kurir.',
        ctaLabel: 'Filter status',
        onCtaPressed: () => _noopSnack('Filter status'),
        smallBackgroundAsset: _bg(
          'assets/hero_studio_preview/bg-admin-orders-landscape-768.webp',
        ),
        largeBackgroundAsset: _bg(
          'assets/hero_studio_preview/bg-admin-orders-landscape-1536.webp',
        ),
        scrimOpacity: 0.82,
        applyScrim: _scrimEnabled,
      ),
      const SizedBox(height: AppSpacing.xl),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        alignment: WrapAlignment.spaceBetween,
        children: [
          _sectionLabel(
            'B04 RC1 · Admin Toko',
            'Scrim #F5FCF7 0.85 (darkest px 1,35,0 -> 12.58:1 / 5.34:1) · Uji E08 crop pin & truk',
          ),
          Wrap(
            spacing: 6,
            children: [
              ChoiceChip(
                key: const ValueKey('b04-align-center'),
                label: const Text('center'),
                selected: _b04Alignment == Alignment.center,
                onSelected: (_) =>
                    setState(() => _b04Alignment = Alignment.center),
              ),
              ChoiceChip(
                key: const ValueKey('b04-align-right'),
                label: const Text('topRight (E08)'),
                selected: _b04Alignment == const Alignment(1.0, -0.55),
                onSelected: (_) =>
                    setState(() => _b04Alignment = const Alignment(1.0, -0.55)),
              ),
            ],
          ),
        ],
      ),
      const SizedBox(height: AppSpacing.sm),
      StudioHeroBanner(
        key: const ValueKey('preview-b04-stores'),
        eyebrow: 'B04 RC1 · Titik Kirim',
        title: 'Toko Pengiriman',
        subtitle:
            'Periksa lokasi asal pengiriman dan konfigurasi read-only untuk estimasi ongkir.',
        ctaLabel: 'Lihat cabang',
        onCtaPressed: () => _noopSnack('Lihat cabang'),
        smallBackgroundAsset: _bg(
          'assets/hero_studio_preview/bg-admin-stores-landscape-768.webp',
        ),
        largeBackgroundAsset: _bg(
          'assets/hero_studio_preview/bg-admin-stores-landscape-1536.webp',
        ),
        backgroundAlignment: _b04Alignment,
        contentMinHeightDesktop: 272,
        scrimOpacity: 0.85,
        applyScrim: _scrimEnabled,
      ),
      const SizedBox(height: AppSpacing.md),
      _buildB04CropStudy(),
      const SizedBox(height: AppSpacing.xl),
      _gateNotice(
        key: const ValueKey('notice-b05-analytics'),
        badge: 'CAPABILITY GATED · E09',
        title: 'B05 Admin Analytics — tidak di-stage',
        body:
            'Aset bg-admin-analytics sengaja tidak dimasukkan ke bundle runtime. Tidak ada rute, binding data, maupun KPI fiktif sebelum kontrak backend disetujui.',
      ),
    ];
  }

  Widget _buildB04CropStudy() {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: const Color(0xFFDCE6E2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Studi Crop E08 · B04 pada lebar 340 dp (center vs topRight)',
            style: TextStyle(
              color: AppColors.navy900,
              fontSize: 13,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              _cropCard('Alignment.center', Alignment.center),
              _cropCard('Alignment(1.0, -0.55)', const Alignment(1.0, -0.55)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _cropCard(String label, Alignment alignment) {
    return SizedBox(
      width: 340,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: AppColors.slate500,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          StudioHeroBanner(
            eyebrow: 'B04 · 340 DP',
            title: 'Toko Pengiriman',
            subtitle: 'Uji keterlihatan pin lokasi & truk.',
            smallBackgroundAsset: _bg(
              'assets/hero_studio_preview/bg-admin-stores-landscape-768.webp',
            ),
            largeBackgroundAsset: _bg(
              'assets/hero_studio_preview/bg-admin-stores-landscape-1536.webp',
            ),
            backgroundAlignment: alignment,
            scrimOpacity: 0.85,
            applyScrim: _scrimEnabled,
          ),
        ],
      ),
    );
  }

  Widget _sectionLabel(String title, String caption) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: AppColors.navy900,
            fontSize: 16,
            fontWeight: FontWeight.w800,
          ),
        ),
        Text(
          caption,
          style: const TextStyle(color: AppColors.slate500, fontSize: 12),
        ),
      ],
    );
  }

  Widget _gateNotice({
    Key? key,
    required String badge,
    required String title,
    required String body,
  }) {
    return Container(
      key: key,
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: const Color(0xFFCBD5E1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: const Color(0xFFE2E8F0),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              badge,
              style: const TextStyle(
                color: Color(0xFF334155),
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            title,
            style: const TextStyle(
              color: AppColors.navy900,
              fontSize: 14,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            body,
            style: const TextStyle(color: AppColors.slate500, fontSize: 12.5),
          ),
        ],
      ),
    );
  }
}
