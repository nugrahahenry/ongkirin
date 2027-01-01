import 'package:flutter/material.dart';

import '../../core/config/supabase_config.dart';
import '../../core/formatting/formatters.dart';
import '../../core/idempotency_key.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/ongkirin_components.dart';
import '../../core/widgets/ongkirin_refresh.dart';
import '../../core/widgets/ongkirin_skeleton.dart';
import '../../data/models/checkout_commit_result.dart';
import '../../data/models/checkout_store.dart';
import '../../data/models/checkout_v2.dart';
import '../../data/models/user_address.dart';
import '../../data/services/supabase_rest_service.dart';
import '../commerce/commerce_controller.dart';
import '../payment/payment_controller.dart';
import '../payment/payment_screen.dart';
import '../../data/repositories/fulfillment_repository.dart';
import '../payment/store_balance.dart';
import '../tools/tools_availability_panel.dart';
import 'active_cart_checkout_panel.dart';
import 'checkout_v2_controller.dart';

class CheckoutV2Screen extends StatefulWidget {
  final SupabaseRestService service;
  final CommerceController commerceController;
  final CheckoutV2Controller controller;
  final PaymentController paymentController;
  final VoidCallback onOpenAccount;
  final VoidCallback? onOpenOrders;
  final ValueChanged<String>? onOpenDetail;
  final VoidCallback? onOpenHome;

  const CheckoutV2Screen({
    super.key,
    required this.service,
    required this.commerceController,
    required this.controller,
    required this.paymentController,
    required this.onOpenAccount,
    this.onOpenOrders,
    this.onOpenDetail,
    this.onOpenHome,
  });

  @override
  State<CheckoutV2Screen> createState() => _CheckoutV2ScreenState();
}

class _CheckoutV2ScreenState extends State<CheckoutV2Screen> {
  List<UserAddress> _addresses = const [];
  List<CheckoutStore> _stores = const [];
  UserAddress? _address;
  CheckoutStore? _store;
  TrustedCourierService? _service;
  bool _loading = true;
  bool _committing = false;
  String? _loadError;
  String? _idempotencyKey;
  CheckoutCommitResult? _order;
  bool _showAllCouriers = false;
  bool _activeCartCheckoutBlocked = false;

  SupabaseRestService get service => widget.service;
  CommerceController get commerce => widget.commerceController;
  CheckoutV2Controller get checkout => widget.controller;
  @override
  void initState() {
    super.initState();
    _loadContext();
  }

