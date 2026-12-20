import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/formatting/formatters.dart';
import '../../core/widgets/ongkirin_components.dart';
import '../../data/models/order_summary.dart';
import '../../data/services/supabase_rest_service.dart';
import '../commerce/commerce_controller.dart';

class OrdersScreen extends StatefulWidget {
  final CommerceController controller;
  final SupabaseRestService service;
  final VoidCallback onOpenAccount;

  const OrdersScreen({
    super.key,
    required this.controller,
    required this.service,
    required this.onOpenAccount,
  });

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  bool _requested = false;
  StreamSubscription? _sessionSubscription;

  @override
  void initState() {
    super.initState();
    _sessionSubscription = widget.service.sessionChanges.listen((_) {
      if (!mounted) return;
      _requested = false;
      if (widget.service.isSignedIn) {
        _requested = true;
        widget.controller.loadAccountData();
      }
      setState(() {});
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_requested && widget.service.isSignedIn) {
      _requested = true;
      widget.controller.loadAccountData();
    }
  }

  @override
  void dispose() {
    final subscription = _sessionSubscription;
    if (subscription != null) unawaited(subscription.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        return Scaffold(
          appBar: const OngkirinHeader(title: 'Pesanan', light: true),
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
              children: [
                if (!widget.service.isSignedIn)
                  AuthRequiredPanel(
                    title: 'Masuk untuk melihat pesanan',
                    message:
                        'Riwayat pesanan hanya dibaca dari akun yang sedang aktif.',
                    onSignIn: widget.onOpenAccount,
                  )
                else if (widget.controller.isLoading &&
                    widget.controller.orders.isEmpty)
                  const Center(child: CircularProgressIndicator())
                else if (widget.controller.errorMessage != null &&
                    widget.controller.orders.isEmpty)
                  _buildError(widget.controller.errorMessage!)
                else if (widget.controller.orders.isEmpty)
                  const EmptyState(
                    title: 'Belum ada pesanan',
                    message: 'Pesanan yang berhasil dibuat akan tampil di sini.',
                    icon: Icons.receipt_long_outlined,
                  )
                else
                  ...widget.controller.orders.map(_buildOrderCard),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildOrderCard(OrderSummary order) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    order.invoiceNumber,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
                OrderStatusChip(
                  status: order.status,
                  paymentStatus: order.paymentStatus,
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              order.shippingAddress,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Color(0xFF64748B)),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Total',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                Text(
                  OngkirinFormatters.idr(order.total),
                  style: const TextStyle(
                    color: Color(0xFF0F766E),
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

  Widget _buildError(String message) {
    return ErrorState(
      message: message,
      onRetry: () => widget.controller.loadAccountData(),
    );
  }
}

class ErrorState extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const ErrorState({super.key, required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return EmptyState(
      title: 'Pesanan belum dapat dimuat',
      message: message,
      icon: Icons.error_outline_rounded,
      onAction: onRetry,
      actionLabel: 'Coba lagi',
    );
  }
}
