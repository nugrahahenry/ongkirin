import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../core/config/supabase_config.dart';
import '../../core/formatting/formatters.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/ongkirin_components.dart';
import '../../core/widgets/ongkirin_skeleton.dart';
import '../../data/models/checkout_store.dart';
import '../../data/models/checkout_v2.dart';
import '../../data/models/user_address.dart';
import '../../data/services/supabase_rest_service.dart';
import '../commerce/commerce_controller.dart';
import '../payment/payment_controller.dart';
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

  const CheckoutV2Screen({
    super.key,
    required this.service,
    required this.commerceController,
    required this.controller,
    required this.paymentController,
    required this.onOpenAccount,
    this.onOpenOrders,
  });

  @override
  State<CheckoutV2Screen> createState() => _CheckoutV2ScreenState();
}

class _CheckoutV2ScreenState extends State<CheckoutV2Screen>
    with WidgetsBindingObserver {
  List<UserAddress> _addresses = const [];
  List<CheckoutStore> _stores = const [];
  UserAddress? _address;
  CheckoutStore? _store;
  TrustedCourierService? _service;
  bool _loading = true;
  bool _committing = false;
  String? _loadError;
  String? _idempotencyKey;
  String? _orderId;
  bool _activeCartCheckoutBlocked = false;

  SupabaseRestService get service => widget.service;
  CommerceController get commerce => widget.commerceController;
  CheckoutV2Controller get checkout => widget.controller;
  PaymentController get payment => widget.paymentController;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    checkout.addListener(_onChanged);
    payment.addListener(_onChanged);
    _loadContext();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    checkout.removeListener(_onChanged);
    payment.removeListener(_onChanged);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || _orderId == null) return;
    if (payment.orderId != _orderId ||
        !SupabaseConfig.e7PaymentSandboxEnabled) {
      return;
    }
    unawaited(payment.refreshStatus(manual: false));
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
      _loadError = 'Konteks checkout belum dapat dimuat.';
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _onChanged() {
    if (mounted) setState(() {});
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
    _service = null;
    _idempotencyKey = null;
    final draft = _draft();
    checkout.setDraft(draft);
    if (draft.isContextValid) checkout.discoverServices();
  }

  Future<void> _selectService(TrustedCourierService selected) async {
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
    if (quote == null || checkout.canReview == false || _committing) return;
    setState(() => _committing = true);
    try {
      final key = _idempotencyKey ??= _newUuid();
      final result = await service.commitCheckoutV2(
        quoteId: quote.quoteId,
        idempotencyKey: key,
      );
      _orderId = result.orderId;
      await commerce.loadAccountData();
      if (SupabaseConfig.e7PaymentSandboxEnabled) {
        await payment.createPayment(result.orderId);
      }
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
    return Scaffold(
      appBar: OngkirinHeader(
        title: 'Checkout',
        light: true,
        backgroundAsset: 'assets/brand/motifs/brand-bg-header-wave-mint.png',
        onBack: () => Navigator.of(context).pop(),
      ),
      body: SafeArea(
        child: AnimatedBuilder(
          animation: Listenable.merge([checkout, payment]),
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
                    'Alamat, stok, quote, dan pembayaran terikat pada akun.',
                onSignIn: widget.onOpenAccount,
              ),
            ],
          ),
        ),
      );
    }
    if (!SupabaseConfig.e3TransactionsEnabled) {
      return _gatedPanel(
        'Checkout v2 masih dikunci',
        'Build ini tetap memakai cart yang aman. Aktifkan hanya setelah function, store demo, dan bukti remote terverifikasi.',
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
                title: 'Konteks checkout belum siap',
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
        'Store demo belum aktif',
        'Owner perlu mengisi satu store demo dengan lokasi RajaOngkir, alamat, koordinat, dan is_active sebelum checkout dapat dipakai.',
      );
    }
    if (_addresses.isEmpty) {
      return _gatedPanel(
        'Alamat pengiriman belum ada',
        'Tambahkan alamat dengan region RajaOngkir yang terverifikasi dari menu Akun.',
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
          _buildWeightCard(),
          const SizedBox(height: AppSpacing.md),
          _buildItemPreview(),
          const SizedBox(height: AppSpacing.lg),
          _buildCourierSection(),
        ];
        final summaryChildren = <Widget>[
          if (checkout.canReview) _buildReview(),
          if (checkout.canReview && _orderId != null)
            const SizedBox(height: AppSpacing.lg),
          if (_orderId != null) _buildPaymentSection(),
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
                  _buildCheckoutProgress(_orderId == null ? 1 : 2),
                  if (_activeCartCheckoutBlocked) ...[
                    const SizedBox(height: AppSpacing.md),
                    _buildActiveCartCheckoutPanel(),
                  ],
                  const SizedBox(height: AppSpacing.lg),
                  ...formChildren,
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
                _buildCheckoutProgress(_orderId == null ? 1 : 2),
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
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: formChildren,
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
                                    'Pilih layanan kurir terlebih dahulu untuk memuat rincian total terpercaya dari server.',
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
      label: 'Tahap $step dari 2 checkout',
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.lg),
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
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.teal700.withAlpha(24),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: AppColors.teal700.withAlpha(45)),
                  ),
                  child: Text(
                    'Tahap $step dari 2',
                    style: const TextStyle(
                      color: AppColors.teal700,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm + 2),
            Row(
              children: [
                Expanded(child: _progressSegment(active: step >= 1)),
                const SizedBox(width: AppSpacing.sm),
                Expanded(child: _progressSegment(active: step >= 2)),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              step == 1 ? 'Pengiriman' : 'Konfirmasi pesanan',
              style: const TextStyle(
                color: AppColors.navy900,
                fontSize: 23,
                fontWeight: FontWeight.w800,
                letterSpacing: -.4,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              step == 1
                  ? 'Pilih alamat, asal pengiriman, dan layanan kurir.'
                  : 'Periksa ringkasan server sebelum melanjutkan pembayaran.',
              style: const TextStyle(
                color: AppColors.slate500,
                fontSize: 13,
                height: 1.35,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _progressSegment({required bool active}) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: active ? AppColors.teal700 : Colors.white.withAlpha(180),
        borderRadius: BorderRadius.circular(999),
      ),
      child: const SizedBox(height: 5),
    );
  }

  Widget _buildAddressPicker() {
    return _sectionCard(
      title: 'Alamat pengiriman',
      icon: Icons.location_on_outlined,
      child: DropdownButtonFormField<String>(
        initialValue: _address?.id,
        isExpanded: true,
        decoration: const InputDecoration(labelText: 'Pilih alamat'),
        items: _addresses
            .map(
              (address) => DropdownMenuItem<String>(
                value: address.id,
                child: Text(
                  '${address.label} · ${address.city}',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            )
            .toList(growable: false),
        onChanged: (value) {
          final next = _addresses.where((item) => item.id == value).firstOrNull;
          if (next == null) return;
          setState(() => _address = next);
          _setDraftAndDiscover();
        },
      ),
    );
  }

  Widget _buildStorePicker() {
    return _sectionCard(
      title: 'Asal pengiriman',
      icon: Icons.storefront_outlined,
      child: DropdownButtonFormField<String>(
        initialValue: _store?.id,
        isExpanded: true,
        decoration: const InputDecoration(labelText: 'Pilih store demo'),
        items: _stores
            .map(
              (store) => DropdownMenuItem<String>(
                value: store.id,
                child: Text(
                  '${store.name} · ${store.city}',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            )
            .toList(growable: false),
        onChanged: (value) {
          final next = _stores.where((item) => item.id == value).firstOrNull;
          if (next == null) return;
          setState(() => _store = next);
          _setDraftAndDiscover();
        },
      ),
    );
  }

  Widget _buildWeightCard() {
    final quote = checkout.quote;
    return _sectionCard(
      title: 'Berat terpercaya server',
      icon: Icons.scale_outlined,
      child: Text(
        quote == null
            ? 'Berat dihitung dari SKU aktif dan packing store setelah quote.'
            : '${quote.weightGrams} g · produk ${quote.productWeightGrams} g + packing ${quote.packingWeightGrams} g',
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
            OutlinedButton.icon(
              onPressed: checkout.state == CheckoutV2State.quoting
                  ? null
                  : checkout.discoverServices,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Muat layanan'),
            ),
          ],
        ),
      );
    }
    final selectedService = _service;
    return _sectionCard(
      title: 'Layanan kurir',
      icon: Icons.local_shipping_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.mint,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: const Color(0xFFC8E7DC)),
            ),
            child: Text(
              '${checkout.services.length} layanan tersedia',
              style: const TextStyle(
                color: AppColors.teal700,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm + 2),
          DropdownButtonFormField<String>(
            initialValue: selectedService == null
                ? null
                : '${selectedService.code}|${selectedService.service}',
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Pilih layanan'),
            items: checkout.services
                .map(
                  (item) => DropdownMenuItem<String>(
                    value: '${item.code}|${item.service}',
                    child: Text(
                      '${item.name} ${item.service} · ${item.cost == null ? 'Tarif belum tersedia' : OngkirinFormatters.idr(item.cost!)}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                )
                .toList(growable: false),
            onChanged: (value) {
              final next = checkout.services
                  .where((item) => '${item.code}|${item.service}' == value)
                  .firstOrNull;
              if (next != null) _selectService(next);
            },
          ),
          if (selectedService != null) ...[
            const SizedBox(height: AppSpacing.sm + 2),
            Container(
              padding: const EdgeInsets.all(AppSpacing.sm + 2),
              decoration: BoxDecoration(
                color: AppColors.mint,
                borderRadius: BorderRadius.circular(AppRadii.input),
                border: Border.all(color: const Color(0xFFC8E7DC)),
              ),
              child: Row(
                children: [
                  NeutralCourierBadge(
                    courierName: selectedService.name,
                    courierCode: selectedService.code,
                    size: 36,
                  ),
                  const SizedBox(width: AppSpacing.sm + 2),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${selectedService.name} · ${selectedService.service}',
                          style: const TextStyle(
                            color: AppColors.navy900,
                            fontWeight: FontWeight.w700,
                            fontSize: 13.5,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          selectedService.etd?.trim().isNotEmpty == true
                              ? 'ETD ${selectedService.etd}'
                              : 'Estimasi belum tersedia',
                          style: const TextStyle(
                            color: AppColors.slate500,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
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
        boxShadow: [
          BoxShadow(
            color: AppColors.teal700.withAlpha(14),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Review total server',
            style: TextStyle(
              color: AppColors.navy900,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          ...quote.items.map(
            (item) => Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      '${item.productName} × ${item.quantity}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Text(
                    OngkirinFormatters.idr(item.subtotal),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          ),
          const Divider(height: AppSpacing.xl),
          _reviewRow('Subtotal', quote.subtotal),
          _reviewRow('Ongkir ${quote.courier.service}', quote.shippingCost),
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
            'Tarif berlaku sampai ${quote.expiresAt.toLocal()}',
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

  Widget _buildPaymentSection() {
    if (!SupabaseConfig.e7PaymentSandboxEnabled) {
      return _gatedPanel(
        'Pembayaran Sandbox masih dikunci',
        'Order sudah dibuat secara server-authoritative. Aktifkan gate Sandbox setelah secret dan function diverifikasi.',
      );
    }
    final session = payment.session;
    return _sectionCard(
      title: 'Pembayaran Midtrans Sandbox',
      icon: Icons.lock_outline_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            payment.errorMessage ??
                'Status pembayaran selalu dibaca dari backend.',
          ),
          const SizedBox(height: AppSpacing.md),
          if (payment.canLaunch)
            SizedBox(
              width: double.infinity,
              height: AppSizes.primaryActionMinHeight,
              child: FilledButton.icon(
                onPressed: payment.launchSandboxRedirect,
                icon: const Icon(Icons.open_in_new_rounded),
                label: const Text('Buka Midtrans Sandbox'),
              ),
            )
          else if (session != null && session.retryable)
            OutlinedButton.icon(
              onPressed: () => payment.createPayment(_orderId!),
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Coba sesi pembayaran lagi'),
            ),
          if (payment.lastRefresh != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Reconciliation: ${payment.lastRefresh!.result}',
              style: const TextStyle(color: AppColors.slate500, fontSize: 12),
            ),
          ],
          if (payment.lastRefresh?.retryable == true) ...[
            const SizedBox(height: AppSpacing.sm),
            OutlinedButton.icon(
              onPressed: payment.state == PaymentControllerState.creating
                  ? null
                  : () => payment.createPayment(_orderId!),
              icon: const Icon(Icons.replay_rounded),
              label: const Text('Buat ulang sesi pembayaran'),
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          OutlinedButton.icon(
            onPressed: () => payment.refreshStatus(),
            icon: const Icon(Icons.sync_rounded),
            label: const Text('Periksa status pembayaran'),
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
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: emphasized ? AppColors.navy900 : AppColors.slate500,
                fontWeight: emphasized ? FontWeight.w800 : FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Text(OngkirinFormatters.idr(value), style: style),
        ],
      ),
    );
  }

  Widget _sectionCard({
    required String title,
    required IconData icon,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadii.card + 2),
        border: Border.all(color: const Color(0xFFE2ECE8)),
        boxShadow: [
          BoxShadow(
            color: AppColors.navy900.withAlpha(10),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [AppColors.mint, Color(0xFFCCEBE0)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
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
          const SizedBox(height: AppSpacing.md),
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

  String _newUuid() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex = bytes
        .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
        .join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
  }
}

extension<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
