import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/formatting/formatters.dart';
import '../../core/theme/app_colors.dart';
import '../../data/models/after_sales.dart';
import '../../data/models/order_detail.dart';
import '../../core/widgets/ongkirin_refresh.dart';
import '../../data/repositories/fulfillment_repository.dart';
import 'payment_success_screen.dart';

class BalanceCard extends StatelessWidget {
  const BalanceCard(this.amount, {super.key});
  final int amount;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(20),
      color: AppColors.teal700,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Row(
          children: [
            Icon(Icons.account_balance_wallet_outlined, color: Colors.white),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'Saldo Ongkirin',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          OngkirinFormatters.idr(amount),
          style: const TextStyle(
            color: Colors.white,
            fontSize: 28,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 10),
        const Text(
          'Hanya untuk belanja di Ongkirin. Saldo tidak bisa dicairkan atau dipindahkan.',
          style: TextStyle(color: Colors.white),
        ),
      ],
    ),
  );
}

class BalanceScreen extends StatefulWidget {
  const BalanceScreen(this.repository, {super.key});
  final FulfillmentRepository repository;

  @override
  State<BalanceScreen> createState() => _BalanceScreenState();
}

class _BalanceScreenState extends State<BalanceScreen> {
  late Future<StoreBalance> _data = widget.repository.balance();
  bool _refunds = false;
  void _refresh() => setState(() {
    _data = widget.repository.balance();
  });

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Saldo Ongkirin'),
      actions: [
        AnimatedRefreshIconButton(
          tooltip: 'Perbarui saldo',
          onPressed: _refresh,
        ),
      ],
    ),
    body: SafeArea(
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: FutureBuilder<StoreBalance>(
            future: _data,
            builder: (_, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const LinearProgressIndicator();
              }
              if (snapshot.hasError) {
                return Center(
                  child: TextButton(
                    onPressed: _refresh,
                    child: const Text('Saldo belum tersedia. Coba lagi'),
                  ),
                );
              }
              final wallet = snapshot.requireData;
              final items = wallet.entries.where((e) => !_refunds || e.credit);
              return ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  BalanceCard(wallet.balance),
                  const SizedBox(height: 22),
                  Text(
                    'Riwayat saldo',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const Text('Menampilkan hingga 50 aktivitas terbaru.'),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    children: [
                      ChoiceChip(
                        label: const Text('Semua'),
                        selected: !_refunds,
                        onSelected: (_) => setState(() => _refunds = false),
                      ),
                      ChoiceChip(
                        label: const Text('Refund'),
                        selected: _refunds,
                        onSelected: (_) => setState(() => _refunds = true),
                      ),
                    ],
                  ),
                  if (items.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 18),
                      child: Text('Belum ada aktivitas.'),
                    ),
                  for (final entry in items)
                    Padding(
                      padding: const EdgeInsets.only(top: 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            entry.credit
                                ? 'Pengembalian dana'
                                : 'Pembayaran pesanan',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          Text(
                            '${entry.credit ? '+' : '−'} ${OngkirinFormatters.idr(entry.amount)}',
                            style: TextStyle(
                              color: entry.credit
                                  ? AppColors.teal700
                                  : AppColors.navy900,
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          SelectableText(entry.invoice),
                          Text(
                            DateFormat(
                              'dd MMM yyyy · HH:mm',
                            ).format(entry.at.toLocal()),
                          ),
                          const Divider(),
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    ),
  );
}

/// The Snap widget creates a provider session in initState. Mount it only
/// after we know there is no balance to spend, or by explicit choice.
class BalanceCheckout extends StatefulWidget {
  const BalanceCheckout({
    super.key,
    required this.repository,
    required this.id,
    required this.invoice,
    required this.total,
    required this.sandbox,
    required this.onOrder,
    required this.onPaid,
    this.onHome,
  });
  final FulfillmentRepository repository;
  final String id, invoice;
  final int total;
  final Widget sandbox;
  final VoidCallback onOrder, onPaid;
  final VoidCallback? onHome;
  @override
  State<BalanceCheckout> createState() => _BalanceCheckoutState();
}

class _BalanceCheckoutState extends State<BalanceCheckout> {
  late Future<int?> _amount = _check();
  bool _busy = false, _paid = false, _snap = false, _uncertain = false;

  Future<int?> _check() async {
    final row = await widget.repository.read(widget.id);
    if (row.kind != OrderStatusKind.pending) throw FulfillmentFailure.conflict;
    if (row.cancellation == CancellationState.protected) return null;
    if (row.cancellation != CancellationState.available) {
      throw FulfillmentFailure.conflict;
    }
    return (await widget.repository.balance()).balance;
  }

  Future<void> _pay() async {
    if (_busy || _paid || _snap || _uncertain) return;
    setState(() => _busy = true);
    try {
      await widget.repository.payBalance(widget.id, widget.total);
      if (!mounted) return;
      setState(() => _paid = true);
      widget.onPaid();
    } on FulfillmentFailure {
      if (mounted) setState(() => _uncertain = true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_paid) {
      return PaymentSuccessScreen(
        total: widget.total,
        invoiceNumber: widget.invoice,
        storeCredit: true,
        onBackToOrder: widget.onOrder,
        onBackToHome:
            widget.onHome ??
            () => Navigator.of(context).popUntil((r) => r.isFirst),
      );
    }
    if (_snap) return widget.sandbox;
    return FutureBuilder<int?>(
      future: _amount,
      builder: (_, result) {
        if (result.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (!result.hasError && (result.data == null || result.data == 0)) {
          return widget.sandbox;
        }
        final enough = (result.data ?? 0) >= widget.total && widget.total > 0;
        return PopScope(
          canPop: !_busy,
          child: Scaffold(
            appBar: AppBar(title: const Text('Pembayaran')),
            body: SafeArea(
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: ListView(
                    padding: const EdgeInsets.all(18),
                    children: [
                      Text(widget.invoice),
                      Text(
                        OngkirinFormatters.idr(widget.total),
                        style: Theme.of(context).textTheme.headlineMedium,
                      ),
                      const SizedBox(height: 16),
                      if (_uncertain || result.hasError) ...[
                        const Text(
                          'Status pembayaran belum bisa dipastikan. Periksa detail pesanan sebelum membayar lagi.',
                        ),
                        FilledButton(
                          onPressed: widget.onOrder,
                          child: const Text('Periksa pesanan'),
                        ),
                        if (!_uncertain)
                          TextButton(
                            onPressed: () => setState(() {
                              _amount = _check();
                            }),
                            child: const Text('Periksa ulang'),
                          ),
                      ] else ...[
                        BalanceCard(result.requireData!),
                        const SizedBox(height: 14),
                        if (enough) ...[
                          Text(
                            'Sisa saldo setelah dibayar ${OngkirinFormatters.idr(result.data! - widget.total)}',
                          ),
                          FilledButton(
                            onPressed: _busy ? null : _pay,
                            child: Text(
                              'Bayar ${OngkirinFormatters.idr(widget.total)} dengan saldo',
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ] else
                          const Text(
                            'Saldo belum cukup untuk seluruh tagihan. Pembayaran tidak dapat digabung.',
                          ),
                        OutlinedButton(
                          onPressed: _busy
                              ? null
                              : () => setState(() => _snap = true),
                          child: const Text('Gunakan Midtrans Sandbox'),
                        ),
                        const Text(
                          'Setelah sesi Midtrans dimulai, metode pembayaran tidak dapat diganti ke saldo.',
                        ),
                        if (_busy) const LinearProgressIndicator(),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