  Future<void> _loadContext() async {
    if (!SupabaseConfig.e3TransactionsEnabled) {
      setState(() => _loading = false);
      return;
    }
    if (!service.isSignedIn) {
      setState(() => _loading = false);
      return;
    }
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final results = await Future.wait<Object>([
        service.fetchAddresses(),
        service.fetchActiveCheckoutStores(),
      ]);
      _addresses = results[0] as List<UserAddress>;
      _stores = results[1] as List<CheckoutStore>;
      _address =
          _addresses.where((value) => value.isDefault).firstOrNull ??
          _addresses.firstOrNull;
      _store = _stores.firstOrNull;
      _setDraftAndDiscover();
    } on SupabaseRestException catch (error) {
      _loadError = error.message;
    } catch (_) {
      _loadError = 'Alamat dan toko pengirim belum dapat dimuat. Coba lagi.';
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<CheckoutV2Line> get _validLines => commerce.cartItems
      .where((item) => item.isAvailable)
      .map(
        (item) =>
            CheckoutV2Line(productId: item.productId, quantity: item.quantity),
      )
      .toList(growable: false);

  CheckoutV2Draft _draft({String code = '', String serviceName = ''}) {
    return CheckoutV2Draft(
      source: CheckoutSource.cart,
      addressId: _address?.id ?? '',
      storeId: _store?.id ?? '',
      lines: _validLines,
      courierCode: code,
      courierService: serviceName,
    );
  }

  void _setDraftAndDiscover() {
    _showAllCouriers = false;
    _service = null;
    _idempotencyKey = null;
    final draft = _draft();
    checkout.setDraft(draft);
    if (draft.isContextValid) checkout.discoverServices();
  }

  Future<void> _selectService(TrustedCourierService selected) async {
    if (_committing || checkout.state == CheckoutV2State.quoting) return;
    _service = selected;
    final draft = _draft(code: selected.code, serviceName: selected.service);
    checkout.setCourierDraft(draft);
    await checkout.createQuote(
      courierCode: selected.code,
      courierService: selected.service,
    );
  }

  Future<void> _commit() async {
    final quote = checkout.quote;
    final buyer = service.session?.userId;
    if (buyer == null ||
        quote == null ||
        !checkout.canReview ||
        _committing ||
        _order != null) {
      return;
    }
    setState(() => _committing = true);
    try {
      final key = _idempotencyKey ??= newIdempotencyKey();
      final result = await service.commitCheckoutV2(
        quoteId: quote.quoteId,
        idempotencyKey: key,
      );
      if (!mounted || service.session?.userId != buyer) return;
      setState(() => _order = result);
      await commerce.loadAccountData();
    } on SupabaseRestException catch (error) {
      if (_isActiveCartCheckout(error.message)) {
        if (mounted) {
          setState(() => _activeCartCheckoutBlocked = true);
        }
      }
      _showMessage(error.message);
    } catch (_) {
      _showMessage('Checkout belum dapat dikonfirmasi. Coba lagi.');
    } finally {
      if (mounted) setState(() => _committing = false);
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final order = _order;
    if (order != null &&
        service.isSignedIn &&
        SupabaseConfig.e7PaymentSandboxEnabled) {
      final sandbox = PaymentScreen(
        orderId: order.orderId,
        invoiceNumber: order.invoiceNumber,
        total: order.total,
        controller: widget.paymentController,
        onBackToOrder: widget.onOpenDetail == null
            ? null
            : () => widget.onOpenDetail!(order.orderId),
        onBackToHome: widget.onOpenHome,
      );
      if (!SupabaseConfig.orderOperations ||
          !FulfillmentRepository.featureEnabled) {
        return sandbox;
      }
      return BalanceCheckout(
        key: ValueKey((order.orderId, service.session?.userId)),
        repository: FulfillmentRepository(
          client: service.client,
          origin: SupabaseConfig.projectUrl,
          readSession: () => mounted ? service.session : null,
          operator: false,
        ),
        id: order.orderId,
        invoice: order.invoiceNumber,
        total: order.total,
        sandbox: sandbox,
        onOrder: () {
          if (widget.onOpenDetail != null) {
            widget.onOpenDetail!(order.orderId);
          } else if (widget.onOpenOrders != null) {
            widget.onOpenOrders!();
          } else {
            Navigator.of(context).maybePop();
          }
        },
        onHome: widget.onOpenHome,
        onPaid: () => commerce.loadAccountData(),
      );
    }
    return Scaffold(
      appBar: OngkirinHeader(
        title: 'Checkout',
        subtitle: 'Pilih asal toko, alamat & layanan kurir',
        leadingIcon: Icons.local_shipping_rounded,
        light: true,
        backgroundAsset: 'assets/brand/motifs/brand-bg-header-wave-mint.png',
        onBack: () => Navigator.of(context).pop(),
      ),
      body: SafeArea(
        child: AnimatedBuilder(
          animation: checkout,
          builder: (context, _) => _buildBody(),
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (!service.isSignedIn) {
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              AuthRequiredPanel(
                title: 'Masuk untuk checkout',
                message:
                    'Masuk untuk memilih alamat, melihat ongkir, dan membayar pesanan.',
                onSignIn: widget.onOpenAccount,
              ),
            ],
          ),
        ),
      );
    }
    if (!SupabaseConfig.e3TransactionsEnabled) {
      return _gatedPanel(
        'Checkout belum aktif',
        'Keranjangmu tetap tersimpan aman. Fitur checkout sedang disiapkan sebelum dibuka untuk digunakan.',
      );
    }
    if (_order != null) {
      return _gatedPanel(
        'Pesanan sudah tercatat',
        'Pembayaran belum aktif. Pantau statusnya di Pesanan.',
        actionLabel: 'Buka Pesanan',
        onAction: widget.onOpenOrders,
      );
    }
    if (_loading) return const OngkirinOrderDetailSkeleton();
    if (_loadError != null) {
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              EmptyState(
                title: 'Detail pengiriman belum tersedia',
                message: _loadError!,
                icon: Icons.error_outline_rounded,
                onAction: _loadContext,
                actionLabel: 'Coba lagi',
              ),
            ],
          ),
        ),
      );
    }
    if (_stores.isEmpty) {
      return _gatedPanel(
        'Toko pengirim belum siap',
        'Pengaturan toko pengirim sedang dilengkapi sebelum checkout dapat digunakan.',
      );
    }
    if (_addresses.isEmpty) {
      return _gatedPanel(
        'Alamat pengiriman belum ada',
        'Tambahkan alamat dengan wilayah yang lengkap dari menu Akun.',
        actionLabel: 'Buka Akun dan tambah alamat',
        onAction: widget.onOpenAccount,
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
        final isSplit = constraints.maxWidth >= 900 && textScale < 1.7;
        final formChildren = <Widget>[
          _buildAddressPicker(),
          const SizedBox(height: AppSpacing.md),
          _buildStorePicker(),
          const SizedBox(height: AppSpacing.md),
          _buildCourierSection(),
          const SizedBox(height: AppSpacing.md),
          _buildWeightCard(),
          if (!checkout.canReview) ...[
            const SizedBox(height: AppSpacing.md),
            _buildItemPreview(),
          ],
        ];
        final summaryChildren = <Widget>[
          if (checkout.canReview) _buildReview(),
        ];
        if (!isSplit) {
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.lg,
                  AppSpacing.lg,
                  AppSpacing.xxl,
                ),
                children: [
                  _buildCheckoutProgress(checkout.canReview ? 2 : 1),
                  if (_activeCartCheckoutBlocked) ...[
                    const SizedBox(height: AppSpacing.md),
                    _buildActiveCartCheckoutPanel(),
                  ],
                  const SizedBox(height: AppSpacing.lg),
                  AbsorbPointer(
                    absorbing: _committing,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: formChildren,
                    ),
                  ),
                  if (summaryChildren.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.lg),
                    ...summaryChildren,
                  ],
                ],
              ),
            ),
          );
        }
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1200),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.xxl,
              ),
              children: [
                _buildCheckoutProgress(checkout.canReview ? 2 : 1),
                if (_activeCartCheckoutBlocked) ...[
                  const SizedBox(height: AppSpacing.md),
                  _buildActiveCartCheckoutPanel(),
                ],
                const SizedBox(height: AppSpacing.lg),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 3,
                      child: AbsorbPointer(
                        absorbing: _committing,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: formChildren,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.lg),
                    Expanded(
                      flex: 2,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: summaryChildren.isNotEmpty
                            ? summaryChildren
                            : [
                                _sectionCard(
                                  title: 'Ringkasan total',
                                  icon: Icons.receipt_long_outlined,
                                  child: const Text(
                                    'Pilih layanan kurir untuk melihat ongkir dan total belanja.',
                                    style: TextStyle(
                                      color: AppColors.slate500,
                                      height: 1.4,
                                    ),
                                  ),
                                ),
                              ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  bool _isActiveCartCheckout(String message) {
    return message.toUpperCase().contains('E3_ACTIVE_CART_CHECKOUT');
  }

  Widget _buildActiveCartCheckoutPanel() {
    return ActiveCartCheckoutPanel(
      onOpenOrders: widget.onOpenOrders == null ? null : _openPendingOrders,
    );
  }

  void _openPendingOrders() {
    final callback = widget.onOpenOrders;
    if (callback == null) return;
    Navigator.of(context).pop();
    callback();
  }

  Widget _buildCheckoutProgress(int step) {
    return Semantics(
      header: true,
      liveRegion: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  step == 1 ? 'Pengiriman' : 'Konfirmasi pesanan',
                  style: const TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                    height: 1.2,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(
                '$step / 2',
                semanticsLabel: 'Tahap $step dari 2',
                style: const TextStyle(
                  color: AppColors.teal700,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(child: _progressSegment(active: true)),
              const SizedBox(width: AppSpacing.sm),
              Expanded(child: _progressSegment(active: step == 2)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _progressSegment({required bool active}) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    return AnimatedContainer(
      duration: reduced ? Duration.zero : const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
      height: 6,
      decoration: BoxDecoration(
        gradient: active
            ? const LinearGradient(
                colors: [AppColors.teal700, Color(0xFF14B8A6)],
              )
            : null,
        color: active ? null : Colors.white.withAlpha(190),
        borderRadius: BorderRadius.circular(999),
        border: active ? null : Border.all(color: const Color(0xFFD7EAE3)),
      ),
    );
  }

  Widget _buildAddressPicker() {
    final address = _address!;
    return _shippingChoice(
      title: 'Alamat pengiriman',
      icon: Icons.location_on_outlined,
      selected: address.id,
      options: {
        for (final item in _addresses) item.id: '${item.label} · ${item.city}',
      },
      detail: [
        address.addressLine,
        address.district,
        address.province,
        address.postalCode,
      ].whereType<String>().where((part) => part.trim().isNotEmpty).join(', '),
      onChanged: (id) {
        _address = _addresses.firstWhere((item) => item.id == id);
        _setDraftAndDiscover();
      },
    );
  }

  Widget _buildStorePicker() {
    final store = _store!;
    return _shippingChoice(
      title: 'Asal pengiriman',
      icon: Icons.storefront_outlined,
      selected: store.id,
      options: {for (final item in _stores) item.id: item.name},
      detail: store.locationLabel,
      onChanged: (id) {
        _store = _stores.firstWhere((item) => item.id == id);
        _setDraftAndDiscover();
      },
    );
  }

  Widget _shippingChoice({
    required String title,
    required IconData icon,
    required String selected,
    required Map<String, String> options,
    required String detail,
    required ValueChanged<String> onChanged,
  }) {
    return _sectionCard(
      title: title,
      icon: icon,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (options.length == 1)
            Text(
              options[selected]!,
              style: const TextStyle(fontWeight: FontWeight.w700),
            )
          else
            DropdownButtonFormField<String>(
              initialValue: selected,
              isExpanded: true,
              itemHeight: null,
              decoration: InputDecoration(labelText: title, isDense: true),
              items: [
                for (final item in options.entries)
                  DropdownMenuItem(value: item.key, child: Text(item.value)),
              ],
              onChanged: (id) {
                if (id == null || id == selected || _committing) return;
                setState(() => onChanged(id));
              },
            ),
          if (detail.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              detail,
              style: const TextStyle(color: AppColors.slate500, height: 1.4),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildWeightCard() {
    final quote = checkout.quote;
    return _sectionCard(
      title: 'Berat pengiriman',
      icon: Icons.scale_outlined,
      child: Text(
        quote == null
            ? 'Berat barang dan kemasan muncul setelah kamu memilih layanan kurir.'
            : '${quote.weightGrams} g · produk ${quote.productWeightGrams} g + kemasan ${quote.packingWeightGrams} g',
        style: const TextStyle(color: AppColors.slate500, height: 1.4),
      ),
    );
  }

  Widget _buildItemPreview() {
    return _sectionCard(
      title: 'Isi keranjang',
      icon: Icons.shopping_bag_outlined,
      child: Column(
        children: commerce.cartItems
            .map(
              (item) => Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        item.product?.name ?? 'Produk tidak tersedia',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Text(
                      '× ${item.quantity}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
            )
            .toList(growable: false),
      ),
    );
  }

  Widget _buildCourierSection() {
    if (checkout.state == CheckoutV2State.discoveringServices) {
      return _sectionCard(
        title: 'Layanan kurir',
        icon: Icons.local_shipping_outlined,
        child: const OngkirinShimmer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SkeletonBox(height: 50, radius: 12),
              SizedBox(height: AppSpacing.sm),
              SkeletonBox(height: 44, radius: 12),
              SizedBox(height: AppSpacing.sm),
              FractionallySizedBox(
                widthFactor: 0.58,
                child: SkeletonBox(height: 11, radius: 99),
              ),
            ],
          ),
        ),
      );
    }
    if (checkout.services.isEmpty) {
      final hasError =
          checkout.state == CheckoutV2State.error &&
          checkout.errorMessage != null;
      return _sectionCard(
        title: 'Layanan kurir',
        icon: Icons.local_shipping_outlined,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (hasError)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(AppSpacing.sm + 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF7ED),
                  borderRadius: BorderRadius.circular(AppRadii.input),
                  border: Border.all(color: const Color(0xFFFED7AA)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.warning_amber_rounded,
                      color: Color(0xFFD97706),
                      size: 20,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        checkout.errorMessage!,
                        style: const TextStyle(
                          color: AppColors.navy900,
                          fontSize: 13,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              )
            else
              Text(
                checkout.errorMessage ?? 'Layanan kurir belum dimuat.',
                style: const TextStyle(color: AppColors.slate500, height: 1.4),
              ),
            const SizedBox(height: AppSpacing.sm + 2),
            AnimatedRefreshButton(
              onPressed: checkout.state == CheckoutV2State.quoting
                  ? null
                  : checkout.discoverServices,
              spinning: checkout.state == CheckoutV2State.discoveringServices,
              label: 'Muat layanan',
            ),
          ],
        ),
      );
    }
    final selected = _service;
    final loading = checkout.state == CheckoutV2State.quoting;
    final services = checkout.services;
    final shown = _showAllCouriers ? services : services.take(3);
    return _sectionCard(
      title: 'Layanan kurir',
      icon: Icons.local_shipping_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final item in shown) ...[
            _courierOption(item, selected == item, loading),
            if (selected == item) ...[
              if (loading)
                const LinearProgressIndicator(
                  semanticsLabel: 'Memeriksa tarif pengiriman',
                ),
              if (checkout.errorMessage != null)
                Semantics(
                  liveRegion: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        checkout.errorMessage!,
                        style: const TextStyle(color: AppColors.warning),
                      ),
                      AnimatedRefreshButton(
                        outlined: false,
                        onPressed: () => _selectService(item),
                        spinning: loading,
                        label: 'Coba lagi',
                      ),
                    ],
                  ),
                ),

              if (checkout.quote != null &&
                  item.cost != null &&
                  item.cost != checkout.quote!.shippingCost)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: AppSpacing.sm),
                  child: Text(
                    'Tarif berubah. Periksa ongkir terbaru sebelum mengonfirmasi pesanan.',
                    style: TextStyle(
                      color: AppColors.warning,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
            const SizedBox(height: AppSpacing.xs),
          ],
          if (services.length > 3 && !_showAllCouriers)
            TextButton.icon(
              onPressed: () => setState(() => _showAllCouriers = true),
              icon: const Icon(Icons.expand_more_rounded),
              label: Text('Lihat semua ${services.length} layanan'),
            ),
        ],
      ),
    );
  }

  Widget _courierOption(
    TrustedCourierService item,
    bool selected,
    bool loading,
  ) {
    final eta = (selected ? checkout.quote?.courier.etd ?? item.etd : item.etd)
        ?.trim();
    // Discovery is indicative. Once confirmed, use the quote even if its rate changed.
    final cost = selected
        ? checkout.quote?.shippingCost ?? item.cost
        : item.cost;
    final price = Text(
      cost == null ? 'Tarif belum tersedia' : OngkirinFormatters.idr(cost),
      style: const TextStyle(
        color: AppColors.teal700,
        fontWeight: FontWeight.w800,
      ),
    );
    final radius = BorderRadius.circular(AppRadii.input);
    final reduced = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      selected: selected,
      button: true,
      child: AnimatedContainer(
        duration: reduced ? Duration.zero : const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        decoration: BoxDecoration(
          color: selected ? AppColors.mint : Colors.white,
          borderRadius: radius,
          border: Border.all(
            color: selected ? AppColors.teal700 : const Color(0xFFE2ECE8),
            width: selected ? 1.4 : 1,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: AppColors.teal700.withAlpha(24),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ]
              : const [],
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: radius,
          child: InkWell(
            borderRadius: radius,
            onTap: loading || _committing || selected
                ? null
                : () => _selectService(item),
            child: Padding(
              padding: const EdgeInsets.all(11),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final wide =
                      constraints.maxWidth >=
                      MediaQuery.textScalerOf(context).scale(14) * 20;
                  final etaText = eta == null || eta.isEmpty
                      ? 'Estimasi belum tersedia'
                      : 'Estimasi ${OngkirinFormatters.eta(eta)}';
                  return Row(
                    children: [
                      if (wide) ...[
                        ExcludeSemantics(
                          child: NeutralCourierBadge(
                            courierName: item.name,
                            courierCode: item.code,
                            size: 38,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm + 2),
                      ],
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${item.name} · ${item.service}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              etaText,
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.slate500,
                              ),
                            ),
                            if (!wide) price,
                          ],
                        ),
                      ),
                      if (wide) ...[
                        const SizedBox(width: AppSpacing.sm),
                        Flexible(child: price),
                      ],
                      const SizedBox(width: AppSpacing.sm),
                      Icon(
                        selected
                            ? Icons.radio_button_checked
                            : Icons.radio_button_off,
                        size: 20,
                        color: selected
                            ? AppColors.teal700
                            : AppColors.slate500,
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildReview() {
    final quote = checkout.quote!;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadii.card + 2),
        border: Border.all(color: const Color(0xFFC8E7DC)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Ringkasan pembayaran',
            style: TextStyle(
              color: AppColors.navy900,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          ...quote.items.map(
            (item) => _reviewRow(
              '${item.productName} × ${item.quantity}',
              item.subtotal,
            ),
          ),
          const Divider(height: AppSpacing.xl),
          _reviewRow('Subtotal', quote.subtotal),
          _reviewRow(
            'Ongkir ${quote.courier.name} · ${quote.courier.service}',
            quote.shippingCost,
          ),
          const SizedBox(height: AppSpacing.sm),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm + 2,
            ),
            decoration: BoxDecoration(
              color: AppColors.mint,
              borderRadius: BorderRadius.circular(AppRadii.input),
            ),
            child: _reviewRow('Total', quote.total, emphasized: true),
          ),
          const SizedBox(height: AppSpacing.sm + 2),
          Text(
            'Tarif berlaku sampai pukul ${TimeOfDay.fromDateTime(quote.expiresAt.toLocal()).format(context)}',
            style: const TextStyle(color: AppColors.slate500, fontSize: 12),
          ),
          const SizedBox(height: AppSpacing.lg),
          ConstrainedBox(
            constraints: const BoxConstraints(
              minWidth: double.infinity,
              minHeight: AppSizes.primaryActionMinHeight,
            ),
            child: FilledButton(
              onPressed: _committing ? null : _commit,
              child: _committing
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text(
                      'Konfirmasi dan lanjut pembayaran',
                      textAlign: TextAlign.center,
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _reviewRow(String label, int value, {bool emphasized = false}) {
    final style = TextStyle(
      color: emphasized ? AppColors.teal700 : AppColors.navy900,
      fontWeight: emphasized ? FontWeight.w800 : FontWeight.w600,
      fontSize: emphasized ? 18 : null,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final caption = Text(
            label,
            style: TextStyle(
              color: emphasized ? AppColors.navy900 : AppColors.slate500,
              fontWeight: emphasized ? FontWeight.w800 : FontWeight.w500,
            ),
          );
          final amount = Text(OngkirinFormatters.idr(value), style: style);
          if (constraints.maxWidth <
              MediaQuery.textScalerOf(context).scale(14) * 18) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [caption, amount],
            );
          }
          return Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(child: caption),
              const SizedBox(width: AppSpacing.sm),
              Flexible(child: amount),
            ],
          );
        },
      ),
    );
  }

  Widget _sectionCard({
    required String title,
    required IconData icon,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadii.card + 2),
        border: Border.all(color: const Color(0xFFE2ECE8)),
        boxShadow: [
          BoxShadow(
            color: AppColors.navy900.withAlpha(8),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: AppColors.mint,
                  borderRadius: BorderRadius.circular(10),
                ),
                alignment: Alignment.center,
                child: Icon(icon, color: AppColors.teal700, size: 19),
              ),
              const SizedBox(width: AppSpacing.sm + 2),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: AppColors.navy900,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm + 2),
          child,
        ],
      ),
    );
  }

  Widget _gatedPanel(
    String title,
    String message, {
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: [
            Container(
              padding: const EdgeInsets.all(AppSpacing.lg),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppColors.warningSurface, Color(0xFFFFF8E8)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(AppRadii.card + 2),
                border: Border.all(color: AppColors.amber500.withAlpha(110)),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.amber500.withAlpha(20),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: AppColors.amber500.withAlpha(42),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    alignment: Alignment.center,
                    child: const Icon(
                      Icons.lock_outline_rounded,
                      color: Color(0xFFA16207),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    title,
                    style: const TextStyle(
                      color: Color(0xFF78350F),
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    message,
                    style: const TextStyle(
                      color: Color(0xFF854D0E),
                      height: 1.45,
                    ),
                  ),
                  if (actionLabel != null && onAction != null) ...[
                    const SizedBox(height: AppSpacing.md),
                    OutlinedButton.icon(
                      onPressed: onAction,
                      icon: const Icon(Icons.manage_accounts_outlined),
                      label: Text(actionLabel),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

extension<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
