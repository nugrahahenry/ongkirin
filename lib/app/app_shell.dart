import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../core/widgets/ongkirin_components.dart';
import '../data/models/catalog_page.dart';
import '../data/models/order_detail.dart';
import '../data/models/product.dart';
import '../data/services/supabase_rest_service.dart';
import '../features/account/account_screen.dart';
import '../features/account/account_controller.dart';
import '../features/addresses/address_controller.dart';
import '../features/calculator/calculator_controller.dart';
import '../features/calculator/home_screen.dart';
import '../features/catalog/catalog_controller.dart';
import '../features/catalog/product_detail_screen.dart';
import '../features/commerce/commerce_controller.dart';
import '../features/commerce/commerce_screen.dart';
import '../features/home/home_landing_screen.dart';
import '../features/orders/orders_screen.dart';
import '../features/orders/orders_controller.dart';
import '../features/payment/payment_controller.dart';
import '../features/checkout/checkout_v2_controller.dart';
import '../features/checkout/checkout_v2_screen.dart';
import '../features/commerce/cart_screen.dart';

class AppShell extends StatefulWidget {
  final CalculatorController calculatorController;
  final CatalogController catalogController;
  final CommerceController commerceController;
  final SupabaseRestService service;
  final OrdersController ordersController;
  final AddressController addressController;
  final AccountController accountController;
  final PaymentController paymentController;
  final CheckoutV2Controller checkoutController;
  final VoidCallback onOpenApiSetup;

  const AppShell({
    super.key,
    required this.calculatorController,
    required this.catalogController,
    required this.commerceController,
    required this.service,
    required this.ordersController,
    required this.addressController,
    required this.accountController,
    required this.paymentController,
    required this.checkoutController,
    required this.onOpenApiSetup,
  });

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  static const _centerActionSize = 56.0;
  int _selectedIndex = 0;
  OrderStatusGroup? _ordersFocusFilter;

  List<Widget> get _roots => [
    HomeLandingScreen(
      catalogController: widget.catalogController,
      commerceController: widget.commerceController,
      onOpenCommerce: _openCommerce,
      onOpenAccount: () => _selectRoot(3),
      onOpenProduct: _openProduct,
      onOpenCalculator: _openCalculator,
      onOpenCart: _openCart,
    ),
    CommerceScreen(
      catalogController: widget.catalogController,
      controller: widget.commerceController,
      onOpenAccount: () => _selectRoot(3),
      onOpenProduct: _openProduct,
      onOpenCart: _openCart,
    ),
    OrdersScreen(
      key: ValueKey(_ordersFocusFilter),
      controller: widget.ordersController,
      service: widget.service,
      paymentController: widget.paymentController,
      commerceController: widget.commerceController,
      onOpenAccount: () => _selectRoot(3),
      initialFilter: _ordersFocusFilter,
    ),
    AccountScreen(
      service: widget.service,
      controller: widget.accountController,
      addressController: widget.addressController,
      calculatorController: widget.calculatorController,
      onOpenOrders: () => _selectRoot(2),
    ),
  ];

  void _selectRoot(int index) {
    if (!mounted) return;
    setState(() {
      _selectedIndex = index;
      if (index != 2) _ordersFocusFilter = null;
    });
  }

