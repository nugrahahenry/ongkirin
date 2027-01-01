import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../../core/formatting/formatters.dart';
import '../../../core/widgets/ongkirin_refresh.dart';
import '../../../core/widgets/ongkirin_skeleton.dart';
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
    this.onFullCounts,
  });

  final AdminReadRepository repository;
  final OrderStatusGroup? group;
  final bool canReadDetail;
  final VoidCallback? onSignOut;

  /// Invoked with exact counts across all groups when the entire unfiltered
  /// order set fits on a single page (`group == null && nextCursor == null`).
  final ValueChanged<Map<OrderStatusGroup?, int>>? onFullCounts;

  @override
  State<AdminLocalOrders> createState() => _AdminLocalOrdersState();
}

class _AdminLocalOrdersState extends State<AdminLocalOrders> {
  final _pages = <String?>[null];
  final _searchController = TextEditingController();
  String _query = '';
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

  String? _lastCountsSignature;

  Future<AdminSnapshot<AdminOrderPage>> _fetch() => widget.repository
      .fetchOrders(group: widget.group, cursor: _pages.last, limit: 10);

  void _reportFullCountsIfComplete(AdminOrderPage page) {
    final callback = widget.onFullCounts;
    if (callback == null || widget.group != null || page.nextCursor != null) {
      return;
    }
    final counts = <OrderStatusGroup?, int>{
      null: page.items.length,
      for (final group in OrderStatusGroup.values) group: 0,
    };
    for (final order in page.items) {
      final group = orderStatusGroup(order.kind);
      counts[group] = (counts[group] ?? 0) + 1;
    }
    final sig = counts.entries
        .map((e) => '${e.key?.name}:${e.value}')
        .join(',');
    if (sig == _lastCountsSignature) return;
    _lastCountsSignature = sig;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) callback(counts);
    });
  }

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
    _searchController.dispose();
    super.dispose();
  }

  List<AdminOrder> _applyQuery(List<AdminOrder> items) {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return items;
    return items
        .where((order) {
          final invoice = order.invoice.toLowerCase();
          final courier = _courier(order).toLowerCase();
          final status = orderStatusLabel(order.kind).toLowerCase();
          return invoice.contains(q) ||
              courier.contains(q) ||
              status.contains(q);
        })
        .toList(growable: false);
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
              return const OngkirinShimmer(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SkeletonBox(height: 24, width: 220, radius: 8),
                    SizedBox(height: 12),
                    SkeletonBox(height: 28, width: 140, radius: 999),
                    SizedBox(height: 20),
                    SkeletonBox(height: 112, radius: 14),
                    SizedBox(height: 12),
                    SkeletonBox(height: 128, radius: 14),
                  ],
                ),
              );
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
        return const Padding(
          padding: EdgeInsets.all(16),
          child: OngkirinShimmer(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SkeletonBox(height: 44, radius: 12),
                SizedBox(height: 14),
                SkeletonBox(height: 68, radius: 12),
                SizedBox(height: 10),
                SkeletonBox(height: 68, radius: 12),
                SizedBox(height: 10),
                SkeletonBox(height: 68, radius: 12),
              ],
            ),
          ),
        );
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
      _reportFullCountsIfComplete(page);
      final visible = _applyQuery(page.items);
      final flaggedCount = page.items.where((o) => o.flagged).length;
      final paidCount = page.items.where((o) => o.payment == 'paid').length;
      final pendingCount = page.items
          .where((o) => o.payment == 'pending')
          .length;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (page.items.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 340),
                        child: TextField(
                          controller: _searchController,
                          onChanged: (value) => setState(() => _query = value),
                          decoration: InputDecoration(
                            isDense: true,
                            hintText: 'Cari invoice, kurir, atau status...',
                            prefixIcon: const Icon(
                              Icons.search_rounded,
                              size: 19,
                              color: AdminTokens.muted,
                            ),
                            suffixIcon: _query.isEmpty
                                ? null
                                : IconButton(
                                    tooltip: 'Hapus pencarian',
                                    icon: const Icon(
                                      Icons.close_rounded,
                                      size: 18,
                                    ),
                                    onPressed: () {
                                      _searchController.clear();
                                      setState(() => _query = '');
                                    },
                                  ),
                            filled: true,
                            fillColor: AdminTokens.surfaceMuted,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(
                                color: AdminTokens.border,
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(
                                color: AdminTokens.border,
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(
                                color: AdminTokens.teal,
                              ),
                            ),
                          ),
                        ),
                      ),
                      _SummaryBadge(
                        label: '${page.items.length} tampil',
                        tone: AdminPillTone.neutral,
                      ),
                      if (paidCount > 0)
                        _SummaryBadge(
                          label: '$paidCount lunas',
                          tone: AdminPillTone.success,
                        ),
                      if (pendingCount > 0)
                        _SummaryBadge(
                          label: '$pendingCount menunggu',
                          tone: AdminPillTone.warning,
                        ),
                      if (flaggedCount > 0)
                        _SummaryBadge(
                          label: '$flaggedCount ditandai',
                          tone: AdminPillTone.danger,
                        ),
                    ],
                  ),
                ],
              ),
            ),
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
            )
          else if (visible.isEmpty)
            AdminStatePanel(
              phase: AdminReadPhase.empty,
              icon: Icons.search_off_rounded,
              title: 'Pesanan tidak ditemukan',
              message: 'Coba ubah kata kunci pencarian atau reset pencarian.',
              actionLabel: 'Hapus pencarian',
              onAction: () {
                _searchController.clear();
                setState(() => _query = '');
              },
            ),
          for (final item in visible) ...[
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
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedRefreshIconButton(
                      tooltip: 'Muat ulang daftar',
                      onPressed: _refresh,
                    ),
                    if (_pages.length > 1) ...[
                      const SizedBox(width: 6),
                      OutlinedButton.icon(
                        onPressed: () => _navigate(null),
                        icon: const Icon(Icons.chevron_left_rounded, size: 18),
                        label: const Text('Sebelumnya'),
                      ),
                    ],
                    if (page.nextCursor != null) ...[
                      const SizedBox(width: 6),
                      OutlinedButton.icon(
                        onPressed: () => _navigate(page.nextCursor),
                        icon: const Icon(Icons.chevron_right_rounded, size: 18),
                        label: const Text('Berikutnya'),
                      ),
                    ],
                  ],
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

