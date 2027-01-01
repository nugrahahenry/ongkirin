import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/formatting/formatters.dart';
import '../../../data/models/admin_read.dart';
import '../../../data/models/order_detail.dart';
import '../../../data/repositories/admin_read_repository.dart';
import '../../../data/repositories/fulfillment_repository.dart';
import '../../orders/fulfillment_panel.dart';
import '../../orders/after_sales_panel.dart';
import '../../orders/order_notification_bell.dart';
import 'admin_order_detail_drawer.dart';
import 'admin_preview_state.dart';
import 'admin_preview_widgets.dart';
import 'admin_tokens.dart';

String _date(DateTime time) =>
    DateFormat('dd/MM/yyyy · HH:mm').format(time.toLocal());

String _courier(AdminOrder row) {
  // The isolated cohort has no real courier. Keep its snapshots unchanged.
  if (row.courier == 'Simulasi lokal' && row.service == 'Demo') return '—';
  final parts = [
    row.courier,
    row.service,
  ].whereType<String>().where((s) => s.trim().isNotEmpty);
  return parts.isEmpty ? '—' : parts.join(' · ');
}

String _payment(AdminOrder row) => switch (row.payment) {
  'paid' when row.kind == OrderStatusKind.cancelled =>
    'Lunas · Lihat riwayat pengembalian',
  'pending' when row.kind == OrderStatusKind.cancelled => 'Belum dibayar',
  'paid' => 'Lunas',
  'failed' => 'Percobaan gagal',
  'expired' => 'Kedaluwarsa',
  'pending' => 'Menunggu pembayaran',
  'refunded' => 'Dikembalikan',
  _ => 'Perlu diperiksa',
};

Widget _pill(AdminOrder row) => AdminStatusPill(
  label: orderStatusLabel(row.kind),
  tone: adminOrderTone(orderStatusGroup(row.kind)),
  compact: true,
);

class AdminLocalOrders extends StatefulWidget {
  const AdminLocalOrders({
    super.key,
    required this.repository,
    required this.group,
    required this.canReadDetail,
    this.onSignOut,
  });

  final AdminReadRepository repository;
  final OrderStatusGroup? group;
  final bool canReadDetail;
  final VoidCallback? onSignOut;

  @override
  State<AdminLocalOrders> createState() => _AdminLocalOrdersState();
}

class _AdminLocalOrdersState extends State<AdminLocalOrders> {
  final _pages = <String?>[null];
  late Future<AdminSnapshot<AdminOrderPage>> _result;

  @override
  void initState() {
    super.initState();
    _listener = AppLifecycleListener(
      onResume: () {
        if (FulfillmentRepository.featureEnabled &&
            ModalRoute.of(context)?.isCurrent == true) {
          _refresh();
        }
      },
    );
    _result = _fetch();
  }

  Future<AdminSnapshot<AdminOrderPage>> _fetch() => widget.repository
      .fetchOrders(group: widget.group, cursor: _pages.last, limit: 10);

  late final AppLifecycleListener _listener;

  void _refresh() {
    if (!mounted) return;
    setState(() {
      _result = _fetch();
    });
  }

  @override
  void dispose() {
    _listener.dispose();
    super.dispose();
  }

  void _navigate(String? next) {
    setState(() {
      if (next == null) {
        _pages.removeLast();
      } else {
        _pages.add(next);
      }
      _result = _fetch();
    });
  }

  void _detail(String orderId) {
    // Attach the listener in the same frame as the request, even for a
    // locally expired session which fails before the drawer transition.
    late var result = widget.repository.fetchOrderDetail(orderId);
    final fulfillment = widget.repository.fulfillment;
    showAdminDrawer(
      context: context,
      eyebrow: fulfillment == null ? 'Pesanan · Baca saja' : 'Pesanan',
      title: 'Detail pesanan',
      body: StatefulBuilder(
        builder: (_, updateDrawer) => FutureBuilder<AdminSnapshot<AdminOrder>>(
          future: result,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return _failure(snapshot.error, () => Navigator.pop(context), () {
                Navigator.pop(context);
                widget.onSignOut?.call();
              }, detail: true);
            }
            if (snapshot.connectionState != ConnectionState.done) {
              return const LinearProgressIndicator();
            }
            final row = snapshot.requireData.data;
            return _OrderDetails(
              snapshot.requireData,
              fulfillment:
                  fulfillment != null &&
                      FulfillmentRepository.eligible(row.kind)
                  ? FulfillmentPanel(
                      key: ValueKey(row.id),
                      repository: fulfillment,
                      orderId: row.id,
                      invoice: row.invoice,
                      kind: row.kind,
                      onChanged: () {
                        if (!mounted || !context.mounted) return;
                        updateDrawer(() {
                          result = widget.repository.fetchOrderDetail(row.id);
                        });
                        _refresh();
                      },
                    )
                  : null,
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(
    BuildContext context,
  ) => FutureBuilder<AdminSnapshot<AdminOrderPage>>(
    future: _result,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const LinearProgressIndicator();
      }
      if (snapshot.hasError) {
        return _failure(
          snapshot.error,
          () => setState(() {
            _pages
              ..clear()
              ..add(null);
            _result = _fetch();
          }),
          widget.onSignOut,
        );
      }
      final page = snapshot.requireData.data;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.canReadDetail && widget.repository.fulfillment != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Aktivitas pengiriman',
                      style: AdminTokens.cardTitleStyle,
                    ),
                  ),
                  OrderNotificationBell(
                    repository: widget.repository.fulfillment!,
                    onOrder: _detail,
                  ),
                ],
              ),
            ),
          if (widget.canReadDetail && widget.repository.fulfillment != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: OutlinedButton.icon(
                onPressed: () async {
                  final id = await Navigator.of(context).push<String>(
                    MaterialPageRoute(
                      builder: (_) =>
                          CaseQueueScreen(widget.repository.fulfillment!),
                    ),
                  );
                  if (mounted && id != null) _detail(id);
                },
                icon: const Icon(Icons.support_agent),
                label: const Text('Komplain dan refund'),
              ),
            ),
          if (page.items.isEmpty)
            const AdminStatePanel(
              phase: AdminReadPhase.empty,
              title: 'Belum ada pesanan pada tab ini',
              message: 'Tidak ada pesanan yang cocok dengan filter.',
            ),
          for (final item in page.items) ...[
            const Divider(color: AdminTokens.border, height: 1),
            _OrderRow(
              item,
              onOpen: widget.canReadDetail ? () => _detail(item.id) : null,
            ),
          ],
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Wrap(
              spacing: 12,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              alignment: WrapAlignment.spaceBetween,
              children: [
                Text(
                  'Halaman ${_pages.length} · ${_date(snapshot.requireData.asOf)}',
                  style: AdminTokens.sectionSubtitleStyle,
                ),
                if (_pages.length > 1)
                  OutlinedButton(
                    onPressed: () => _navigate(null),
                    child: const Text('Sebelumnya'),
                  ),
                if (page.nextCursor != null)
                  OutlinedButton(
                    onPressed: () => _navigate(page.nextCursor),
                    child: const Text('Berikutnya'),
                  ),
              ],
            ),
          ),
        ],
      );
    },
  );
}

