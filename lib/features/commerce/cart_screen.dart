import 'package:flutter/material.dart';

import '../../core/formatting/formatters.dart';
import '../../core/config/supabase_config.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/theme/ui_palette.dart';
import '../../core/widgets/ongkirin_components.dart';
import '../../core/widgets/ongkirin_skeleton.dart';
import '../../core/widgets/product_artwork_placeholder.dart';
import '../../data/models/cart_item.dart';
import 'commerce_controller.dart';

class CartScreen extends StatefulWidget {
  final CommerceController controller;
  final VoidCallback onOpenAccount;
  final VoidCallback? onOpenCheckout;

  const CartScreen({
    super.key,
    required this.controller,
    required this.onOpenAccount,
    this.onOpenCheckout,
  });

  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  final _selectedIds = <String>{};
  bool _selectionInitialized = false;
  bool _deleting = false;

  CommerceController get controller => widget.controller;

  @override
  void initState() {
    super.initState();
    controller.addListener(_onCartChanged);
    if (controller.service.isSignedIn) {
      controller.refreshCart();
    }
  }

  @override
  void dispose() {
    controller.removeListener(_onCartChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        if (!controller.service.isSignedIn) {
          return Scaffold(
            appBar: OngkirinHeader(
              title: 'Keranjang',
              light: true,
              backgroundAsset:
                  'assets/brand/motifs/brand-bg-header-wave-mint.png',
              onBack: () => Navigator.of(context).pop(),
            ),
            body: SafeArea(
              child: ListView(
                padding: const EdgeInsets.all(AppSpacing.lg),
                children: [
                  AuthRequiredPanel(
                    title: 'Masuk untuk melihat keranjang',
                    message:
                        'Keranjang hanya dibaca dari akun yang sedang aktif.',
                    onSignIn: widget.onOpenAccount,
                  ),
                ],
              ),
            ),
          );
        }
        return Scaffold(
          appBar: OngkirinHeader(
            title: 'Keranjang',
            light: true,
            backgroundAsset:
                'assets/brand/motifs/brand-bg-header-wave-mint.png',
            onBack: () => Navigator.of(context).pop(),
          ),
          body: SafeArea(child: _buildBody()),
        );
      },
    );
  }

  Widget _buildBody() {
    if (controller.isLoading && controller.cartItems.isEmpty) {
      return const OngkirinOrdersSkeleton();
    }
    if (controller.errorMessage != null && controller.cartItems.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          EmptyState(
            title: 'Keranjang belum dapat dimuat',
            message: controller.errorMessage!,
            icon: Icons.error_outline_rounded,
            artworkAsset: 'assets/states/state-general-error-512.webp',
            artworkLabel: 'Ilustrasi kendala saat memuat keranjang',
            onAction: controller.refreshCart,
            actionLabel: 'Coba lagi',
          ),
        ],
      );
    }
    if (controller.cartItems.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: const [
          EmptyState(
            title: 'Keranjang masih kosong',
            message: 'Produk yang kamu tambahkan akan tampil di sini.',
            icon: Icons.shopping_bag_outlined,
            artworkAsset: 'assets/states/state-empty-cart-512.webp',
            artworkLabel: 'Ilustrasi keranjang masih kosong',
          ),
        ],
      );
    }
    final invalidCount = controller.cartItems
        .where((item) => !item.isAvailable)
        .length;
    final hasUnknownPrice = controller.cartItems.any(
      (item) => item.product == null || !item.product!.hasValidPrice,
    );
    final subtotal = hasUnknownPrice
        ? 'Belum tersedia'
        : OngkirinFormatters.idr(controller.cart.subtotal);
    final checkoutEnabled =
        SupabaseConfig.e3TransactionsEnabled &&
        invalidCount == 0 &&
        !hasUnknownPrice &&
        widget.onOpenCheckout != null;
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.xxl,
      ),
      children: [
        Text(
          '${controller.cartItems.length} jenis produk · ${controller.cart.itemCount} unit',
          style: const TextStyle(color: AppColors.slate500),
        ),
        const SizedBox(height: AppSpacing.sm),
        const Text(
          'Pilih baris untuk dihapus',
          style: TextStyle(fontSize: 12, color: AppColors.slate500),
        ),
        const SizedBox(height: AppSpacing.sm),
        ...controller.cartItems.map(_buildRow),
        if (invalidCount > 0) ...[
          const SizedBox(height: AppSpacing.sm),
          Card(
            color: AppColors.warningSurface,
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Text(
                '$invalidCount produk perlu diperiksa. Checkout akan tetap ditahan sampai stok, harga, dan produk terverifikasi.',
                style: const TextStyle(color: AppColors.warning),
              ),
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        Container(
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
          child: Column(
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: AppSpacing.md,
                runSpacing: 4,
                children: [
                  const Text(
                    'Subtotal',
                    style: TextStyle(
                      color: UiPalette.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    subtotal,
                    style: const TextStyle(
                      color: AppColors.teal700,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -.2,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              const Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: AppSpacing.md,
                runSpacing: 4,
                children: [
                  Text('Ongkir', style: TextStyle(color: AppColors.slate500)),
                  Text(
                    'Dihitung saat checkout',
                    style: TextStyle(color: AppColors.slate500),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              ConstrainedBox(
                constraints: const BoxConstraints(
                  minWidth: double.infinity,
                  minHeight: AppSizes.primaryActionMinHeight,
                ),
                child: FilledButton(
                  onPressed: checkoutEnabled ? widget.onOpenCheckout : null,
                  child: Text(
                    checkoutEnabled
                        ? 'Lanjut checkout'
                        : 'Checkout v2 belum aktif',
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                checkoutEnabled
                    ? 'Total ongkir dan berat akan dihitung ulang oleh server saat checkout.'
                    : 'Checkout v2 menunggu verifikasi quote E3, alamat, toko, dan pembayaran Sandbox.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.slate500, fontSize: 12),
              ),
            ],
          ),
        ),
        if (_selectedIds.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          ConstrainedBox(
            constraints: const BoxConstraints(
              minWidth: double.infinity,
              minHeight: AppSizes.minTouch,
            ),
            child: OutlinedButton.icon(
              onPressed: _deleting ? null : _deleteSelected,
              icon: _deleting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.delete_outline_rounded),
              label: Text('Hapus ${_selectedIds.length} pilihan'),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildRow(CartItem item) {
    final valid = item.isAvailable;
    final selected = _selectedIds.contains(item.id);
    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.sm),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Checkbox(
              value: selected,
              onChanged: (value) {
                setState(() {
                  if (value == true) {
                    _selectedIds.add(item.id);
                  } else {
                    _selectedIds.remove(item.id);
                  }
                });
              },
            ),
            _buildProductArtwork(item),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.product?.name ?? 'Produk tidak tersedia',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    item.product?.hasValidPrice == true
                        ? '${OngkirinFormatters.idr(item.product!.price)} / unit'
                        : 'Harga belum tersedia',
                    style: const TextStyle(
                      color: AppColors.slate500,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    valid
                        ? 'Diminta ${item.quantity} · tersedia ${item.product!.availableQuantity}'
                        : 'Perlu diperiksa',
                    style: TextStyle(
                      color: valid ? AppColors.success : AppColors.warning,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Hapus produk',
              onPressed: _deleting
                  ? null
                  : () => controller.removeFromCart(item.id),
              icon: const Icon(Icons.delete_outline_rounded),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProductArtwork(CartItem item) {
    final imageUrl = item.product?.imageUrl?.trim();
    final uri = imageUrl == null ? null : Uri.tryParse(imageUrl);
    final hasRemoteImage =
        uri != null && (uri.scheme == 'http' || uri.scheme == 'https');
    return SizedBox(
      width: 64,
      height: 64,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadii.input),
        child: hasRemoteImage
            ? Image.network(
                uri.toString(),
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => _cartArtworkPlaceholder(item),
              )
            : _cartArtworkPlaceholder(item),
      ),
    );
  }

  Widget _cartArtworkPlaceholder(CartItem item) {
    return ProductArtworkPlaceholder(
      productName: item.product?.name ?? 'Produk',
      iconSize: 28,
    );
  }

  void _onCartChanged() {
    if (!mounted) return;
    if (!_selectionInitialized && controller.cartItems.isNotEmpty) {
      _selectionInitialized = true;
    }
    final currentIds = controller.cartItems.map((item) => item.id).toSet();
    _selectedIds.removeWhere((id) => !currentIds.contains(id));
  }

  Future<void> _deleteSelected() async {
    if (_selectedIds.isEmpty || _deleting) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus pilihan?'),
        content: Text(
          '${_selectedIds.length} baris akan dihapus dari keranjang.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() => _deleting = true);
    for (final id in _selectedIds.toList()) {
      await controller.removeFromCart(id);
      if (controller.errorMessage != null) break;
    }
    if (!mounted) return;
    setState(() {
      _deleting = false;
      _selectedIds.removeWhere(
        (id) => !controller.cartItems.any((item) => item.id == id),
      );
    });
  }
}