class _SummaryBadge extends StatelessWidget {
  const _SummaryBadge({required this.label, required this.tone});
  final String label;
  final AdminPillTone tone;

  @override
  Widget build(BuildContext context) =>
      AdminStatusPill(label: label, tone: tone, compact: true);
}

class _OrderRow extends StatefulWidget {
  const _OrderRow(this.order, {this.onOpen});

  final AdminOrder order;
  final VoidCallback? onOpen;

  @override
  State<_OrderRow> createState() => _OrderRowState();
}

class _OrderRowState extends State<_OrderRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final order = widget.order;
    final onOpen = widget.onOpen;
    final identity = Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: order.flagged ? AdminTokens.dangerBg : AdminTokens.mintSoft,
            borderRadius: BorderRadius.circular(11),
            border: Border.all(
              color: order.flagged
                  ? const Color(0xFFFECACA)
                  : AdminTokens.mintBorder,
            ),
          ),
          alignment: Alignment.center,
          child: Icon(
            order.flagged
                ? Icons.flag_outlined
                : order.payment == 'paid'
                ? Icons.receipt_long_rounded
                : Icons.schedule_rounded,
            size: 19,
            color: order.flagged ? AdminTokens.dangerFg : AdminTokens.tealDark,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(order.invoice, style: AdminTokens.cardTitleStyle),
              const SizedBox(height: 3),
              Text(
                _date(order.createdAt),
                style: AdminTokens.sectionSubtitleStyle,
              ),
            ],
          ),
        ),
      ],
    );
    final state = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _pill(order),
        const SizedBox(height: 4),
        Text(
          order.flagged ? 'Tinjauan pengiriman' : _payment(order),
          style: const TextStyle(
            fontSize: 12.5,
            color: AdminTokens.inkSecondary,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
    final amount = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          OngkirinFormatters.idr(order.total),
          style: const TextStyle(
            color: AdminTokens.tealDark,
            fontWeight: FontWeight.w800,
            fontSize: 14,
          ),
        ),
        const SizedBox(height: 2),
        Text(_courier(order), style: AdminTokens.sectionSubtitleStyle),
      ],
    );
    final action = onOpen == null
        ? const SizedBox.shrink()
        : TextButton.icon(
            onPressed: onOpen,
            icon: const Icon(Icons.open_in_new_rounded, size: 15),
            label: const Text('Lihat detail'),
          );

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 140),
        color: _hovered && onOpen != null
            ? AdminTokens.mintSoft.withAlpha(115)
            : Colors.transparent,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onOpen,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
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
                        if (onOpen != null) ...[
                          const SizedBox(height: 6),
                          action,
                        ],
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
            ),
          ),
        ),
      ),
    );
  }
}

