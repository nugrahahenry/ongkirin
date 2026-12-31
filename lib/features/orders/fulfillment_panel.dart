import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_colors.dart';
import '../../data/models/order_detail.dart';
import '../../data/repositories/fulfillment_repository.dart';

class FulfillmentPanel extends StatefulWidget {
  const FulfillmentPanel({
    super.key,
    required this.repository,
    required this.orderId,
    required this.invoice,
    required this.kind,
    required this.onChanged,
  });

  final FulfillmentRepository repository;
  final String orderId;
  final String invoice;
  final OrderStatusKind kind;
  final VoidCallback onChanged;

  @override
  State<FulfillmentPanel> createState() => _FulfillmentPanelState();
}

class _FulfillmentPanelState extends State<FulfillmentPanel> {
  late final AppLifecycleListener _listener;
  Fulfillment? _data;
  FulfillmentFailure? _error;
  bool _busy = false;
  bool _confirming = false;

  @override
  void initState() {
    super.initState();
    _listener = AppLifecycleListener(onResume: _refresh);
    _refresh();
  }

  @override
  void dispose() {
    _listener.dispose();
    super.dispose();
  }

  void _refresh() => _request(write: false);

  Future<void> _request({required bool write}) async {
    if (_busy || _confirming || !mounted) return;
    final repository = widget.repository;
    final order = widget.orderId;
    final dispatch = repository.operator;
    try {
      if (write) {
        _confirming = true;
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            scrollable: true,
            title: Text(
              dispatch
                  ? 'Paket sudah diserahkan ke kurir?'
                  : 'Pesanan sudah diterima?',
            ),
            content: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.invoice,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                Text(
                  dispatch
                      ? 'Pastikan paket sudah dibawa kurir. Pembeli akan melihat status Dikirim.'
                      : 'Pastikan semua barang sudah kamu terima dan sesuai. Konfirmasi ini langsung menyelesaikan pesanan.',
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Kembali'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(
                  dispatch ? 'Ya, sudah dikirim' : 'Ya, selesaikan pesanan',
                ),
              ),
            ],
          ),
        );
        if (confirmed != true || !mounted || order != widget.orderId) return;
      }
      setState(() => _busy = true);
      final result = write
          ? await repository.confirm(order)
          : await repository.read(order);
      if (!mounted || order != widget.orderId) return;
      _error = null;
      _data = result;
      if (write) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(
            content: Text(
              result.kind == OrderStatusKind.completed
                  ? 'Pesanan selesai. Penerimaan sudah tercatat.'
                  : 'Pesanan ditandai Dikirim.',
            ),
          ),
        );
      }
      if (result.kind != widget.kind) widget.onChanged();
    } on FulfillmentFailure catch (failure) {
      if (!mounted || order != widget.orderId) return;
      _data = null;
      _error = failure;
    } finally {
      _confirming = false;
      if (mounted && _busy) setState(() => _busy = false);
    }
  }

  String _stamp(DateTime time) =>
      DateFormat('dd/MM/yyyy · HH:mm').format(time.toLocal());

  @override
  Widget build(BuildContext context) {
    final row = _data;
    if (_error == FulfillmentFailure.outsideScope) {
      return const SizedBox.shrink();
    }
    if (row == null && _busy) return const LinearProgressIndicator();
    final dispatch = widget.repository.operator;
    final sent = row?.shippedAt;
    final received = row?.receivedAt;
    final canAct =
        row != null &&
        (dispatch ? sent == null : sent != null && received == null);
    final title = _error != null
        ? 'Periksa pengiriman'
        : received != null
        ? 'Pesanan diterima'
        : sent != null
        ? 'Paket dalam perjalanan'
        : 'Persiapan pengiriman';
    final hint =
        _error?.message ??
        (received != null
            ? 'Penerimaan dikonfirmasi pada ${_stamp(received)}.'
            : sent != null
            ? dispatch
                  ? 'Menunggu konfirmasi penerimaan dari pembeli.'
                  : 'Konfirmasi setelah paket sampai dan isinya sesuai.'
            : dispatch
            ? 'Tandai setelah paket diserahkan kepada kurir.'
            : 'Toko sedang menyiapkan pesananmu.');
    return Container(
      margin: const EdgeInsets.only(top: 14),
      padding: const EdgeInsets.fromLTRB(16, 8, 12, 16),
      decoration: BoxDecoration(
        color: _error == null ? AppColors.mint : AppColors.warningSurface,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                received != null
                    ? Icons.task_alt_rounded
                    : Icons.local_shipping_outlined,
                color: AppColors.teal700,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AppColors.navy900,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Perbarui pengiriman',
                onPressed: _busy ? null : _refresh,
                icon: const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
          if (sent != null)
            Text(
              'Dikirim pada ${_stamp(sent)}.',
              style: const TextStyle(color: AppColors.navy900),
            ),
          Text(
            hint,
            style: TextStyle(
              color: _error == null ? AppColors.navy900 : AppColors.warning,
            ),
          ),
          if (canAct) ...[
            const SizedBox(height: 14),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.teal700,
                foregroundColor: Colors.white,
                minimumSize: const Size(0, 46),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
              ),
              onPressed: _busy ? null : () => _request(write: true),
              child: Text(
                dispatch ? 'Tandai dikirim' : 'Konfirmasi penerimaan',
                textAlign: TextAlign.center,
              ),
            ),
          ],
          if (_busy) const LinearProgressIndicator(),
        ],
      ),
    );
  }
}
