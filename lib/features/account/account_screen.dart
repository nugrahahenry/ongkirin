import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/config/supabase_config.dart';
import '../../core/feedback/ongkirin_feedback.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/validation/content_filter.dart';
import '../../core/widgets/asset_artwork.dart';
import '../../core/widgets/ongkirin_components.dart';
import '../../data/services/supabase_rest_service.dart';
import '../../data/repositories/seller_repository.dart';
import '../../data/repositories/fulfillment_repository.dart';
import '../payment/store_balance.dart';
import '../addresses/address_screen.dart';
import '../addresses/address_controller.dart';
import '../admin/hosted_admin.dart';
import '../auth/auth_screen.dart';
import '../calculator/calculator_controller.dart';
import '../favorites/favorites_screen.dart';
import '../info/about_ongkirin_screen.dart';
import '../info/info_help_screen.dart';
import '../info/notifications_screen.dart';
import 'account_controller.dart';
import 'seller_screen.dart';

class AccountScreen extends StatefulWidget {
  final SupabaseRestService service;
  final AccountController controller;
  final AddressController addressController;
  final CalculatorController calculatorController;
  final VoidCallback onOpenOrders;
  final VoidCallback? onBackHome;
  final VoidCallback? onOpenInbox;

  const AccountScreen({
    super.key,
    required this.service,
    required this.controller,
    required this.addressController,
    required this.calculatorController,
    required this.onOpenOrders,
    this.onBackHome,
    this.onOpenInbox,
  });

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  StreamSubscription? _sessionSubscription;

  @override
  void initState() {
    super.initState();
    _sessionSubscription = widget.service.sessionChanges.listen((_) {
      if (!mounted) return;
      widget.controller.clearForAccountChange();
      widget.addressController.clearForAccountChange();
      if (widget.service.isSignedIn) widget.controller.load();
      setState(() {});
    });
    if (widget.service.isSignedIn) widget.controller.load();
  }

  @override
  void dispose() {
    unawaited(_sessionSubscription?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.service.isSignedIn) {
      return AuthScreen(service: widget.service, onBack: widget.onBackHome);
    }
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final isDesktop =
            MediaQuery.sizeOf(context).width >= AppSizes.wideBreakpoint;
        return Scaffold(
          appBar: OngkirinHeader(
            title: 'Akun Ongkirin',
            titleWidget: isDesktop
                ? const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Akun',
                        style: TextStyle(
                          color: AppColors.navy900,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          height: 1.1,
                        ),
                      ),
                      Text(
                        'Profil, alamat pengiriman, dan pengaturan akun',
                        style: TextStyle(
                          color: AppColors.slate500,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  )
                : const OngkirinBrandMark(compact: true),
            light: true,
            backgroundAsset:
                'assets/brand/motifs/brand-bg-header-wave-mint.png',
          ),
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 960),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.lg,
                    AppSpacing.lg,
                    120,
                  ),
                  children: [
                    _buildAccountIntro(),
                    const SizedBox(height: AppSpacing.md),
                    _buildProfileCard(),
                    const SizedBox(height: AppSpacing.lg),
                    _buildMenu(),
                    const SizedBox(height: AppSpacing.lg),
                    OutlinedButton.icon(
                      onPressed: _confirmSignOut,
                      icon: const Icon(Icons.logout_rounded),
                      label: const Text('Keluar'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildAccountIntro() {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        gradient: AppGradients.signatureMint,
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
      child: LayoutBuilder(
        builder: (context, constraints) {
          final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
          final showArt = constraints.maxWidth >= 290 && scale < 1.5;
          final artSize = constraints.maxWidth < 360 ? 84.0 : 108.0;
          const copy = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Akun Saya',
                style: TextStyle(
                  color: AppColors.navy900,
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -.4,
                ),
              ),
              SizedBox(height: AppSpacing.xs),
              Text(
                'Kelola profil, alamat pengiriman, dan riwayat pesanan dari satu tempat.',
                style: TextStyle(
                  color: AppColors.slate500,
                  height: 1.4,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          );
          if (!showArt) return copy;
          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const Expanded(child: copy),
              const SizedBox(width: AppSpacing.sm),
              SizedBox(
                width: artSize,
                height: artSize,
                child: AssetArtwork(
                  key: const ValueKey('rin-account-artwork'),
                  assetPath: 'assets/hero/rin-account-branded-512.webp',
                  semanticLabel: 'Ilustrasi Rin untuk Akun Saya',
                  fit: BoxFit.contain,
                  fallbackBuilder: (_) => const SizedBox.shrink(),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildProfileCard() {
    final profile = widget.controller.profile;
    final session = widget.service.session;
    final name = profile?.fullName.trim().isNotEmpty == true
        ? profile!.fullName
        : 'Akun Ongkirin';
    final email = session?.email?.trim().isNotEmpty == true
        ? session!.email!
        : 'Email sesi aktif';
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadii.card + 2),
        border: Border.all(color: const Color(0xFFE2ECE8)),
        boxShadow: [
          BoxShadow(
            color: AppColors.navy900.withAlpha(10),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 60,
            height: 60,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFFCDEBE0), Color(0xFFE8F7F1)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Text(
              _initials(name),
              style: const TextStyle(
                color: AppColors.teal700,
                fontSize: 20,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: const TextStyle(
                    color: AppColors.navy900,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -.2,
                  ),
                ),
                const SizedBox(height: 3),
                Text(email, style: const TextStyle(color: AppColors.slate500)),
                if (profile != null) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.mint,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: const Color(0xFFC8E7DC)),
                    ),
                    child: Text(
                      profile.isAdmin ? 'Admin' : 'Pengguna',
                      style: const TextStyle(
                        color: AppColors.teal700,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
                if (widget.controller.errorMessage != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    widget.controller.errorMessage!,
                    style: const TextStyle(
                      color: AppColors.warning,
                      fontSize: 12,
                    ),
                  ),
                ],
              ],
            ),
          ),
          IconButton.filledTonal(
            tooltip: 'Edit profil',
            onPressed: _editProfile,
            icon: const Icon(Icons.edit_outlined, size: 20),
          ),
        ],
      ),
    );
  }

  Widget _menuIcon(
    IconData icon, {
    Color tint = AppColors.mint,
    Color fg = AppColors.teal700,
  }) {
    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        color: tint,
        borderRadius: BorderRadius.circular(11),
      ),
      alignment: Alignment.center,
      child: Icon(icon, color: fg, size: 20),
    );
  }

