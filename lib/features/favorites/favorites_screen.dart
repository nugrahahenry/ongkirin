import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/ongkirin_components.dart';

/// Honest Favorites screen modeled on `ui-favorites.png` and
/// `ui-empty-favorites.png`. Remains cleanly gated until favorites RLS
/// ownership verification is approved by backend.
class FavoritesScreen extends StatelessWidget {
  final VoidCallback? onExploreProducts;

  const FavoritesScreen({super.key, this.onExploreProducts});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: OngkirinHeader(
        title: 'Favorit Saya',
        subtitle: 'Produk pilihan yang kamu simpan',
        leadingIcon: Icons.favorite_rounded,
        leadingIconColor: const Color(0xFFE11D48),
        light: true,
        backgroundAsset: 'assets/brand/motifs/brand-bg-header-wave-mint.png',
        onBack: () => Navigator.of(context).pop(),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.xxl,
              ),
              children: [
                _buildHero(),
                const SizedBox(height: AppSpacing.lg),
                _buildEmptyOrGatedCard(context),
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
          colors: [Color(0xFFFFF0F3), Color(0xFFF3FAF7), Color(0xFFD8F2E8)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(AppRadii.card + 4),
        border: Border.all(color: const Color(0xFFE5DCE0)),
        image: const DecorationImage(
          image: AssetImage(
            'assets/brand/motifs/brand-bg-header-wave-mint.png',
          ),
          fit: BoxFit.cover,
          alignment: Alignment.topRight,
          opacity: .2,
        ),
      ),
      child: Row(
        children: [
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Favorit Saya',
                  style: TextStyle(
                    color: AppColors.navy900,
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -.4,
                  ),
                ),
                SizedBox(height: AppSpacing.xs),
                Text(
                  'Simpan perlengkapan packing pilihan agar mudah ditemukan kembali.',
                  style: TextStyle(
                    color: AppColors.slate500,
                    height: 1.4,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              color: const Color(0xFFFFECEF),
              shape: BoxShape.circle,
              border: Border.all(color: const Color(0xFFFFD5DE), width: 1.5),
            ),
            alignment: Alignment.center,
            child: const Icon(
              Icons.favorite_rounded,
              color: Color(0xFFE11D48),
              size: 28,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyOrGatedCard(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final card = Container(
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadii.card + 2),
        border: Border.all(color: const Color(0xFFE2ECE8)),
        boxShadow: [
          BoxShadow(
            color: AppColors.navy900.withAlpha(8),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: const BoxDecoration(
              color: Color(0xFFFFECEF),
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: const Icon(
              Icons.favorite_border_rounded,
              size: 36,
              color: Color(0xFFE11D48),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          const Text(
            'Belum ada produk favorit',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.navy900,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          const Text(
            'Fitur simpan favorit sedang disiapkan dan segera hadir. Sementara itu, kamu tetap bisa menjelajahi katalog di Ongkirin Supply.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.slate500, height: 1.45),
          ),
          const SizedBox(height: AppSpacing.md),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: AppColors.slate50,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: AppColors.slate200),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.lock_outline_rounded,
                  size: 14,
                  color: AppColors.slate500,
                ),
                SizedBox(width: 5),
                Flexible(
                  child: Text(
                    'Segera hadir',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.slate500,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          PrimaryAction(
            label: 'Jelajahi Produk',
            icon: Icons.storefront_outlined,
            onPressed: () {
              Navigator.of(context).pop();
              onExploreProducts?.call();
            },
          ),
        ],
      ),
    );
    if (reduced) return card;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) => Opacity(
        opacity: value,
        child: Transform.translate(
          offset: Offset(0, (1 - value) * 12),
          child: child,
        ),
      ),
      child: card,
    );
  }
}