Widget _failure(
  Object? failure,
  VoidCallback retry,
  VoidCallback? signOut, {
  bool detail = false,
}) {
  final expired = failure == AdminReadFailure.authRequired;
  final denied = failure == AdminReadFailure.forbidden;
  return AdminStatePanel(
    phase: expired || denied ? AdminReadPhase.denied : AdminReadPhase.error,
    title: expired
        ? 'Sesi Admin berakhir'
        : denied
        ? 'Akses pesanan ditolak'
        : failure == AdminReadFailure.notFound
        ? 'Pesanan tidak tersedia'
        : 'Pesanan belum dapat dimuat',
    message: denied ? 'Periksa izin operator.' : '',
    actionLabel: expired
        ? 'Kembali masuk'
        : detail
        ? 'Tutup'
        : 'Muat ulang daftar',
    onAction: expired ? signOut : retry,
  );
}

class _OrderRow extends StatelessWidget {
  const _OrderRow(this.order, {this.onOpen});

  final AdminOrder order;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final identity = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(order.invoice, style: AdminTokens.cardTitleStyle),
        const SizedBox(height: 4),
        Text(_date(order.createdAt), style: AdminTokens.sectionSubtitleStyle),
      ],
    );
    final state = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _pill(order),
        const SizedBox(height: 4),
        Text(order.flagged ? 'Tinjauan pengiriman' : _payment(order)),
      ],
    );
    final amount = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          OngkirinFormatters.idr(order.total),
          style: AdminTokens.cardTitleStyle,
        ),
        Text(_courier(order), style: AdminTokens.sectionSubtitleStyle),
      ],
    );
    final action = onOpen == null
        ? const SizedBox.shrink()
        : TextButton(onPressed: onOpen, child: const Text('Lihat detail'));
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth < 820 ||
              MediaQuery.textScalerOf(context).scale(14) > 17) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                identity,
                const SizedBox(height: 12),
                state,
                const SizedBox(height: 12),
                amount,
                action,
              ],
            );
          }
          return Row(
            children: [
              Expanded(flex: 4, child: identity),
              const SizedBox(width: 14),
              Expanded(flex: 3, child: state),
              const SizedBox(width: 14),
              Expanded(flex: 2, child: amount),
              action,
            ],
          );
        },
      ),
    );
  }
}

class _OrderDetails extends StatelessWidget {
  const _OrderDetails(this.snapshot, {this.fulfillment});
  final Widget? fulfillment;
  final AdminSnapshot<AdminOrder> snapshot;

  Widget _fact(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 9),
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      spacing: 16,
      runSpacing: 4,
      children: [
        Text(label, style: AdminTokens.sectionSubtitleStyle),
        Text(value),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final row = snapshot.data;
    final details = row.details!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(row.invoice, style: AdminTokens.sectionTitleStyle),
        const SizedBox(height: 10),
        Align(alignment: Alignment.centerLeft, child: _pill(row)),
        ?fulfillment,
        const SizedBox(height: 16),
        if (row.kind == OrderStatusKind.review)
          AdminNoticeBanner(
            title: 'Perlu diperiksa',
            message: row.flagged
                ? 'Pengiriman ditandai untuk ditinjau. Periksa bukti sebelum menindaklanjuti.'
                : 'Status atau bukti transaksi belum selaras. Periksa catatan pembayaran.',
            icon: Icons.report_problem_outlined,
          ),
        _fact('Dibuat', _date(row.createdAt)),
        _fact('Catatan pembayaran', _payment(row)),
        if (details.expiresAt != null)
          _fact('Batas pembayaran', _date(details.expiresAt!)),
        _fact('Layanan', _courier(row)),
        if (details.etd != null)
          _fact('Estimasi pengiriman', OngkirinFormatters.eta(details.etd)),
        const Divider(),
        _fact('Subtotal', OngkirinFormatters.idr(details.subtotal)),
        _fact('Ongkos kirim', OngkirinFormatters.idr(details.shipping)),
        _fact('Total', OngkirinFormatters.idr(row.total)),
        const Divider(),
        Text(
          'Diperbarui ${_date(snapshot.asOf)}. Identitas dan alamat penerima disembunyikan.',
          style: AdminTokens.sectionSubtitleStyle,
        ),
      ],
    );
  }
}