  void _openCalculator() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => HomeScreen(
          controller: widget.calculatorController,
          onOpenApiSetup: widget.onOpenApiSetup,
          onOpenAccount: () => _selectRoot(3),
          onOpenCommerce: () => _selectRoot(1),
        ),
      ),
    );
  }

  void _openCommerce(String? contextId) {
    final isCollection = EditorialCollections.byId(contextId) != null;
    widget.catalogController.load(
      nextQuery: widget.catalogController.query.copyWith(
        categorySlug: isCollection ? null : contextId,
        categorySlugs: const {},
        collectionId: isCollection ? contextId : null,
      ),
    );
    _selectRoot(1);
  }

  void _openProduct(Product product) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ProductDetailScreen(
          productId: product.id,
          service: widget.service,
          commerceController: widget.commerceController,
          onOpenAccount: () => _selectRoot(3),
        ),
      ),
    );
  }

  Future<void> _openCart() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CartScreen(
          controller: widget.commerceController,
          onOpenAccount: _openAccountFromOverlay,
          onOpenCheckout: _openCheckout,
        ),
      ),
    );
  }

  Future<void> _openCheckout() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CheckoutV2Screen(
          service: widget.service,
          commerceController: widget.commerceController,
          controller: widget.checkoutController,
          paymentController: widget.paymentController,
          onOpenAccount: _openAccountFromOverlay,
          onOpenOrders: _openOrdersFromOverlay,
        ),
      ),
    );
  }

  void _openAccountFromOverlay() {
    Navigator.of(context).popUntil((route) => route.isFirst);
    _selectRoot(3);
  }

  void _openOrdersFromOverlay() {
    Navigator.of(context).popUntil((route) => route.isFirst);
    if (!mounted) return;
    setState(() {
      _ordersFocusFilter = OrderStatusGroup.pending;
      _selectedIndex = 2;
    });
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 600;
        final content = IndexedStack(index: _selectedIndex, children: _roots);
        return Scaffold(
          body: wide
              ? Row(
                  children: [
                    _buildRail(),
                    const VerticalDivider(width: 1),
                    Expanded(child: content),
                  ],
                )
              : content,
          bottomNavigationBar: wide ? null : _buildNavigationBar(),
          floatingActionButton: wide
              ? null
              : Semantics(
                  button: true,
                  label: 'Cek Ongkir. Buka kalkulator pengiriman.',
                  child: SizedBox(
                    width: _centerActionSize,
                    height: _centerActionSize,
                    child: FloatingActionButton(
                      onPressed: _openCalculator,
                      tooltip: 'Cek ongkir',
                      backgroundColor: AppColors.teal700,
                      foregroundColor: Colors.white,
                      shape: const CircleBorder(),
                      child: const Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.calculate_rounded, size: 24),
                          SizedBox(height: 1),
                          Padding(
                            padding: EdgeInsets.symmetric(horizontal: 4),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                'Cek Ongkir',
                                maxLines: 1,
                                style: TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
          floatingActionButtonLocation:
              FloatingActionButtonLocation.centerDocked,
        );
      },
    );
  }

  Widget _buildNavigationBar() {
    return SafeArea(
      top: false,
      child: SizedBox(
        height: 72,
        child: BottomAppBar(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            children: [
              _buildNavButton(
                0,
                Icons.home_outlined,
                Icons.home_rounded,
                'Home',
              ),
              _buildNavButton(
                1,
                Icons.storefront_outlined,
                Icons.storefront_rounded,
                'Toko',
              ),
              const SizedBox(width: _centerActionSize),
              _buildNavButton(
                2,
                Icons.receipt_long_outlined,
                Icons.receipt_long_rounded,
                'Pesanan',
              ),
              _buildNavButton(
                3,
                Icons.account_circle_outlined,
                Icons.account_circle_rounded,
                'Akun',
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNavButton(
    int index,
    IconData icon,
    IconData selectedIcon,
    String label,
  ) {
    final selected = _selectedIndex == index;
    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        child: InkWell(
          onTap: () => _selectRoot(index),
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(
            height: 64,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(selected ? selectedIcon : icon),
                const SizedBox(height: 2),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      maxLines: 1,
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRail() {
    return NavigationRail(
      selectedIndex: _selectedIndex,
      onDestinationSelected: _selectRoot,
      labelType: NavigationRailLabelType.all,
      leading: Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Column(
          children: [
            const OngkirinBrandMark(compact: true, showWordmark: false),
            const SizedBox(height: 8),
            Semantics(
              button: true,
              label: 'Cek Ongkir. Buka kalkulator pengiriman.',
              child: IconButton(
                tooltip: 'Cek ongkir',
                onPressed: _openCalculator,
                icon: const Icon(Icons.calculate_rounded),
              ),
            ),
          ],
        ),
      ),
      destinations: const [
        NavigationRailDestination(
          icon: Icon(Icons.home_outlined),
          selectedIcon: Icon(Icons.home_rounded),
          label: Text('Home'),
        ),
        NavigationRailDestination(
          icon: Icon(Icons.storefront_outlined),
          selectedIcon: Icon(Icons.storefront_rounded),
          label: Text('Toko'),
        ),
        NavigationRailDestination(
          icon: Icon(Icons.receipt_long_outlined),
          selectedIcon: Icon(Icons.receipt_long_rounded),
          label: Text('Pesanan'),
        ),
        NavigationRailDestination(
          icon: Icon(Icons.account_circle_outlined),
          selectedIcon: Icon(Icons.account_circle_rounded),
          label: Text('Akun'),
        ),
      ],
    );
  }
}
