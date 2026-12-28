import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/brand_logo.dart';
import '../../core/widgets/ongkirin_components.dart';

/// Public Tentang Ongkirin screen modeled on `ui-about.png` and
/// `UI07/ACCOUNT-ORDERS-UI-SPEC.md`. Uses the official Brand Identity Kit logo,
/// honest demo scope copy, and Flutter's real [showLicensePage].
class AboutOngkirinScreen extends StatelessWidget {
  const AboutOngkirinScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: OngkirinHeader(
        title: 'Tentang Ongkirin',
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
                _buildBrandStory(),
                const SizedBox(height: AppSpacing.md),
                _buildCharacters(),
                const SizedBox(height: AppSpacing.md),
                _buildAppInfo(),
                const SizedBox(height: AppSpacing.md),
                _buildLicensesCard(context),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _panel(Widget child) {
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
      child: child,
    );
  }

  Widget _sectionHeading(
    IconData icon,
    String title, {
    Color tint = AppColors.mint,
    Color fg = AppColors.teal700,
  }) {
    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: tint,
            borderRadius: BorderRadius.circular(10),
          ),
          alignment: Alignment.center,
          child: Icon(icon, color: fg, size: 20),
        ),
        const SizedBox(width: AppSpacing.sm + 2),
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              color: AppColors.navy900,
              fontSize: 16.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHero() {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.xl),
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
      child: const Column(
        children: [
          BrandLogo(variant: BrandLogoVariant.horizontal, width: 196),
          SizedBox(height: AppSpacing.md),
          Text(
            'Kemas. Kirim. Tenang.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.navy900,
              fontSize: 20,
              fontWeight: FontWeight.w800,
              fontStyle: FontStyle.italic,
              letterSpacing: -.3,
            ),
          ),
          SizedBox(height: 4),
          Text(
            'Shipping & Seller Companion',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.slate500,
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBrandStory() {
    return _panel(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeading(Icons.flag_outlined, 'Brand Story'),
          const SizedBox(height: AppSpacing.sm + 2),
          const Text(
            'Ongkirin hadir sebagai teman andalan untuk urusan pengiriman dan kebutuhan packing seller. Dalam satu aplikasi, pengguna dapat membandingkan ongkos kirim dan menjelajahi perlengkapan kirim dengan pengalaman yang praktis, ramah, dan jujur.',
            style: TextStyle(color: AppColors.slate500, height: 1.5),
          ),
        ],
      ),
    );
  }

  Widget _buildCharacters() {
    return _panel(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeading(
            Icons.groups_outlined,
            'Kenalan dengan Karakter Kami',
            tint: const Color(0xFFFFF3DC),
            fg: const Color(0xFFD97706),
          ),
          const SizedBox(height: AppSpacing.md),
          LayoutBuilder(
            builder: (context, constraints) {
              final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
              final stack = constraints.maxWidth < 360 || textScale >= 1.4;
              final rin = _characterTile(
                icon: Icons.badge_outlined,
                name: 'Rin',
                desc:
                    'Sahabat pengiriman yang membantu setiap langkah cek ongkir dan persiapan paket.',
                tint: AppColors.mint,
                fg: AppColors.teal700,
              );
              final kardus = _characterTile(
                icon: Icons.inventory_2_outlined,
                name: 'Kardus Rin',
                desc:
                    'Pendamping paket ceria yang selalu menemani Rin menjaga kiriman tetap rapi.',
                tint: const Color(0xFFFFF3DC),
                fg: const Color(0xFFD97706),
              );
              if (stack) {
                return Column(
                  children: [
                    rin,
                    const SizedBox(height: AppSpacing.sm),
                    kardus,
                  ],
                );
              }
              return IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: rin),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(child: kardus),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _characterTile({
    required IconData icon,
    required String name,
    required String desc,
    required Color tint,
    required Color fg,
  }) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.slate50,
        borderRadius: BorderRadius.circular(AppRadii.input),
        border: Border.all(color: const Color(0xFFE2ECE8)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(color: tint, shape: BoxShape.circle),
            alignment: Alignment.center,
            child: Icon(icon, color: fg, size: 22),
          ),
          const SizedBox(width: AppSpacing.sm + 2),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: const TextStyle(
                    color: AppColors.navy900,
                    fontWeight: FontWeight.w800,
                    fontSize: 14.5,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  desc,
                  style: const TextStyle(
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

  Widget _buildAppInfo() {
    return _panel(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeading(
            Icons.smartphone_outlined,
            'Informasi Aplikasi',
            tint: const Color(0xFFE8F6FC),
            fg: const Color(0xFF0284C7),
          ),
          const SizedBox(height: AppSpacing.md),
          const Text(
            'Aplikasi pendamping pengiriman dan perlengkapan seller dalam tahap pengembangan. Tarif pengiriman dihitung melalui layanan ongkir, dan simulasi pembayaran menggunakan Midtrans Sandbox.',
            style: TextStyle(color: AppColors.slate500, height: 1.45),
          ),
          const SizedBox(height: AppSpacing.sm + 2),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              _infoPill('Status: Pratinjau Aplikasi'),
              _infoPill('Tampilan: Terang'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _infoPill(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.mint,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: const Color(0xFFC8E7DC)),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: AppColors.teal700,
          fontSize: 11.5,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }

  Widget _buildLicensesCard(BuildContext context) {
    return _panel(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeading(
            Icons.verified_user_outlined,
            'Lisensi Pihak Ketiga',
            tint: const Color(0xFFF5ECFF),
            fg: const Color(0xFF7C3AED),
          ),
          const SizedBox(height: AppSpacing.sm + 2),
          const Text(
            'Lihat daftar lisensi pustaka sumber terbuka yang digunakan oleh aplikasi Flutter ini.',
            style: TextStyle(color: AppColors.slate500, height: 1.45),
          ),
          const SizedBox(height: AppSpacing.md),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppSizes.minTouch),
            child: OutlinedButton.icon(
              onPressed: () => showLicensePage(
                context: context,
                applicationName: 'Ongkirin',
                applicationLegalese: 'Shipping & Seller Companion (Demo)',
              ),
              icon: const Icon(Icons.description_outlined, size: 19),
              label: const Text('Lihat lisensi Flutter'),
            ),
          ),
        ],
      ),
    );
  }
}
