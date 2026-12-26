import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_tokens.dart';
import '../core/widgets/brand_logo.dart';
import '../core/widgets/ongkirin_components.dart';
import '../data/models/catalog_page.dart';
import '../data/models/order_detail.dart';
import '../data/models/product.dart';
import '../data/services/supabase_rest_service.dart';
import '../features/account/account_screen.dart';
import '../features/account/account_controller.dart';
import '../features/addresses/address_controller.dart';
import '../features/auth/auth_screen.dart';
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
      onSearchCommerce: _searchCommerce,
      onOpenAccount: () => _openAuthOrAccount(returnToAccount: false),
      onOpenProduct: _openProduct,
      onOpenCalculator: _openCalculator,
      onOpenCart: _openCart,
    ),
    CommerceScreen(
      catalogController: widget.catalogController,
      controller: widget.commerceController,
      onOpenAccount: () => _openAuthOrAccount(returnToAccount: false),
      onOpenProduct: _openProduct,
      onOpenCart: _openCart,
    ),
    OrdersScreen(
      key: ValueKey(_ordersFocusFilter),
      controller: widget.ordersController,
      service: widget.service,
      paymentController: widget.paymentController,
      commerceController: widget.commerceController,
      onOpenAccount: () => _openAuthOrAccount(returnToAccount: false),
      initialFilter: _ordersFocusFilter,
    ),
    AccountScreen(
      service: widget.service,
      controller: widget.accountController,
      addressController: widget.addressController,
      calculatorController: widget.calculatorController,
      onOpenOrders: () => _selectRoot(2),
      onBackHome: () => _selectRoot(0),
    ),
  ];

  void _selectRoot(int index) {
    if (!mounted) return;
    if (index == 3 && !widget.service.isSignedIn) {
      _openAuthPage(returnToAccount: true);
      return;
    }
    setState(() {
      _selectedIndex = index;
      if (index != 2) _ordersFocusFilter = null;
    });
  }

  void _openAuthOrAccount({required bool returnToAccount}) {
    if (!widget.service.isSignedIn) {
      _openAuthPage(returnToAccount: returnToAccount);
      return;
    }
    _selectRoot(3);
  }

  void _openAuthPage({required bool returnToAccount}) {
    if (!mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: false,
        builder: (routeContext) => AuthScreen(
          service: widget.service,
          onBack: () => Navigator.of(routeContext).pop(),
          onAuthenticated: () {
            if (Navigator.of(routeContext).canPop()) {
              Navigator.of(routeContext).pop();
            }
            if (returnToAccount && mounted) {
              setState(() {
                _selectedIndex = 3;
                _ordersFocusFilter = null;
              });
            }
          },
        ),
      ),
    );
  }

  void _openCalculator() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => HomeScreen(
          controller: widget.calculatorController,
          onOpenApiSetup: widget.onOpenApiSetup,
          onOpenAccount: _openAccountFromOverlay,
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

  void _searchCommerce(String rawQuery) {
    final query = rawQuery.trim();
    widget.catalogController.load(
      nextQuery: widget.catalogController.query.copyWith(
        query: query,
        categorySlug: null,
        categorySlugs: const {},
        collectionId: null,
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
          onOpenAccount: _openAccountFromOverlay,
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
    if (!widget.service.isSignedIn) {
      _openAuthPage(returnToAccount: false);
      return;
    }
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
    final hideChrome = _selectedIndex == 3 && !widget.service.isSignedIn;
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= AppSizes.compactBreakpoint;
        final desktop = constraints.maxWidth >= AppSizes.wideBreakpoint;
        final content = _AnimatedRootSwitcher(
          index: _selectedIndex,
          children: _roots,
        );
        return Scaffold(
          body: wide && !hideChrome
              ? Row(
                  children: [
                    _buildSidebar(expanded: desktop),
                    Expanded(child: content),
                  ],
                )
              : content,
          bottomNavigationBar: wide || hideChrome
              ? null
              : _buildNavigationBar(),
          floatingActionButton: wide || hideChrome
              ? null
              : Semantics(
                  button: true,
                  label: 'Cek Ongkir. Buka kalkulator pengiriman.',
                  child: Container(
                    width: _centerActionSize + 4,
                    height: _centerActionSize + 4,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: const LinearGradient(
                        colors: [Color(0xFF0F766E), Color(0xFF0D9488)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      border: Border.all(color: Colors.white, width: 3),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.teal700.withAlpha(88),
                          blurRadius: 14,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Material(
                      color: Colors.transparent,
                      shape: const CircleBorder(),
                      child: InkWell(
                        onTap: _openCalculator,
                        customBorder: const CircleBorder(),
                        child: const Tooltip(
                          message: 'Cek ongkir',
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.calculate_rounded,
                                size: 22,
                                color: Colors.white,
                              ),
                              SizedBox(height: 1),
                              Padding(
                                padding: EdgeInsets.symmetric(horizontal: 4),
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    'Cek Ongkir',
                                    maxLines: 1,
                                    style: TextStyle(
                                      color: Colors.white,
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
                  ),
                ),
          floatingActionButtonLocation:
              FloatingActionButtonLocation.centerDocked,
        );
      },
    );
  }

  Widget _buildNavigationBar() {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white,
        border: const Border(top: BorderSide(color: Color(0xFFE2ECE8))),
        boxShadow: [
          BoxShadow(
            color: AppColors.navy900.withAlpha(16),
            blurRadius: 18,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 68,
          child: Padding(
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
                const SizedBox(width: _centerActionSize + 8),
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
    final color = selected ? AppColors.teal700 : AppColors.slate500;
    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        child: InkWell(
          onTap: () => _selectRoot(index),
          borderRadius: BorderRadius.circular(14),
          child: SizedBox(
            height: 60,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AnimatedScale(
                  scale: selected ? 1.08 : 1.0,
                  duration: const Duration(milliseconds: 180),
                  curve: Curves.easeOutBack,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOutCubic,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: selected ? AppColors.mint : Colors.transparent,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Icon(selected ? selectedIcon : icon, color: color),
                  ),
                ),
                const SizedBox(height: 2),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: color,
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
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

  Widget _buildSidebar({required bool expanded}) {
    const items = <(int, IconData, IconData, String)>[
      (0, Icons.home_outlined, Icons.home_rounded, 'Home'),
      (1, Icons.storefront_outlined, Icons.storefront_rounded, 'Toko'),
      (2, Icons.receipt_long_outlined, Icons.receipt_long_rounded, 'Pesanan'),
      (3, Icons.account_circle_outlined, Icons.account_circle_rounded, 'Akun'),
    ];
    return Container(
      width: expanded ? 228 : 84,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFDEF3EB), Color(0xFFF3FAF7), Color(0xFFFFFFFF)],
          stops: [0, .38, 1],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
        border: const Border(right: BorderSide(color: Color(0xFFD5E8E1))),
        boxShadow: [
          BoxShadow(
            color: AppColors.navy900.withAlpha(8),
            blurRadius: 16,
            offset: const Offset(2, 0),
          ),
        ],
      ),
      child: SafeArea(
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: expanded ? 16 : 10,
            vertical: 16,
          ),
          child: Column(
            crossAxisAlignment: expanded
                ? CrossAxisAlignment.stretch
                : CrossAxisAlignment.center,
            children: [
              Align(
                alignment: expanded ? Alignment.centerLeft : Alignment.center,
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: expanded ? 4 : 0),
                  child: expanded
                      ? const BrandLogo(
                          variant: BrandLogoVariant.horizontal,
                          width: 150,
                        )
                      : const OngkirinBrandMark(
                          compact: true,
                          showWordmark: false,
                        ),
                ),
              ),
              const SizedBox(height: 20),
              Semantics(
                button: true,
                label: 'Cek Ongkir. Buka kalkulator pengiriman.',
                child: _buildSidebarCalculatorButton(expanded: expanded),
              ),
              const SizedBox(height: 20),
              for (final item in items) ...[
                _buildSidebarItem(
                  index: item.$1,
                  icon: item.$2,
                  selectedIcon: item.$3,
                  label: item.$4,
                  expanded: expanded,
                ),
                const SizedBox(height: 6),
              ],
              const Spacer(),
              if (expanded)
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.mint.withAlpha(180),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFCDE7DD)),
                  ),
                  child: const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Kemas. Kirim. Tenang.',
                        style: TextStyle(
                          color: AppColors.navy900,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Shipping & Seller Companion',
                        style: TextStyle(
                          color: AppColors.slate500,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSidebarCalculatorButton({required bool expanded}) {
    final gradient = const LinearGradient(
      colors: [Color(0xFF0F766E), Color(0xFF0D9488)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: gradient,
        borderRadius: BorderRadius.circular(expanded ? 14 : 999),
        boxShadow: [
          BoxShadow(
            color: AppColors.teal700.withAlpha(64),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(expanded ? 14 : 999),
        child: InkWell(
          onTap: _openCalculator,
          borderRadius: BorderRadius.circular(expanded ? 14 : 999),
          child: Tooltip(
            message: 'Cek ongkir',
            child: expanded
                ? const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.calculate_rounded,
                          color: Colors.white,
                          size: 20,
                        ),
                        SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            'Cek Ongkir',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                : const SizedBox(
                    width: 48,
                    height: 48,
                    child: Icon(
                      Icons.calculate_rounded,
                      color: Colors.white,
                      size: 22,
                    ),
                  ),
          ),
        ),
      ),
    );
  }

  Widget _buildSidebarItem({
    required int index,
    required IconData icon,
    required IconData selectedIcon,
    required String label,
    required bool expanded,
  }) {
    final selected = _selectedIndex == index;
    return _ConsumerSidebarItem(
      icon: icon,
      selectedIcon: selectedIcon,
      label: label,
      selected: selected,
      expanded: expanded,
      onTap: () => _selectRoot(index),
    );
  }
}

class _AnimatedRootSwitcher extends StatefulWidget {
  final int index;
  final List<Widget> children;

  const _AnimatedRootSwitcher({required this.index, required this.children});

  @override
  State<_AnimatedRootSwitcher> createState() => _AnimatedRootSwitcherState();
}

class _AnimatedRootSwitcherState extends State<_AnimatedRootSwitcher>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 240),
    value: 1,
  );
  late final Animation<double> _opacity = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeOutCubic,
  );
  late final Animation<Offset> _offset = Tween<Offset>(
    begin: const Offset(0, 0.018),
    end: Offset.zero,
  ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));

  @override
  void didUpdateWidget(covariant _AnimatedRootSwitcher oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.index != widget.index) {
      if (MediaQuery.disableAnimationsOf(context)) {
        _controller.value = 1;
      } else {
        _controller.forward(from: 0);
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final stack = IndexedStack(index: widget.index, children: widget.children);
    if (MediaQuery.disableAnimationsOf(context)) return stack;
    return FadeTransition(
      opacity: _opacity,
      child: SlideTransition(position: _offset, child: stack),
    );
  }
}

class _ConsumerSidebarItem extends StatefulWidget {
  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final bool selected;
  final bool expanded;
  final VoidCallback onTap;

  const _ConsumerSidebarItem({
    required this.icon,
    required this.selectedIcon,
    required this.label,
    required this.selected,
    required this.expanded,
    required this.onTap,
  });

  @override
  State<_ConsumerSidebarItem> createState() => _ConsumerSidebarItemState();
}

class _ConsumerSidebarItemState extends State<_ConsumerSidebarItem> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final selected = widget.selected;
    final expanded = widget.expanded;
    final activeColor = selected || _hovered
        ? AppColors.teal700
        : const Color(0xFF334155);
    return Semantics(
      button: true,
      selected: selected,
      label: widget.label,
      child: MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            onTap: widget.onTap,
            borderRadius: BorderRadius.circular(14),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOutCubic,
              padding: EdgeInsets.symmetric(
                horizontal: expanded ? 12 : 6,
                vertical: 10,
              ),
              decoration: BoxDecoration(
                gradient: selected
                    ? const LinearGradient(
                        colors: [Color(0xFFCDEEE3), Color(0xFFE6F6F0)],
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                      )
                    : null,
                color: !selected && _hovered
                    ? AppColors.teal700.withAlpha(14)
                    : null,
                borderRadius: BorderRadius.circular(14),
                border: selected
                    ? Border.all(color: const Color(0xFF9CD4C1))
                    : Border.all(color: Colors.transparent),
              ),
              child: expanded
                  ? Row(
                      children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOutCubic,
                          width: 4,
                          height: selected ? 22 : (_hovered ? 12 : 0),
                          decoration: BoxDecoration(
                            color: selected
                                ? AppColors.teal700
                                : AppColors.teal700.withAlpha(90),
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                        const SizedBox(width: 10),
                        AnimatedScale(
                          scale: selected ? 1.1 : (_hovered ? 1.06 : 1.0),
                          duration: const Duration(milliseconds: 180),
                          curve: Curves.easeOutBack,
                          child: Icon(
                            selected ? widget.selectedIcon : widget.icon,
                            color: activeColor,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            widget.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: activeColor,
                              fontSize: 14,
                              fontWeight: selected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    )
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AnimatedScale(
                          scale: selected ? 1.1 : (_hovered ? 1.06 : 1.0),
                          duration: const Duration(milliseconds: 180),
                          curve: Curves.easeOutBack,
                          child: Icon(
                            selected ? widget.selectedIcon : widget.icon,
                            color: activeColor,
                            size: 22,
                          ),
                        ),
                        const SizedBox(height: 3),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            widget.label,
                            maxLines: 1,
                            style: TextStyle(
                              color: activeColor,
                              fontSize: 11,
                              fontWeight: selected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
