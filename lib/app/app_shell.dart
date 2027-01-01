import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_tokens.dart';
import '../core/widgets/brand_logo.dart';
import '../core/widgets/cek_ongkir_centerpiece.dart';
import '../core/widgets/ongkirin_components.dart';
import '../data/models/catalog_page.dart';
import '../data/models/catalog_query.dart';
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
import '../data/repositories/fulfillment_repository.dart';
import '../features/orders/order_notification_bell.dart';
import '../features/commerce/commerce_screen.dart';
import '../features/home/home_landing_screen.dart';
import '../features/orders/order_detail_screen.dart';
import '../features/orders/orders_screen.dart';
import '../core/config/supabase_config.dart';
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
  static const _centerActionSize = 58.0;
  int _selectedIndex = 0;
  OrderStatusGroup? _ordersFocusFilter;
  bool _sidebarCollapsed = false;

  bool get _inboxEnabled =>
      SupabaseConfig.orderOperations &&
      SupabaseConfig.e7OrdersEnabled &&
      FulfillmentRepository.featureEnabled;

  FulfillmentRepository _ordersFeed() => FulfillmentRepository(
    client: widget.service.client,
    readSession: () => mounted ? widget.service.session : null,
    origin: SupabaseConfig.projectUrl,
    operator: false,
  );

  void _openNotifiedOrder(String id) {
    if (!mounted || !widget.service.isSignedIn) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => OrderDetailScreen(
          orderId: id,
          controller: widget.ordersController,
          paymentController: widget.paymentController,
          commerceController: widget.commerceController,
        ),
      ),
    );
  }

  List<Widget> get _roots => [
    HomeLandingScreen(
      orderBell: _inboxEnabled && _selectedIndex == 0
          ? StreamBuilder(
              stream: widget.service.sessionChanges,
              builder: (_, _) => widget.service.isSignedIn
                  ? OrderNotificationBell(
                      key: ValueKey(widget.service.session?.userId),
                      repository: _ordersFeed(),
                      onOrder: _openNotifiedOrder,
                    )
                  : const SizedBox.shrink(),
            )
          : null,
      catalogController: widget.catalogController,
      commerceController: widget.commerceController,
      onOpenCommerce: _openCommerce,
      onSearchCommerce: _searchCommerce,
      onOpenAccount: () => _openAuthOrAccount(returnToAccount: false),
      onOpenProduct: _openProduct,
      onOpenCalculator: _openCalculator,
      onOpenOrders: () => _selectRoot(2),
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
      onOpenInbox: _inboxEnabled
          ? () {
              if (widget.service.isSignedIn) {
                openOrderInbox(context, _ordersFeed(), _openNotifiedOrder);
              }
            }
          : null,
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
    if (index == 1) widget.commerceController.visits?.openCatalog();
    if (index == 2 &&
        widget.service.isSignedIn &&
        SupabaseConfig.e7OrdersEnabled) {
      widget.ordersController.load(refresh: true);
    }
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
          onOpenCommerce: () {
            Navigator.of(context).popUntil((route) => route.isFirst);
            _openCommerce(null);
          },
        ),
      ),
    );
  }

  void _openCommerce(String? contextId) {
    final isCollection = EditorialCollections.byId(contextId) != null;
    if (isCollection) {
      widget.commerceController.visits?.openCollection(contextId);
    }
    widget.catalogController.load(
      nextQuery: CatalogQuery(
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
      nextQuery: CatalogQuery(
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
          onShop: () {
            Navigator.of(context).pop();
            _openCommerce(null);
          },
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
          onOpenDetail: (id) => OrderDetailScreen.openAfterPayment(
            Navigator.of(context),
            orderId: id,
            orders: widget.ordersController,
            payment: widget.paymentController,
            commerce: widget.commerceController,
          ),
          onOpenHome: () {
            Navigator.of(context).popUntil((route) => route.isFirst);
            _selectRoot(0);
          },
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
              : CekOngkirCenterpiece.docked(
                  onTap: _openCalculator,
                  size: _centerActionSize + 2,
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
        gradient: const LinearGradient(
          colors: [Color(0xFFFFFFFF), Color(0xFFF6FBF9)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
        border: const Border(top: BorderSide(color: Color(0xFFD5E8E1))),
        boxShadow: [
          BoxShadow(
            color: AppColors.teal700.withAlpha(18),
            blurRadius: 20,
            offset: const Offset(0, -6),
          ),
          BoxShadow(
            color: AppColors.navy900.withAlpha(10),
            blurRadius: 8,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 70,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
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
                const SizedBox(width: _centerActionSize + 14),
                _buildNavButton(
                  2,
                  Icons.receipt_long_outlined,
                  Icons.receipt_long_rounded,
                  'Pesanan',
                ),
                _buildNavButton(
                  3,
                  Icons.person_outline_rounded,
                  Icons.person_rounded,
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
    final reduced = MediaQuery.disableAnimationsOf(context);
    final color = selected ? AppColors.teal700 : AppColors.slate500;
    final animDuration = reduced
        ? Duration.zero
        : const Duration(milliseconds: 210);
    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () {
              if (_selectedIndex != index) {
                HapticFeedback.selectionClick();
              }
              _selectRoot(index);
            },
            splashColor: AppColors.mint,
            highlightColor: AppColors.mint.withAlpha(110),
            borderRadius: BorderRadius.circular(16),
            child: SizedBox(
              height: 62,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AnimatedContainer(
                    duration: animDuration,
                    curve: Curves.easeOutCubic,
                    padding: EdgeInsets.symmetric(
                      horizontal: selected ? 16 : 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      gradient: selected ? AppGradients.activeNavPill : null,
                      borderRadius: BorderRadius.circular(999),
                      border: selected
                          ? Border.all(color: const Color(0xFF9DD5C3))
                          : Border.all(color: Colors.transparent),
                      boxShadow: selected
                          ? [
                              BoxShadow(
                                color: AppColors.teal700.withAlpha(32),
                                blurRadius: 10,
                                offset: const Offset(0, 3),
                              ),
                            ]
                          : const [],
                    ),
                    child: AnimatedScale(
                      scale: selected ? 1.12 : 1.0,
                      duration: animDuration,
                      curve: Curves.easeOutBack,
                      child: Icon(
                        selected ? selectedIcon : icon,
                        color: color,
                        size: 22,
                      ),
                    ),
                  ),
                  const SizedBox(height: 3),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: AnimatedDefaultTextStyle(
                        duration: animDuration,
                        style: TextStyle(
                          fontSize: 11.2,
                          color: color,
                          fontWeight: selected
                              ? FontWeight.w800
                              : FontWeight.w500,
                          letterSpacing: selected ? -0.1 : 0,
                        ),
                        child: Text(label, maxLines: 1),
                      ),
                    ),
                  ),
                  AnimatedContainer(
                    duration: animDuration,
                    curve: Curves.easeOutCubic,
                    width: selected ? 4 : 0,
                    height: selected ? 4 : 0,
                    margin: const EdgeInsets.only(top: 2),
                    decoration: const BoxDecoration(
                      color: AppColors.teal700,
                      shape: BoxShape.circle,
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

  Widget _buildSidebar({required bool expanded}) {
    final showExpanded = expanded && !_sidebarCollapsed;
    const items = <(int, IconData, IconData, String)>[
      (0, Icons.home_outlined, Icons.home_rounded, 'Home'),
      (1, Icons.storefront_outlined, Icons.storefront_rounded, 'Toko'),
      (2, Icons.receipt_long_outlined, Icons.receipt_long_rounded, 'Pesanan'),
      (3, Icons.account_circle_outlined, Icons.account_circle_rounded, 'Akun'),
    ];
    final reduced = MediaQuery.disableAnimationsOf(context);
    return AnimatedContainer(
      duration: reduced ? Duration.zero : const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      width: showExpanded ? 240 : 86,
      decoration: BoxDecoration(
        gradient: AppGradients.sidebarVertical,
        border: const Border(right: BorderSide(color: Color(0xFFD5E8E1))),
        boxShadow: [
          BoxShadow(
            color: AppColors.navy900.withAlpha(8),
            blurRadius: 18,
            offset: const Offset(2, 0),
          ),
        ],
      ),
      child: SafeArea(
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: showExpanded ? 14 : 10,
            vertical: 16,
          ),
          child: Column(
            crossAxisAlignment: showExpanded
                ? CrossAxisAlignment.stretch
                : CrossAxisAlignment.center,
            children: [
              if (showExpanded)
                Row(
                  children: [
                    const Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(left: 4),
                        child: BrandLogo(
                          variant: BrandLogoVariant.horizontal,
                          width: 146,
                        ),
                      ),
                    ),
                    if (expanded)
                      IconButton(
                        tooltip: 'Ciutkan sidebar',
                        visualDensity: VisualDensity.compact,
                        onPressed: () =>
                            setState(() => _sidebarCollapsed = true),
                        icon: const Icon(
                          Icons.menu_open_rounded,
                          color: AppColors.slate500,
                          size: 20,
                        ),
                      ),
                  ],
                )
              else
                Column(
                  children: [
                    const OngkirinBrandMark(compact: true, showWordmark: false),
                    if (expanded) ...[
                      const SizedBox(height: 6),
                      IconButton(
                        tooltip: 'Luaskan sidebar',
                        visualDensity: VisualDensity.compact,
                        onPressed: () =>
                            setState(() => _sidebarCollapsed = false),
                        icon: const Icon(
                          Icons.menu_rounded,
                          color: AppColors.slate500,
                          size: 20,
                        ),
                      ),
                    ],
                  ],
                ),
              const SizedBox(height: 18),
              showExpanded
                  ? CekOngkirCenterpiece.sidebarExpanded(onTap: _openCalculator)
                  : CekOngkirCenterpiece.sidebarCompact(onTap: _openCalculator),
              const SizedBox(height: 20),
              if (showExpanded)
                const Padding(
                  padding: EdgeInsets.fromLTRB(10, 0, 10, 6),
                  child: Text(
                    'NAVIGASI',
                    style: TextStyle(
                      color: AppColors.slate500,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.7,
                    ),
                  ),
                ),
              for (final item in items) ...[
                _buildSidebarItem(
                  index: item.$1,
                  icon: item.$2,
                  selectedIcon: item.$3,
                  label: item.$4,
                  expanded: showExpanded,
                ),
                const SizedBox(height: 5),
              ],
              const Spacer(),
              if (showExpanded)
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    gradient: AppGradients.signatureMint,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFCDE7DD)),
                  ),
                  child: const Row(
                    children: [
                      Icon(
                        Icons.verified_outlined,
                        color: AppColors.teal700,
                        size: 18,
                      ),
                      SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Kemas. Kirim. Tenang.',
                              style: TextStyle(
                                color: AppColors.navy900,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                            Text(
                              'Shipping & Seller Companion',
                              style: TextStyle(
                                color: AppColors.slate500,
                                fontSize: 10.5,
                              ),
                            ),
                          ],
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
  late int _displayedIndex = widget.index;
  bool _isForward = true;
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 340),
    value: 1,
  );

  late final Animation<double> _opacity = TweenSequence<double>([
    TweenSequenceItem(
      tween: Tween(
        begin: 1.0,
        end: 0.0,
      ).chain(CurveTween(curve: Curves.easeInCubic)),
      weight: 38,
    ),
    TweenSequenceItem(
      tween: Tween(
        begin: 0.0,
        end: 1.0,
      ).chain(CurveTween(curve: Curves.easeOutQuart)),
      weight: 62,
    ),
  ]).animate(_controller);

  late final Animation<double> _scale = TweenSequence<double>([
    TweenSequenceItem(
      tween: Tween(
        begin: 1.0,
        end: 0.978,
      ).chain(CurveTween(curve: Curves.easeInCubic)),
      weight: 38,
    ),
    TweenSequenceItem(
      tween: Tween(
        begin: 0.982,
        end: 1.0,
      ).chain(CurveTween(curve: Curves.easeOutQuart)),
      weight: 62,
    ),
  ]).animate(_controller);

  @override
  void initState() {
    super.initState();
    _controller.addListener(_swapAtMidpoint);
  }

  void _swapAtMidpoint() {
    if (_controller.value >= 0.38 && _displayedIndex != widget.index) {
      setState(() => _displayedIndex = widget.index);
    }
  }

  @override
  void didUpdateWidget(covariant _AnimatedRootSwitcher oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.index != widget.index) {
      _isForward = widget.index > oldWidget.index;
      if (MediaQuery.disableAnimationsOf(context)) {
        _displayedIndex = widget.index;
        _controller.value = 1;
      } else {
        _controller.forward(from: 0);
      }
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_swapAtMidpoint);
    _controller.dispose();
    super.dispose();
  }

  double _currentOffsetY(double t) {
    if (t >= 1.0) return 0.0;
    if (t < 0.38) {
      final outT = Curves.easeInCubic.transform(t / 0.38);
      return (_isForward ? -0.048 : 0.048) * outT;
    }
    final inT = Curves.easeOutQuart.transform((t - 0.38) / 0.62);
    return (_isForward ? -0.042 : 0.042) * (1 - inT);
  }

  @override
  Widget build(BuildContext context) {
    final activeIdx = MediaQuery.disableAnimationsOf(context)
        ? widget.index
        : _displayedIndex;
    final stack = IndexedStack(
      index: activeIdx,
      children: [
        for (var i = 0; i < widget.children.length; i++)
          TickerMode(
            enabled: i == activeIdx,
            child: ExcludeFocus(
              excluding: i != activeIdx,
              child: widget.children[i],
            ),
          ),
      ],
    );
    if (MediaQuery.disableAnimationsOf(context)) return stack;
    return AnimatedBuilder(
      animation: _controller,
      child: stack,
      builder: (context, child) {
        final offsetY = _currentOffsetY(_controller.value);
        return Transform.translate(
          offset: Offset(0, offsetY * MediaQuery.sizeOf(context).height),
          child: Transform.scale(
            scale: _scale.value,
            child: Opacity(opacity: _opacity.value, child: child),
          ),
        );
      },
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
      child: Tooltip(
        message: expanded ? '' : widget.label,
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
                  gradient: selected ? AppGradients.activeNavPill : null,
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
      ),
    );
  }
}
