import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/ongkirin_components.dart';
import '../location_search/location_permission_dialog.dart';
import '../tools/tools_availability_panel.dart';
import '../tracking/tracking_empty_history_view.dart';
import 'signature_experience_shell.dart';

enum _GalleryTab { welcome, seeYou, confirmed, tools, states }

/// Isolated local preview gallery for the three signature motion shells and
/// E8 shipping tool status cards.
///
/// Uses local synthetic fixtures only. Never invokes Supabase auth, payment,
/// order, or shipping APIs, and never presents 2D/CSS motion as 3D animation.
class SignatureExperienceGallery extends StatefulWidget {
  const SignatureExperienceGallery({super.key});

  @override
  State<SignatureExperienceGallery> createState() =>
      _SignatureExperienceGalleryState();
}

class _SignatureExperienceGalleryState
    extends State<SignatureExperienceGallery> {
  _GalleryTab _tab = _GalleryTab.welcome;
  bool _reduceMotion = false;
  bool _showMetadata = true;

  SignatureExperienceViewModel get _currentViewModel => switch (_tab) {
    _GalleryTab.welcome => const SignatureExperienceViewModel(
      kind: SignatureExperienceKind.welcomeAboard,
      displayName: 'Budi (Fixture)',
      primaryActionLabel: 'Lanjutkan',
      secondaryActionLabel: 'Ke Beranda',
    ),
    _GalleryTab.seeYou => const SignatureExperienceViewModel(
      kind: SignatureExperienceKind.seeYouAgain,
      primaryActionLabel: 'Kembali ke Beranda',
      secondaryActionLabel: 'Masuk lagi',
    ),
    _GalleryTab.confirmed ||
    _GalleryTab.tools ||
    _GalleryTab.states => const SignatureExperienceViewModel(
      kind: SignatureExperienceKind.transactionConfirmed,
      referenceLabel: 'INV-FIXTURE-001',
      amountLabel: 'Rp 119.500',
      primaryActionLabel: 'Lihat detail pesanan',
      secondaryActionLabel: 'Kembali belanja',
    ),
  };

  void _showActionNotice(String label) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Aksi "$label" hanya simulasi preview lokal (fixture).'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return Scaffold(
      backgroundColor: AppColors.slate50,
      appBar: const OngkirinHeader(
        title: 'Preview Motion Shells (P2)',
        light: true,
        backgroundAsset: 'assets/brand/motifs/brand-bg-header-wave-mint.png',
      ),
      body: SafeArea(
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.md,
                AppSpacing.lg,
                AppSpacing.sm,
              ),
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(bottom: BorderSide(color: Color(0xFFE2ECE8))),
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 960),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.sm,
                        children: [
                          _tabChip(_GalleryTab.welcome, 'Welcome Aboard'),
                          _tabChip(_GalleryTab.seeYou, 'See You Again'),
                          _tabChip(
                            _GalleryTab.confirmed,
                            'Transaction Confirmed',
                          ),
                          _tabChip(_GalleryTab.tools, 'Panel Fitur E8'),
                          _tabChip(_GalleryTab.states, 'State Lokasi & Resi'),
                        ],
                      ),
                      if (_tab != _GalleryTab.tools &&
                          _tab != _GalleryTab.states) ...[
                        const SizedBox(height: AppSpacing.sm),
                        Wrap(
                          spacing: AppSpacing.md,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            FilterChip(
                              label: const Text('Reduced motion'),
                              selected: _reduceMotion,
                              onSelected: (value) =>
                                  setState(() => _reduceMotion = value),
                            ),
                            FilterChip(
                              label: const Text('Metadata produksi'),
                              selected: _showMetadata,
                              onSelected: (value) =>
                                  setState(() => _showMetadata = value),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            Expanded(
              child: switch (_tab) {
                _GalleryTab.tools => _buildToolsPanel(),
                _GalleryTab.states => _buildStatesPanel(),
                _ => MediaQuery(
                  data: media.copyWith(disableAnimations: _reduceMotion),
                  child: SignatureExperienceShell(
                    viewModel: _currentViewModel,
                    showProductionMetadata: _showMetadata,
                    onPrimaryAction: () =>
                        _showActionNotice(_currentViewModel.primaryActionLabel),
                    onSecondaryAction: () => _showActionNotice(
                      _currentViewModel.secondaryActionLabel ?? 'Sekunder',
                    ),
                  ),
                ),
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _tabChip(_GalleryTab tab, String label) {
    return ChoiceChip(
      label: Text(label),
      selected: _tab == tab,
      onSelected: (_) => setState(() => _tab = tab),
    );
  }

  Widget _buildToolsPanel() {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: [
            Container(
              padding: const EdgeInsets.all(AppSpacing.lg),
              margin: const EdgeInsets.only(bottom: AppSpacing.md),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [
                    Color(0xFFD8F2E8),
                    Color(0xFFF3FAF7),
                    Color(0xFFFFF8EC),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(AppRadii.card + 4),
                border: Border.all(color: const Color(0xFFC8E7DC)),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Status Fitur & Badge Kurir Netral',
                    style: TextStyle(
                      color: AppColors.navy900,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -.3,
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'Semua fitur E8 tampil jujur sesuai feature gate default (nonaktif sampai diverifikasi Codex).',
                    style: TextStyle(color: AppColors.slate500, height: 1.4),
                  ),
                ],
              ),
            ),
            ShippingToolStatusCard.routeMap(),
            ShippingToolStatusCard.tracking(),
            ShippingToolStatusCard.packingAssistant(),
            ShippingToolStatusCard.storeLocator(),
            const SizedBox(height: AppSpacing.sm),
            Container(
              padding: const EdgeInsets.all(AppSpacing.lg),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(AppRadii.card + 2),
                border: Border.all(color: const Color(0xFFE2ECE8)),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'NeutralCourierBadge (UI-08)',
                    style: TextStyle(
                      color: AppColors.navy900,
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  SizedBox(height: AppSpacing.sm),
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    children: [
                      NeutralCourierBadge(
                        courierName: 'JNE',
                        courierCode: 'jne',
                      ),
                      NeutralCourierBadge(
                        courierName: 'POS',
                        courierCode: 'pos',
                      ),
                      NeutralCourierBadge(
                        courierName: 'SiCepat',
                        courierCode: 'sicepat',
                      ),
                      NeutralCourierBadge(
                        courierName: 'Lion Parcel',
                        courierCode: 'lion',
                      ),
                      NeutralCourierBadge(
                        courierName: 'Wahana',
                        courierCode: 'wahana',
                      ),
                      NeutralCourierBadge(
                        courierName: 'Ninja Xpress',
                        courierCode: 'ninja',
                      ),
                      NeutralCourierBadge(
                        courierName: 'Sentral Cargo',
                        courierCode: 'sentral',
                      ),
                      NeutralCourierBadge(
                        courierName: 'REX',
                        courierCode: 'rex',
                      ),
                    ],
                  ),
                  SizedBox(height: AppSpacing.sm),
                  Text(
                    'Logo lokal aktif untuk 12 kurir (termasuk Ninja Xpress, SiCepat, IDE, TIKI, SPX, Wahana, Sentral Cargo); REX tetap memakai badge netral.',
                    style: TextStyle(color: AppColors.slate500, fontSize: 12),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatesPanel() {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 960),
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: [
            Container(
              padding: const EdgeInsets.all(AppSpacing.lg),
              margin: const EdgeInsets.only(bottom: AppSpacing.md),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [
                    Color(0xFFD8F2E8),
                    Color(0xFFF3FAF7),
                    Color(0xFFFFF8EC),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(AppRadii.card + 4),
                border: Border.all(color: const Color(0xFFC8E7DC)),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'State Izin Lokasi & Riwayat Pelacakan',
                    style: TextStyle(
                      color: AppColors.navy900,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -.3,
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'Derivative preview 512×512 WebP (padding dinormalisasi ≥10% di semua sisi). Aset izin kamera tetap menunggu revisi karakter Rin-only.',
                    style: TextStyle(color: AppColors.slate500, height: 1.4),
                  ),
                ],
              ),
            ),
            LayoutBuilder(
              builder: (context, constraints) {
                final textScale =
                    MediaQuery.textScalerOf(context).scale(14) / 14;
                final wide = constraints.maxWidth >= 760 && textScale < 1.5;
                final locationCard = Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(AppRadii.card + 4),
                    border: Border.all(color: const Color(0xFFE2ECE8)),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.navy900.withAlpha(8),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: LocationPermissionSheet(
                    onAllow: () => _showActionNotice('Izinkan lokasi'),
                    onManual: () => _showActionNotice('Cari secara manual'),
                  ),
                );
                final trackingCard = TrackingEmptyHistoryView(
                  actionLabel: 'Kembali ke Pesanan',
                  onAction: () => _showActionNotice('Kembali ke Pesanan'),
                );
                if (wide) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: locationCard),
                      const SizedBox(width: AppSpacing.lg),
                      Expanded(child: trackingCard),
                    ],
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    locationCard,
                    const SizedBox(height: AppSpacing.lg),
                    trackingCard,
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
