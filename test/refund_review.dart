// Interactive, loopback-only companion to refund_browser.dart.
// Run via node tool/refund-e2e.mjs --interactive.
import 'package:flutter/material.dart';
import 'package:ongkirin/core/theme/app_theme.dart';
import 'package:ongkirin/data/models/order_detail.dart';
import 'package:ongkirin/features/orders/after_sales_panel.dart';
import 'package:ongkirin/features/orders/fulfillment_panel.dart';
import 'package:ongkirin/features/payment/store_balance.dart';
import 'refund_transport.dart';

void main() {
  if (Uri.base.host != '127.0.0.1' ||
      Uri.base.scheme != 'http' ||
      refundPort != 0) {
    throw StateError('Use the local refund runner');
  }
  runApp(
    MaterialApp(
      title: 'Ongkirin • Refund',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: const _Review(),
    ),
  );
}

class _Review extends StatefulWidget {
  const _Review();
  @override
  State<_Review> createState() => _ReviewState();
}

class _ReviewState extends State<_Review> {
  final _close = <VoidCallback>[];
  late final buyer = refundRepo('buyer', _close.add);
  late final staff = refundRepo('staff', _close.add);
  late final first = refundRequest('first');
  bool busy = false;
  int buyerRevision = 0;
  @override
  void dispose() {
    for (final close in _close) {
      close();
    }
    super.dispose();
  }

  Widget panel(Map<String, dynamic> order, {bool admin = false}) =>
      SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 660),
            child: FulfillmentPanel(
              key: ValueKey(buyerRevision),
              repository: admin ? staff : buyer,
              orderId: order['order_id'],
              invoice: order['invoice_number'],
              kind: OrderStatusKind.shipped,
              onChanged: () {},
            ),
          ),
        ),
      );
  Future<T?> open<T>(Widget child) =>
      Navigator.of(context).push<T>(MaterialPageRoute(builder: (_) => child));
  Future<void> act(String action) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      if (action == 'Admin') {
        final selected = await open<String>(CaseQueueScreen(staff));
        if (!mounted || selected == null) return;
        final order = await first;
        if (selected != order['order_id']) throw StateError('Unknown order');
        if (mounted) {
          await open<void>(
            Scaffold(
              appBar: AppBar(title: const Text('Admin • Detail komplain')),
              body: panel(order, admin: true),
            ),
          );
          // Both actors share a tab here, so AppLifecycleListener never resumes.
          buyerRevision++;
        }
      } else if (action == 'Saldo') {
        await open<void>(BalanceScreen(buyer));
      } else if (action == 'Belanja lagi') {
        final next = await refundRequest('next');
        if (!mounted) return;
        void back() => Navigator.of(context).pop();
        await open<void>(
          BalanceCheckout(
            repository: buyer,
            id: next['order_id'],
            invoice: next['invoice_number'],
            total: next['total'],
            onOrder: back,
            onHome: back,
            onPaid: () {},
            sandbox: const Scaffold(
              body: Center(child: Text('Penyedia eksternal dinonaktifkan')),
            ),
          ),
        );
      } else {
        await refundRequest('verify');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Audit lulus. Pesanan kedua Diproses. Saldo Rp1.000.',
              ),
            ),
          );
        }
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Periksa langkah sebelumnya dan coba lagi.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Ongkirin • Uji refund lokal')),
    body: Column(
      children: [
        Wrap(
          spacing: 8,
          children: [
            for (final name in [
              'Admin',
              'Saldo',
              'Belanja lagi',
              'Audit akhir',
            ])
              OutlinedButton(
                onPressed: busy ? null : () => act(name),
                child: Text(name),
              ),
          ],
        ),
        Expanded(
          child: FutureBuilder(
            future: first,
            builder: (_, snapshot) {
              if (snapshot.hasError) {
                return const Center(child: Text('Sesi lokal tidak tersedia.'));
              }
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              return panel(snapshot.requireData);
            },
          ),
        ),
      ],
    ),
  );
}
