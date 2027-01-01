import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../data/repositories/fulfillment_repository.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/ongkirin_components.dart';

/// Honest Notifications screen modeled on `ui-notifications.png`.
/// Displays no fabricated orders, discounts, or unread counts until an
/// owner-bound backend notification feed is enabled.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key, this.repository});
  final FulfillmentRepository? repository;

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  int _tab = 0; // 0 = Semua, 1 = Belum dibaca

  final _items = <OrderNotice>[];
  bool _loading = false;
  bool _more = false;
  bool _failed = false;
  int _generation = 0;
  OrderNotice? _opening;
  late final AppLifecycleListener _listener;

  @override
  void initState() {
    super.initState();
    _listener = AppLifecycleListener(
      onResume: () {
        if (!_loading && _opening == null) _load();
      },
    );
    _load();
  }

  @override
  void dispose() {
    _listener.dispose();
    super.dispose();
  }

  Future<void> _load({bool append = false}) async {
    final repository = widget.repository;
    if (repository == null || _opening != null) return;
    final generation = ++_generation;
    setState(() {
      _loading = true;
      _failed = false;
      if (!append) {
        _items.clear();
        _more = false;
      }
    });
    try {
      final result = await repository.inbox(
        unread: _tab == 1,
        after: append ? _items.last : null,
      );
      if (!mounted || generation != _generation) return;
      _items.addAll(result.items);
      _more = result.hasMore;
    } on FulfillmentFailure {
      if (!mounted || generation != _generation) return;
      _failed = true;
      _items.clear();
    } finally {
      if (mounted && generation == _generation) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _open(OrderNotice item) async {
    if (_opening != null || _loading) return;
    setState(() => _opening = item);
    try {
      await widget.repository!.markRead(item);
      if (mounted && ModalRoute.of(context)?.isCurrent == true) {
        Navigator.pop(context, item.orderId);
      }
    } on FulfillmentFailure {
      if (mounted) {
        setState(() {
          _opening = null;
          _items.clear();
          _failed = true;
        });
      }
    }
  }

  Widget _notice(OrderNotice item) {
    final (title, icon) = switch (item.kind) {
      OrderEvent.processing => (
        'Pembayaran terverifikasi · Diproses',
        Icons.inventory_2_outlined,
      ),
      OrderEvent.shipped => ('Pesanan dikirim', Icons.local_shipping_outlined),
      OrderEvent.requested => (
        'Pembatalan diajukan',
        Icons.pending_actions_outlined,
      ),
      OrderEvent.declined => ('Pembatalan ditolak', Icons.undo_rounded),
      OrderEvent.support => ('Perkembangan komplain', Icons.support_agent),
      OrderEvent.cancelled => ('Pesanan dibatalkan', Icons.cancel_outlined),
      OrderEvent.waybill => (
        'Nomor resi ditambahkan',
        Icons.receipt_long_outlined,
      ),
      OrderEvent.completed => (
        'Pesanan diterima · Selesai',
        Icons.task_alt_rounded,
      ),
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: item.unread ? AppColors.mint : Colors.white,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: _opening == null && !_loading ? () => _open(item) : null,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(icon, color: AppColors.teal700),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        title,
                        style: TextStyle(
                          color: AppColors.navy900,
                          fontWeight: item.unread
                              ? FontWeight.w800
                              : FontWeight.w600,
                        ),
                      ),
                    ),
                    if (_opening == item)
                      const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    else
                      const Icon(
                        Icons.chevron_right_rounded,
                        color: AppColors.teal700,
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  item.invoice,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.navy900,
                  ),
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 10,
                  children: [
                    Text(
                      DateFormat(
                        'dd/MM/yyyy · HH:mm',
                      ).format(item.at.toLocal()),
                      style: const TextStyle(fontSize: 12),
                    ),
                    if (item.unread)
                      const Text(
                        'Belum dibaca',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppColors.teal700,
                          fontSize: 12,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: OngkirinHeader(
        title: 'Notifikasi',
        subtitle: 'Pembaruan pesanan & informasi akun',
        leadingIcon: Icons.notifications_rounded,
        leadingIconColor: const Color(0xFF0284C7),
        actions: [
          if (widget.repository != null)
            HeaderPillAction(
              icon: Icons.refresh_rounded,
              tooltip: 'Perbarui notifikasi',
              spinning: _loading,
              onPressed: () {
                if (!_loading) _load();
              },
            ),
        ],
        light: true,
        backgroundAsset: 'assets/brand/motifs/brand-bg-header-wave-mint.png',
        onBack: () => Navigator.of(context).pop(),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.xxl,
              ),
              children: [
                _buildHero(),
                const SizedBox(height: AppSpacing.md),
                _buildSegmentedTabs(),
                const SizedBox(height: AppSpacing.lg),
                if (_failed) ...[
                  const Text(
                    'Notifikasi belum dapat dimuat. Periksa sesi atau coba lagi.',
                  ),
                  OutlinedButton(
                    onPressed: _load,
                    child: const Text('Coba lagi'),
                  ),
                ] else ...[
                  if (_items.isEmpty && !_loading) _buildHonestEmptyCard(),
                  for (final item in _items) _notice(item),
                  if (_loading)
                    const LinearProgressIndicator()
                  else if (_more)
                    OutlinedButton(
                      onPressed: () => _load(append: true),
                      child: const Text('Lihat lebih banyak'),
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHero() {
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
        image: const DecorationImage(
          image: AssetImage(
            'assets/brand/motifs/brand-bg-header-wave-mint.png',
          ),
          fit: BoxFit.cover,
          alignment: Alignment.topRight,
          opacity: .24,
        ),
      ),
      child: Row(
        children: [
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Notifikasi',
                  style: TextStyle(
                    color: AppColors.navy900,
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -.4,
                  ),
                ),
                SizedBox(height: AppSpacing.xs),
                Text(
                  'Pusat informasi transaksi dan aktivitas akun Ongkirin.',
                  style: TextStyle(
                    color: AppColors.slate500,
                    height: 1.4,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              color: const Color(0xFFFFF3DC),
              shape: BoxShape.circle,
              border: Border.all(color: const Color(0xFFFCE2B6), width: 1.5),
            ),
            alignment: Alignment.center,
            child: const Icon(
              Icons.notifications_active_rounded,
              color: Color(0xFFD97706),
              size: 30,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSegmentedTabs() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: const Color(0xFFDDEAE5)),
      ),
      child: Row(
        children: [
          Expanded(child: _segmentPill(0, 'Semua')),
          Expanded(child: _segmentPill(1, 'Belum dibaca')),
        ],
      ),
    );
  }

  Widget _segmentPill(int index, String label) {
    final selected = _tab == index;
    return Material(
      color: selected ? AppColors.teal700 : Colors.transparent,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: () {
          if (_opening != null || _tab == index) return;
          setState(() => _tab = index);
          _load();
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: selected ? Colors.white : AppColors.navy900,
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHonestEmptyCard() {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final subtitle = _tab == 1
        ? 'Tidak ada notifikasi yang belum dibaca saat ini.'
        : widget.repository != null
        ? 'Pembaruan status pesanan akan muncul di sini.'
        : 'Belum ada pembaruan baru untuk akunmu. Informasi pesanan dan aktivitas akun akan muncul di sini saat fitur aktif.';
    final card = Container(
      key: ValueKey('notif-empty-$_tab'),
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadii.card + 2),
        border: Border.all(color: const Color(0xFFE2ECE8)),
        boxShadow: [
          BoxShadow(
            color: AppColors.navy900.withAlpha(8),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            width: 68,
            height: 68,
            decoration: const BoxDecoration(
              color: AppColors.mint,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: const Icon(
              Icons.notifications_none_rounded,
              size: 34,
              color: AppColors.teal700,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          const Text(
            'Belum ada notifikasi',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.navy900,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.slate500, height: 1.45),
          ),
          const SizedBox(height: AppSpacing.md),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: AppColors.slate50,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: AppColors.slate200),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.lock_outline_rounded,
                  size: 14,
                  color: AppColors.slate500,
                ),
                SizedBox(width: 5),
                Flexible(
                  child: Text(
                    'Segera hadir',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.slate500,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    if (reduced) return card;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 220),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      child: card,
    );
  }
}