  Widget _buildMenu() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadii.card + 2),
        border: Border.all(color: const Color(0xFFE2ECE8)),
        boxShadow: [
          BoxShadow(
            color: AppColors.navy900.withAlpha(10),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          ListTile(
            leading: _menuIcon(Icons.location_on_outlined),
            title: const Text(
              'Alamat Saya',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Text(
              SupabaseConfig.e7AddressesEnabled
                  ? 'Atur alamat dan tujuan utama'
                  : 'Alamat belum tersedia',
            ),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: _openAddresses,
          ),
          // Profile visibility is only a shortcut. The workspace requires ADM-CAP.
          if (SupabaseConfig.hostedAdmin && widget.controller.profile?.isAdmin == true) ...[
            const Divider(height: 1, indent: 68),
            ListTile(
              leading: _menuIcon(Icons.admin_panel_settings_outlined),
              title: const Text('Panel Admin', style: TextStyle(fontWeight: FontWeight.w700)),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => HostedAdmin(service: widget.service),
              )),
            ),
          ],
          // Profile data may be unavailable on A5. The seller RPC checks the
          // live user role and session before returning any application.
          if (SellerRepository.featureEnabled &&
              SellerRepository.supportsOrigin(SupabaseConfig.projectUrl) &&
              widget.controller.profile?.isAdmin != true) ...[
            const Divider(height: 1, indent: 68),
            ListTile(
              leading: _menuIcon(Icons.storefront_outlined),
              title: const Text(
                'Akun seller',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: const Text('Daftar atau cek status verifikasi'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () {
                final repository = SellerRepository(
                  client: widget.service.client,
                  origin: SupabaseConfig.projectUrl,
                  enabled: SellerRepository.featureEnabled,
                  readSession: () => mounted ? widget.service.session : null,
                );
                Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => SellerScreen(repository: repository),
                  ),
                );
              },
            ),
          ],
          const Divider(height: 1, indent: 68),
          ListTile(
            leading: _menuIcon(
              Icons.favorite_border_rounded,
              tint: const Color(0xFFFFECEF),
              fg: const Color(0xFFE11D48),
            ),
            title: const Text(
              'Favorit',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: const Text('Penyimpanan favorit belum tersedia'),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: _openFavorites,
          ),
          const Divider(height: 1, indent: 68),
          ListTile(
            leading: _menuIcon(
              Icons.receipt_long_outlined,
              tint: const Color(0xFFFFF3DC),
              fg: const Color(0xFFD97706),
            ),
            title: const Text(
              'Pesanan Saya',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: const Text('Lacak status pembayaran dan pesanan'),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: widget.onOpenOrders,
          ),
          const Divider(height: 1, indent: 68),
          if (SupabaseConfig.orderOperations &&
              FulfillmentRepository.featureEnabled &&
              widget.controller.profile?.isAdmin != true) ...[
            ListTile(
              leading: _menuIcon(
                Icons.account_balance_wallet_outlined,
                tint: AppColors.mint,
                fg: AppColors.teal700,
              ),
              title: const Text(
                'Saldo Ongkirin',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: const Text('Riwayat refund dan pembayaran'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () {
                final repo = FulfillmentRepository(
                  client: widget.service.client,
                  origin: SupabaseConfig.projectUrl,
                  readSession: () => mounted ? widget.service.session : null,
                  operator: false,
                );
                Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => BalanceScreen(repo)),
                );
              },
            ),
            const Divider(height: 1, indent: 68),
          ],
          ListTile(
            leading: _menuIcon(
              Icons.notifications_none_rounded,
              tint: const Color(0xFFE8F6FC),
              fg: const Color(0xFF0284C7),
            ),
            title: const Text(
              'Notifikasi',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Text(
              widget.onOpenInbox == null
                  ? 'Notifikasi belum tersedia'
                  : 'Pembaruan pesanan dan pengiriman',
            ),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: widget.onOpenInbox ?? _openNotifications,
          ),
          const Divider(height: 1, indent: 68),
          ListTile(
            leading: _menuIcon(
              Icons.help_outline_rounded,
              tint: const Color(0xFFE8F6FC),
              fg: const Color(0xFF0284C7),
            ),
            title: const Text(
              'Info & Bantuan',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: const Text('Panduan cek ongkir, belanja, dan FAQ'),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: _openInfoHelp,
          ),
          const Divider(height: 1, indent: 68),
          ListTile(
            leading: _menuIcon(
              Icons.info_outline_rounded,
              tint: const Color(0xFFF5ECFF),
              fg: const Color(0xFF7C3AED),
            ),
            title: const Text(
              'Tentang Ongkirin',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: const Text('Brand story, karakter, dan lisensi'),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: _openAbout,
          ),
        ],
      ),
    );
  }

  Future<void> _openAddresses() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AddressScreen(
          controller: widget.addressController,
          calculatorController: widget.calculatorController,
        ),
      ),
    );
  }

  Future<void> _editProfile() async {
    final profile = widget.controller.profile;
    final name = TextEditingController(text: profile?.fullName ?? '');
    final phone = TextEditingController(text: profile?.phone ?? '');
    final formKey = GlobalKey<FormState>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Edit profil'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: name,
                decoration: const InputDecoration(labelText: 'Nama lengkap'),
                validator: ContentFilter.validateDisplayName,
              ),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                controller: phone,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Nomor telepon'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState?.validate() ?? false) {
                Navigator.pop(context, true);
              }
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await widget.controller.updateProfile(
        fullName: name.text,
        phone: phone.text,
      );
      if (mounted) {
        final error = widget.controller.errorMessage;
        if (error == null) {
          OngkirinFeedback.showSuccess(context, 'Profil berhasil diperbarui.');
        } else {
          OngkirinFeedback.showError(context, error);
        }
      }
    }
    name.dispose();
    phone.dispose();
  }

  Future<void> _confirmSignOut() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Keluar dari akun?'),
        content: const Text(
          'Sesi akun akan ditutup dan data privat di layar ini akan dibersihkan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await widget.service.signOut();
      if (mounted) OngkirinFeedback.showSuccess(context, 'Logout berhasil.');
    }
  }

  void _openFavorites() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const FavoritesScreen()));
  }

  void _openNotifications() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const NotificationsScreen()),
    );
  }

  void _openInfoHelp() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const InfoHelpScreen()));
  }

  void _openAbout() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const AboutOngkirinScreen()));
  }

  String _initials(String value) {
    final parts = value
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'O';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return '${parts.first.substring(0, 1)}${parts.last.substring(0, 1)}'
        .toUpperCase();
  }
}
