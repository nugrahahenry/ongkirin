import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/ongkirin_components.dart';
import '../../core/widgets/studio_hero_banner.dart';

/// Standalone isolated preview harness for **BG-01** Signature Studio pilot
/// placements:
/// - **A01 RC3** — Cek Ongkir (`rin-calculator-branded-512.webp`)
/// - **A03 RC2** — Login, Register, Akun Saya (`rin-auth` / `rin-account`)
///
/// Also displays the read-only mapping register for A02, A04, B01–B05 without
/// staging or wiring unapproved placements. Zero backend/network/feature-gate
/// changes.
class Bg01StudioPreviewScreen extends StatefulWidget {
  const Bg01StudioPreviewScreen({
    super.key,
    this.initialMissingFallback = false,
    this.initialScrimEnabled = true,
  });

  final bool initialMissingFallback;
  final bool initialScrimEnabled;

  @override
  State<Bg01StudioPreviewScreen> createState() =>
      _Bg01StudioPreviewScreenState();
}

class _Bg01StudioPreviewScreenState extends State<Bg01StudioPreviewScreen> {
  late bool _simulateMissing = widget.initialMissingFallback;
  late bool _scrimEnabled = widget.initialScrimEnabled;

  static const _a01Small =
      'assets/hero_bg01_preview/bg-hero-calculator-landscape-768.webp';
  static const _a01Large =
      'assets/hero_bg01_preview/bg-hero-calculator-landscape-1536.webp';
  static const _a03Small =
      'assets/hero_bg01_preview/bg-hero-account-auth-landscape-768.webp';
  static const _a03Large =
      'assets/hero_bg01_preview/bg-hero-account-auth-landscape-1536.webp';

  void _noopSnack(String label) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$label (aksi simulasi preview BG-01).')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final missingBg = 'assets/hero_bg01_preview/does-not-exist.webp';
    final missingFg = 'assets/hero_bg01_preview/missing-fg.webp';