class _OrderDetails extends StatelessWidget {
  const _OrderDetails(this.snapshot, {this.fulfillment});
  final Widget? fulfillment;
  final AdminSnapshot<AdminOrder> snapshot;

  Widget _fact(String label, String value, {bool emphasized = false}) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 16,
          runSpacing: 4,
          children: [
            Text(
              label,
              style: emphasized
                  ? const TextStyle(
                      color: AdminTokens.ink,
                      fontWeight: FontWeight.w800,
                      fontSize: 14.5,
                    )
                  : AdminTokens.sectionSubtitleStyle,
            ),
            Text(
              value,
              style: emphasized
                  ? const TextStyle(
                      color: AdminTokens.tealDark,
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    )
                  : const TextStyle(
                      color: AdminTokens.ink,
                      fontWeight: FontWeight.w600,
                    ),
            ),
          ],
        ),
      );

  Widget _sectionBox({
    required IconData icon,
    required String title,
    required List<Widget> children,
    Color background = AdminTokens.surfaceMuted,
    Color borderColor = AdminTokens.border,
  }) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: borderColor),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(icon, size: 17, color: AdminTokens.tealDark),
            const SizedBox(width: 8),
            Text(
              title,
              style: const TextStyle(
                color: AdminTokens.ink,
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ...children,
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
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: SelectableText(
                row.invoice,
                style: AdminTokens.sectionTitleStyle,
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filledTonal(
              tooltip: 'Salin nomor invoice',
              onPressed: () {
                Clipboard.setData(ClipboardData(text: row.invoice));
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Nomor invoice disalin')),
                );
              },
              icon: const Icon(Icons.copy_rounded, size: 18),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _pill(row),
            Text(_date(row.createdAt), style: AdminTokens.sectionSubtitleStyle),
          ],
        ),
        ?fulfillment,
        const SizedBox(height: 16),
        if (row.kind == OrderStatusKind.review) ...[
          AdminNoticeBanner(
            title: 'Perlu diperiksa',
            message: row.flagged
                ? 'Pengiriman ditandai untuk ditinjau. Periksa bukti sebelum menindaklanjuti.'
                : 'Status atau bukti transaksi belum selaras. Periksa catatan pembayaran.',
            icon: Icons.report_problem_outlined,
          ),
          const SizedBox(height: 14),
        ],
        _sectionBox(
          icon: Icons.payments_outlined,
          title: 'Pembayaran',
          children: [
            _fact('Status pembayaran', _payment(row)),
            _fact('Dibuat', _date(row.createdAt)),
            if (details.expiresAt != null)
              _fact('Batas pembayaran', _date(details.expiresAt!)),
          ],
        ),
        const SizedBox(height: 12),
        _sectionBox(
          icon: Icons.local_shipping_outlined,
          title: 'Pengiriman',
          children: [
            _fact('Layanan', _courier(row)),
            if (details.etd != null)
              _fact('Estimasi pengiriman', OngkirinFormatters.eta(details.etd)),
          ],
        ),
        const SizedBox(height: 12),
        _sectionBox(
          icon: Icons.receipt_long_outlined,
          title: 'Rincian biaya',
          background: Colors.white,
          borderColor: AdminTokens.mintBorder,
          children: [
            _fact('Subtotal', OngkirinFormatters.idr(details.subtotal)),
            _fact('Ongkos kirim', OngkirinFormatters.idr(details.shipping)),
            const Divider(height: 18, color: AdminTokens.border),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: AdminTokens.mintSoft,
                borderRadius: BorderRadius.circular(10),
              ),
              child: _fact(
                'Total',
                OngkirinFormatters.idr(row.total),
                emphasized: true,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Text(
          'Diperbarui ${_date(snapshot.asOf)}. Identitas dan alamat penerima disembunyikan.',
          style: AdminTokens.sectionSubtitleStyle,
        ),
      ],
    );
  }
}
