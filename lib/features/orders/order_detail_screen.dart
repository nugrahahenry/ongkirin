import 'package:flutter/material.dart';

import '../../core/config/supabase_config.dart';
import '../../core/formatting/formatters.dart';
import '../../core/invoice/invoice_document.dart';
import '../../core/invoice/invoice_download.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/asset_artwork.dart';
import '../../core/widgets/ongkirin_components.dart';
import '../../core/widgets/ongkirin_skeleton.dart';
import '../../data/models/order_detail.dart';
import '../../data/repositories/fulfillment_repository.dart';
import 'fulfillment_panel.dart';
import '../commerce/commerce_controller.dart';
import '../payment/payment_controller.dart';
import '../payment/payment_screen.dart';
import '../payment/store_balance.dart';
import '../tools/tools_availability_panel.dart';
import 'orders_controller.dart';

class OrderDetailScreen extends StatefulWidget {
  final String orderId;
  final OrdersController controller;
  final PaymentController paymentController;
  final CommerceController commerceController;

  const OrderDetailScreen({
    super.key,
    required this.orderId,
    required this.controller,
    required this.paymentController,
    required this.commerceController,
  });

  // Keep the shell under the receipt, never a stale checkout or a paid Snap session.
  static void openAfterPayment(
    NavigatorState navigator, {
    required String orderId,
    required OrdersController orders,
    required PaymentController payment,
    required CommerceController commerce,
  }) {
    navigator.pushAndRemoveUntil(
      MaterialPageRoute<void>(
        builder: (_) => OrderDetailScreen(
          orderId: orderId,
          controller: orders,
          paymentController: payment,
          commerceController: commerce,
        ),
      ),
      (route) => route.isFirst,
    );
  }