    return Scaffold(
      appBar: const OngkirinHeader(
        title: 'BG-01 Studio Preview · A01 & A03',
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
                _sectionLabel(
                  'A01 RC3 · Cek Ongkir',
                  'Scrim #F5FCF7 0.78 (darkest px -> 12.80:1 title / 5.43:1 secondary)',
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
                  smallBackgroundAsset: _simulateMissing
                      ? missingBg
                      : _a01Small,
                  largeBackgroundAsset: _simulateMissing
                      ? missingBg
                      : _a01Large,
                  foregroundAsset: _simulateMissing
                      ? missingFg
                      : 'assets/hero/rin-calculator-branded-512.webp',
                  foregroundSemanticLabel: 'Ilustrasi Rin untuk Cek Ongkir',
                  scrimOpacity: 0.78,
                  applyScrim: _scrimEnabled,
                ),
                const SizedBox(height: AppSpacing.xl),
                _sectionLabel(
                  'A03 RC2 · Login',
                  'Scrim #F5FCF7 0.85 (darkest px -> 12.62:1 title / 5.36:1 secondary)',
                ),
                const SizedBox(height: AppSpacing.sm),
                StudioHeroBanner(
                  key: const ValueKey('preview-a03-login'),
                  eyebrow: 'A03 RC2 · Autentikasi',
                  title: 'Masuk ke Ongkirin',
                  subtitle:
                      'Simpan keranjang, alamat, dan riwayat pembelian di satu akun.',
                  ctaLabel: 'Lanjutkan',
                  onCtaPressed: () => _noopSnack('Masuk'),
                  smallBackgroundAsset: _simulateMissing
                      ? missingBg
                      : _a03Small,
                  largeBackgroundAsset: _simulateMissing
                      ? missingBg
                      : _a03Large,
                  foregroundAsset: _simulateMissing
                      ? missingFg
                      : 'assets/hero/rin-auth-branded-512.webp',
                  foregroundSemanticLabel: 'Ilustrasi Rin untuk Masuk Akun',
                  scrimOpacity: 0.85,
                  applyScrim: _scrimEnabled,
                ),
                const SizedBox(height: AppSpacing.xl),
                _sectionLabel(
                  'A03 RC2 · Register',
                  'Foreground existing rin-auth-branded-512.webp dipertahankan byte-for-byte',
                ),
                const SizedBox(height: AppSpacing.sm),
                StudioHeroBanner(
                  key: const ValueKey('preview-a03-register'),
                  eyebrow: 'A03 RC2 · Daftar Baru',
                  title: 'Daftar akun Ongkirin',
                  subtitle:
                      'Buat akun untuk menyimpan alamat dan memantau pesananmu.',
                  ctaLabel: 'Buat akun',
                  onCtaPressed: () => _noopSnack('Daftar'),
                  smallBackgroundAsset: _simulateMissing
                      ? missingBg
                      : _a03Small,
                  largeBackgroundAsset: _simulateMissing
                      ? missingBg
                      : _a03Large,
                  foregroundAsset: _simulateMissing
                      ? missingFg
                      : 'assets/hero/rin-auth-branded-512.webp',
                  foregroundSemanticLabel: 'Ilustrasi Rin untuk Daftar Akun',
                  scrimOpacity: 0.85,
                  applyScrim: _scrimEnabled,
                ),
                const SizedBox(height: AppSpacing.xl),
                _sectionLabel(
                  'A03 RC2 · Akun Saya',
                  'Foreground existing rin-account-branded-512.webp dipertahankan byte-for-byte',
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
                  smallBackgroundAsset: _simulateMissing
                      ? missingBg
                      : _a03Small,
                  largeBackgroundAsset: _simulateMissing
                      ? missingBg
                      : _a03Large,
                  foregroundAsset: _simulateMissing
                      ? missingFg
                      : 'assets/hero/rin-account-branded-512.webp',
                  foregroundSemanticLabel: 'Ilustrasi Rin untuk Akun Saya',
                  scrimOpacity: 0.85,
                  applyScrim: _scrimEnabled,
                ),
                const SizedBox(height: AppSpacing.xxl),
                _buildMappingRegister(),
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
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        alignment: WrapAlignment.spaceBetween,
        children: [
          const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Isolated Preview · SPR-06 RC1 (BG-01 Pilot)',
                style: TextStyle(
                  color: AppColors.navy900,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                'Tidak mengubah routing produksi, backend, feature gate, maupun assets/hero/ existing.',
                style: TextStyle(color: AppColors.slate500, fontSize: 12.5),
              ),
            ],
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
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

  Widget _buildMappingRegister() {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: const Color(0xFFDCE6E2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Register Mapping 9 Background (SPR-06 RC1 · Read-Only)',
            style: TextStyle(
              color: AppColors.navy900,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Hanya A01 dan A03 yang di-stage di assets/hero_bg01_preview/. Penempatan lainnya menunggu review pilot.',
            style: TextStyle(color: AppColors.slate500, fontSize: 12.5),
          ),
          const SizedBox(height: AppSpacing.md),
          for (final item in kSignatureStudioMappings) ...[
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    '${item.id} ${item.version} · ${item.label}',
                    style: const TextStyle(
                      color: AppColors.navy900,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: item.gate == StudioBgGate.pilotPreviewIsolated
                          ? AppColors.mint
                          : const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      item.gateLabel,
                      style: TextStyle(
                        color: item.gate == StudioBgGate.pilotPreviewIsolated
                            ? AppColors.teal700
                            : const Color(0xFF475569),
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  if (item.notes != null)
                    SizedBox(
                      width: double.infinity,
                      child: Text(
                        '${item.scene} · ${item.smallBytes} B / ${item.largeBytes} B · ${item.notes!}',
                        style: const TextStyle(
                          color: AppColors.slate500,
                          fontSize: 11.5,
                        ),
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
