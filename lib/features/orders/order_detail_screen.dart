import 'package:flutter/material.dart';

import '../../core/config/supabase_config.dart';
import '../../core/formatting/formatters.dart';
import '../../core/invoice/invoice_document.dart';
import '../../core/invoice/invoice_download.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/ongkirin_components.dart';
import '../../data/models/order_detail.dart';
import '../commerce/commerce_controller.dart';
import '../payment/payment_controller.dart';
import '../payment/payment_screen.dart';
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

  @override
  State<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends State<OrderDetailScreen> {
  @override
  void initState() {
    super.initState();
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
            light: true,
            onBack: () => Navigator.of(context).pop(),
          ),
          body: SafeArea(child: _buildBody()),
        );
      },
    );
  }

  Widget _buildBody() {
    if (widget.controller.isLoadingDetail && widget.controller.detail == null) {
      return const Center(child: CircularProgressIndicator());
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
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.xxl,
        ),
        children: [
          _buildHeader(detail),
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
    );
  }

  Widget _buildHeader(OrderDetail detail) {
    final kind = detail.statusKind;
    final label = orderStatusLabel(kind);
    final color = kind == OrderStatusKind.review
        ? AppColors.warning
        : AppColors.teal700;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    detail.invoiceNumber,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Icon(Icons.circle, size: 10, color: color),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(color: color, fontWeight: FontWeight.w700),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              detail.fulfillmentReview
                  ? 'Pesanan sedang ditinjau. Status pembayaran tetap mengikuti verifikasi backend.'
                  : 'Status pembayaran dan fulfillment ditampilkan dari snapshot order.',
              style: const TextStyle(color: AppColors.slate500, height: 1.4),
            ),
            const SizedBox(height: AppSpacing.md),
            OutlinedButton.icon(
              onPressed: () => _downloadInvoice(detail),
              icon: const Icon(Icons.download_outlined),
              label: const Text('Download nota'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLines(OrderDetail detail) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Item pesanan',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: AppSpacing.sm),
        Card(
          child: Column(
            children: detail.lines.isEmpty
                ? [
                    const ListTile(
                      leading: Icon(Icons.help_outline_rounded),
                      title: Text('Detail item belum tersedia'),
                      subtitle: Text(
                        'Snapshot item historis tidak dapat direkonstruksi dari katalog saat ini.',
                      ),
                    ),
                  ]
                : detail.lines.map((line) {
                    return ListTile(
                      leading: const CircleAvatar(
                        backgroundColor: AppColors.mint,
                        child: Icon(
                          Icons.inventory_2_outlined,
                          color: AppColors.teal700,
                        ),
                      ),
                      title: Text(line.productName),
                      subtitle: Text(
                        '${line.quantity} × ${OngkirinFormatters.idr(line.unitPrice)}'
                        '${line.sku == null ? '' : ' · SKU ${line.sku}'}',
                      ),
                      trailing: Text(
                        OngkirinFormatters.idr(line.subtotal),
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                    );
                  }).toList(),
          ),
        ),
      ],
    );
  }

  Widget _buildTotals(OrderDetail detail) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          children: [
            _totalRow('Subtotal', detail.subtotal),
            const SizedBox(height: AppSpacing.sm),
            _totalRow('Ongkos kirim', detail.shippingCost),
            const Divider(height: AppSpacing.xl),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Total',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
                Text(
                  OngkirinFormatters.idr(detail.total),
                  style: const TextStyle(
                    color: AppColors.teal700,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _totalRow(String label, int value) {
    return Row(
      children: [
        Expanded(child: Text(label)),
        Text(OngkirinFormatters.idr(value)),
      ],
    );
  }

  Widget _buildShipping(OrderDetail detail) {
    final courier = [
      detail.courierName,
      detail.courierService,
    ].whereType<String>().where((value) => value.trim().isNotEmpty).join(' · ');
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Pengiriman',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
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
              Text(
                courier,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ],
            if (detail.courierEtd != null) ...[
              const SizedBox(height: 4),
              Text(
                'ETD ${detail.courierEtd}',
                style: const TextStyle(color: AppColors.slate500),
              ),
            ],
            if (detail.weightGrams != null) ...[
              const SizedBox(height: AppSpacing.md),
              Text(
                'Berat snapshot ${OngkirinFormatters.grams(detail.weightGrams)}',
                style: const TextStyle(color: AppColors.slate500),
              ),
            ],
          ],
        ),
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
          content: Text(error.message ?? 'Download nota tersedia di Web/Chrome.'),
        ),
      );
    }
  }

  Widget _buildPaymentAction(OrderDetail detail) {
    return PrimaryAction(
      label: 'Lanjutkan pembayaran Sandbox',
      icon: Icons.payment_rounded,
      onPressed: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => PaymentScreen(
            orderId: detail.id,
            controller: widget.paymentController,
            total: detail.total,
          ),
        ),
      ),
      disabledReason:
          'Pembayaran hanya memakai endpoint Sandbox terverifikasi.',
    );
  }
}