  @override
  State<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends State<OrderDetailScreen> {
  FulfillmentRepository? _fulfillment;

  @override
  void initState() {
    super.initState();
    final service = widget.commerceController.service;
    if (SupabaseConfig.orderOperations &&
        FulfillmentRepository.featureEnabled) {
      _fulfillment = FulfillmentRepository(
        client: service.client,
        origin: SupabaseConfig.projectUrl,
        readSession: () => mounted ? service.session : null,
        operator: false,
      );
    }
    widget.controller.loadDetail(widget.orderId);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        return Scaffold(
          appBar: OngkirinHeader(
            title: 'Detail Pesanan',
            subtitle: 'Rincian item, invoice & status kirim',
            leadingIcon: Icons.receipt_long_rounded,
            leadingIconColor: const Color(0xFFD97706),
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
    if (widget.controller.isLoadingDetail && widget.controller.detail == null) {
      return const OngkirinOrderDetailSkeleton();
    }
    final detail = widget.controller.detail;
    if (detail == null) {
      return ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          EmptyState(
            title: 'Pesanan tidak tersedia',
            message:
                widget.controller.detailErrorMessage ??
                'Pesanan ini tidak dapat diakses dari akun aktif.',
            icon: Icons.receipt_long_outlined,
            onAction: () => widget.controller.loadDetail(widget.orderId),
            actionLabel: 'Coba lagi',
          ),
        ],
      );
    }
    return RefreshIndicator(
      onRefresh: () => widget.controller.loadDetail(widget.orderId),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
          final twoColumn = constraints.maxWidth >= 800 && textScale <= 1.25;
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 960),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.lg,
                  AppSpacing.lg,
                  AppSpacing.xxl,
                ),
                children: twoColumn
                    ? [
                        _buildHeader(detail),
                        if (_fulfillment != null &&
                            FulfillmentRepository.eligible(detail.statusKind))
                          _buildFulfillment(detail),
                        const SizedBox(height: AppSpacing.lg),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              flex: 3,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  _buildLines(detail),
                                  const SizedBox(height: AppSpacing.lg),
                                  _buildShipping(detail),
                                ],
                              ),
                            ),
                            const SizedBox(width: AppSpacing.lg),
                            Expanded(
                              flex: 2,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  _buildTotals(detail),
                                  if (_showPaymentAction(detail)) ...[
                                    const SizedBox(height: AppSpacing.md),
                                    _buildPaymentAction(detail),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      ]
                    : [
                        _buildHeader(detail),
                        if (_fulfillment != null &&
                            FulfillmentRepository.eligible(detail.statusKind))
                          _buildFulfillment(detail),
                        const SizedBox(height: AppSpacing.lg),
                        _buildLines(detail),
                        const SizedBox(height: AppSpacing.lg),
                        _buildTotals(detail),
                        const SizedBox(height: AppSpacing.lg),
                        _buildShipping(detail),
                        if (_showPaymentAction(detail)) ...[
                          const SizedBox(height: AppSpacing.lg),
                          _buildPaymentAction(detail),
                        ],
                      ],
              ),
            ),
          );
        },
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
            color: AppColors.navy900.withAlpha(10),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _buildFulfillment(OrderDetail detail) => FulfillmentPanel(
    key: ValueKey(detail.id),
    repository: _fulfillment!,
    orderId: detail.id,
    invoice: detail.invoiceNumber,
    kind: detail.statusKind,
    onChanged: () {
      if (!mounted) return;
      widget.controller.loadDetail(detail.id);
      widget.controller.load(refresh: true);
    },
  );

  Widget _buildHeader(OrderDetail detail) {
    final kind = detail.statusKind;
    final label = orderStatusLabel(kind);
    final color = kind == OrderStatusKind.review
        ? AppColors.warning
        : AppColors.teal700;
    final stateAsset = detail.fulfillmentReview
        ? null
        : switch (kind) {
            OrderStatusKind.pending =>
              'assets/states/state-payment-pending-512.webp',
            OrderStatusKind.paid =>
              'assets/states/state-payment-success-512.webp',
            _ => null,
          };
    final stateSemantic = kind == OrderStatusKind.pending
        ? 'Ilustrasi menunggu pembayaran'
        : 'Ilustrasi pembayaran berhasil terverifikasi';
    return Container(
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
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
          final showArt =
              stateAsset != null && constraints.maxWidth >= 300 && scale < 1.5;
          final info = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.xs,
                children: [
                  Text(
                    detail.invoiceNumber,
                    style: const TextStyle(
                      color: AppColors.navy900,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -.2,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: color.withAlpha(22),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: color.withAlpha(60)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.circle, size: 7, color: color),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            label,
                            style: TextStyle(
                              color: color,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                detail.fulfillmentReview
                    ? 'Pesanan sedang ditinjau. Status pembayaran mengikuti hasil verifikasi.'
                    : 'Status pembayaran dan pengiriman ditampilkan sesuai catatan pesanan terakhir.',
                style: const TextStyle(color: AppColors.slate500, height: 1.4),
              ),
              const SizedBox(height: AppSpacing.md),
              OutlinedButton.icon(
                onPressed: () => _downloadInvoice(detail),
                icon: const Icon(Icons.download_outlined),
                label: const Text('Download nota'),
              ),
            ],
          );
          if (!showArt) return info;
          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(child: info),
              const SizedBox(width: AppSpacing.sm),
              SizedBox(
                width: 88,
                height: 88,
                child: AssetArtwork(
                  key: ValueKey('order-status-artwork-${kind.name}'),
                  assetPath: stateAsset,
                  semanticLabel: stateSemantic,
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

  Widget _buildLines(OrderDetail detail) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Item pesanan',
          style: TextStyle(
            color: AppColors.navy900,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Container(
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
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: detail.lines.isEmpty
                ? [
                    const ListTile(
                      leading: Icon(Icons.help_outline_rounded),
                      title: Text('Detail item belum tersedia'),
                      subtitle: Text(
                        'Rincian produk saat pembelian tidak tersedia.',
                      ),
                    ),
                  ]
                : detail.lines.map((line) {
                    return ListTile(
                      leading: Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: AppColors.mint,
                          borderRadius: BorderRadius.circular(11),
                        ),
                        alignment: Alignment.center,
                        child: const Icon(
                          Icons.inventory_2_outlined,
                          color: AppColors.teal700,
                          size: 20,
                        ),
                      ),
                      title: Text(
                        line.productName,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        '${line.quantity} × ${OngkirinFormatters.idr(line.unitPrice)}'
                        '${line.sku == null ? '' : ' · SKU ${line.sku}'}',
                      ),
                      trailing: Text(
                        OngkirinFormatters.idr(line.subtotal),
                        style: const TextStyle(
                          color: AppColors.navy900,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    );
                  }).toList(),
          ),
        ),
      ],
    );
  }

  Widget _buildTotals(OrderDetail detail) {
    return _panel(
      Column(
        children: [
          _totalRow('Subtotal', detail.subtotal),
          const SizedBox(height: AppSpacing.sm),
          _totalRow('Ongkos kirim', detail.shippingCost),
          const Divider(height: AppSpacing.xl),
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 12,
              runSpacing: 4,
              children: [
                const Text(
                  'Total',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
                Text(
                  OngkirinFormatters.idr(detail.total),
                  style: const TextStyle(
                    color: AppColors.teal700,
                    fontSize: 18.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _totalRow(String label, int value) {
    return SizedBox(
      width: double.infinity,
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        spacing: 12,
        runSpacing: 4,
        children: [Text(label), Text(OngkirinFormatters.idr(value))],
      ),
    );
  }

  Widget _buildShipping(OrderDetail detail) {
    final courier = [
      detail.courierName,
      detail.courierService,
    ].whereType<String>().where((value) => value.trim().isNotEmpty).join(' · ');
    return _panel(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Pengiriman',
            style: TextStyle(
              color: AppColors.navy900,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            detail.recipientName,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            detail.recipientPhone,
            style: const TextStyle(color: AppColors.slate500),
          ),
          const SizedBox(height: 4),
          Text(
            detail.shippingAddress,
            style: const TextStyle(color: AppColors.slate500, height: 1.4),
          ),
          if (courier.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                NeutralCourierBadge(
                  courierName: detail.courierName ?? courier,
                  size: 36,
                ),
                const SizedBox(width: AppSpacing.sm + 2),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        courier,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      if (detail.courierEtd != null)
                        Text(
                          'ETD ${OngkirinFormatters.eta(detail.courierEtd)}',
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
          ] else if (detail.courierEtd != null) ...[
            const SizedBox(height: 4),
            Text(
              'ETD ${OngkirinFormatters.eta(detail.courierEtd)}',
              style: const TextStyle(color: AppColors.slate500),
            ),
          ],
          if (detail.weightGrams != null) ...[
            const SizedBox(height: AppSpacing.md),
            Text(
              'Berat pengiriman ${OngkirinFormatters.grams(detail.weightGrams)}',
              style: const TextStyle(color: AppColors.slate500),
            ),
          ],
        ],
      ),
    );
  }

  bool _showPaymentAction(OrderDetail detail) {
    return SupabaseConfig.e7PaymentSandboxEnabled &&
        (detail.statusKind == OrderStatusKind.pending ||
            detail.statusKind == OrderStatusKind.attemptFailed);
  }

  Future<void> _downloadInvoice(OrderDetail detail) async {
    try {
      await downloadInvoice(
        fileName: InvoiceDocument.fileName(detail),
        htmlDocument: InvoiceDocument.html(detail),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nota berhasil disiapkan untuk diunduh.')),
      );
    } on UnsupportedError catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error.message ?? 'Download nota tersedia di Web/Chrome.',
          ),
        ),
      );
    }
  }

  Widget _buildPaymentAction(OrderDetail detail) {
    return PrimaryAction(
      label: _fulfillment == null
          ? 'Lanjutkan pembayaran Sandbox'
          : 'Lanjutkan pembayaran',
      icon: Icons.payment_rounded,
      onPressed: () async {
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (ctx) {
              final sandbox = PaymentScreen(
                orderId: detail.id,
                invoiceNumber: detail.invoiceNumber,
                controller: widget.paymentController,
                total: detail.total,
              );
              if (_fulfillment == null ||
                  detail.statusKind != OrderStatusKind.pending) {
                return sandbox;
              }
              return BalanceCheckout(
                repository: _fulfillment!,
                id: detail.id,
                invoice: detail.invoiceNumber,
                total: detail.total,
                sandbox: sandbox,
                onOrder: () => Navigator.pop(ctx),
                onPaid: () => widget.commerceController.loadAccountData(),
              );
            },
          ),
        );
        if (mounted &&
            (_fulfillment != null ||
                widget.paymentController.orderId == detail.id)) {
          widget.controller.load(refresh: true);
          await widget.controller.loadDetail(detail.id);
        }
      },
      disabledReason: 'Metode pembayaran belum tersedia.',
    );
  }
}
