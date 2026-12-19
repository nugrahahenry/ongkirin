import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../data/models/product.dart';
import 'commerce_controller.dart';

class CommerceScreen extends StatefulWidget {
  final CommerceController controller;

  const CommerceScreen({super.key, required this.controller});

  @override
  State<CommerceScreen> createState() => _CommerceScreenState();
}

class _CommerceScreenState extends State<CommerceScreen> {
  late final TextEditingController _searchController;
  final _currency = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  CommerceController get controller => widget.controller;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController();
    controller.loadCatalog();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    await controller.loadCatalog(search: _searchController.text);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        return Scaffold(
          appBar: AppBar(
            title: const Text('Toko Ongkirin'),
            actions: [
              IconButton(
                tooltip: 'Keranjang',
                onPressed: () => _showCart(context),
                icon: Badge(
                  isLabelVisible: controller.cart.itemCount > 0,
                  label: Text('${controller.cart.itemCount}'),
                  child: const Icon(Icons.shopping_bag_outlined),
                ),
              ),
              const SizedBox(width: 8),
            ],
          ),
          body: RefreshIndicator(
            onRefresh: () => controller.loadCatalog(search: _searchController.text),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
              children: [
                _buildHero(),
                const SizedBox(height: 18),
                _buildSearchField(),
                if (controller.errorMessage != null) ...[
                  const SizedBox(height: 14),
                  _buildError(controller.errorMessage!),
                ],
                const SizedBox(height: 20),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Produk pilihan',
                        style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                      ),
                    ),
                    if (controller.isLoading)
                      const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                if (!controller.isLoading && controller.products.isEmpty)
                  _buildEmptyState()
                else
                  ...controller.products.map(_buildProductCard),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildHero() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF0F172A), Color(0xFF0F766E)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.inventory_2_outlined, color: Color(0xFFF59E0B), size: 30),
          SizedBox(height: 14),
          Text(
            'Siapkan pengirimanmu',
            style: TextStyle(color: Colors.white, fontSize: 23, fontWeight: FontWeight.w800),
          ),
          SizedBox(height: 6),
          Text(
            'Temukan perlengkapan pengiriman yang praktis dalam satu tempat.',
            style: TextStyle(color: Color(0xFFE2E8F0), height: 1.4),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchField() {
    return TextField(
      controller: _searchController,
      textInputAction: TextInputAction.search,
      onSubmitted: (_) => _search(),
      decoration: InputDecoration(
        hintText: 'Cari produk',
        prefixIcon: const Icon(Icons.search_rounded),
        suffixIcon: IconButton(
          tooltip: 'Cari',
          onPressed: controller.isLoading ? null : _search,
          icon: const Icon(Icons.arrow_forward_rounded),
        ),
      ),
    );
  }

  Widget _buildProductCard(Product product) {
    final available = product.isAvailableFor(1);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildProductImage(product),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product.name,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    product.description.isEmpty ? 'Perlengkapan pengiriman' : product.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Color(0xFF64748B), height: 1.3),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _currency.format(product.price),
                    style: const TextStyle(
                      color: Color(0xFF0F766E),
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          available ? 'Stok ${product.stock}' : 'Stok habis',
                          style: TextStyle(
                            color: available ? const Color(0xFF0F766E) : const Color(0xFFDC2626),
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      FilledButton.tonalIcon(
                        onPressed: !available || controller.isLoading
                            ? null
                            : () => _addToCart(product),
                        icon: const Icon(Icons.add_shopping_cart_rounded, size: 18),
                        label: const Text('Tambah'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProductImage(Product product) {
    if (product.imageUrl != null && product.imageUrl!.trim().isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Image.network(
          product.imageUrl!,
          width: 76,
          height: 76,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _imagePlaceholder(),
        ),
      );
    }
    return _imagePlaceholder();
  }

  Widget _imagePlaceholder() {
    return Container(
      width: 76,
      height: 76,
      decoration: BoxDecoration(
        color: const Color(0xFFE6FFFB),
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Icon(Icons.inventory_2_outlined, color: Color(0xFF0F766E), size: 32),
    );
  }

  Widget _buildEmptyState() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            const Icon(Icons.storefront_outlined, size: 42, color: Color(0xFF94A3B8)),
            const SizedBox(height: 10),
            const Text(
              'Belum ada produk',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            Text(
              _searchController.text.trim().isEmpty
                  ? 'Katalog akan tampil setelah produk dimasukkan ke Supabase.'
                  : 'Produk yang kamu cari belum tersedia.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Color(0xFF64748B), height: 1.4),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildError(String message) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF1F2),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFFECACA)),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline_rounded, color: Color(0xFFDC2626)),
          const SizedBox(width: 10),
          Expanded(child: Text(message)),
          IconButton(
            tooltip: 'Tutup',
            onPressed: controller.clearError,
            icon: const Icon(Icons.close_rounded),
          ),
        ],
      ),
    );
  }

  Future<void> _addToCart(Product product) async {
    await controller.addProductToCart(productId: product.id);
    if (!mounted) return;
    final message = controller.errorMessage ?? '${product.name} masuk ke keranjang.';
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _showCart(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => AnimatedBuilder(
        animation: controller,
        builder: (context, _) {
          final cart = controller.cart;
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Keranjang',
                          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                        ),
                      ),
                      Text('${cart.itemCount} item'),
                    ],
                  ),
                  const SizedBox(height: 14),
                  if (cart.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 24),
                      child: Center(child: Text('Keranjang masih kosong.')),
                    )
                  else ...[
                    ...controller.cartItems.map(
                      (item) => ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(item.product?.name ?? 'Produk'),
                        subtitle: Text(_currency.format(item.lineTotal)),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              onPressed: () => controller.updateCartQuantity(
                                cartItemId: item.id,
                                quantity: item.quantity - 1,
                              ),
                              icon: const Icon(Icons.remove_circle_outline),
                            ),
                            Text('${item.quantity}'),
                            IconButton(
                              onPressed: () => controller.updateCartQuantity(
                                cartItemId: item.id,
                                quantity: item.quantity + 1,
                              ),
                              icon: const Icon(Icons.add_circle_outline),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const Divider(height: 24),
                    Row(
                      children: [
                        const Expanded(
                          child: Text('Subtotal', style: TextStyle(fontWeight: FontWeight.w700)),
                        ),
                        Text(
                          _currency.format(cart.subtotal),
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ],
                    ),
                    if (cart.hasUnavailableItems) ...[
                      const SizedBox(height: 8),
                      const Text(
                        'Ada produk yang stoknya berubah. Periksa kembali sebelum checkout.',
                        style: TextStyle(color: Color(0xFFB45309), fontSize: 12),
                      ),
                    ],
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
