import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_colors.dart';
import '../../data/models/order_detail.dart';
import '../../data/repositories/fulfillment_repository.dart';

extension on CancellationAction {
  ({String title, String message, String confirm, String result})
  get copy => switch (this) {
    CancellationAction.request => (
      title: 'Ajukan pembatalan?',
      message:
          'Pengiriman ditahan selama Admin meninjau pengajuanmu. Dana belum dikembalikan. Kamu hanya bisa mengajukan satu kali.',
      confirm: 'Ya, ajukan',
      result: 'Pengajuan terkirim. Menunggu keputusan Admin.',
    ),
    CancellationAction.release => (
      title: 'Batalkan pesanan?',
      message:
          'Pembayaran belum dimulai. Stok yang ditahan akan dilepas dan pesanan tidak bisa dibayar lagi. Keranjang tidak berubah.',
      confirm: 'Ya, batalkan',
      result: 'Pesanan dibatalkan. Stok yang ditahan sudah dilepas.',
    ),
    CancellationAction.approve => (
      title: 'Setujui pembatalan?',
      message:
          'Pastikan paket belum diserahkan ke kurir. Stok akan dikembalikan. Dana tidak otomatis kembali. Tindak lanjuti pengembalian dana secara terpisah.',
      confirm: 'Ya, setujui',
      result: 'Pesanan dibatalkan. Pengembalian dana perlu ditindaklanjuti.',
    ),
    CancellationAction.decline => (
      title: 'Tolak pembatalan?',
      message:
          'Pesanan tetap diproses dan bisa dikirim. Stok tidak berubah. Pembeli tidak bisa mengajukan ulang.',
      confirm: 'Ya, tolak',
      result: 'Pengajuan ditolak. Pengiriman bisa dilanjutkan.',
    ),
  };
}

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

  Future<void> _request({
    required bool write,
    CancellationAction? action,
  }) async {
    if (_busy || _confirming || !mounted) return;
    final repository = widget.repository;
    final order = widget.orderId;
    final dispatch = repository.operator;
    final adding = dispatch && _data?.shippedAt != null;
    String? awb;
    final form = GlobalKey<FormState>();
    try {
      if (action != null) {
        _confirming = true;
        final copy = action.copy;
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            scrollable: true,
            title: Text(copy.title),
            content: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.invoice,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                Text(copy.message),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Kembali'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(copy.confirm),
              ),
            ],
          ),
        );
        if (confirmed != true || !mounted || order != widget.orderId) return;
      } else if (write) {
        _confirming = true;
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            scrollable: true,
            title: Text(
              adding
                  ? 'Tambahkan resi?'
                  : dispatch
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
                  adding
                      ? 'Resi akan terlihat di detail pesanan pembeli.'
                      : dispatch
                      ? 'Pastikan paket sudah dibawa kurir. Pembeli akan melihat status Dikirim.'
                      : 'Pastikan semua barang sudah kamu terima dan sesuai. Konfirmasi ini langsung menyelesaikan pesanan.',
                ),
                if (dispatch) ...[
                  const SizedBox(height: 16),
                  Form(
                    key: form,
                    child: TextFormField(
                      textCapitalization: TextCapitalization.characters,
                      autocorrect: false,
                      enableSuggestions: false,
                      maxLength: 40,
                      decoration: InputDecoration(
                        labelText: adding
                            ? 'Nomor resi'
                            : 'Nomor resi (opsional)',
                        helperText:
                            'Masukkan resi dari kurir. Periksa sebelum menyimpan karena resi tidak dapat diganti.',
                        helperMaxLines: 8,
                        errorMaxLines: 6,
                        border: const OutlineInputBorder(),
                      ),
                      onChanged: (value) {
                        final number = value.trim().toUpperCase();
                        awb = number.isEmpty ? null : number;
                      },
                      validator: (_) {
                        if (awb == null && !adding) return null;
                        if (awb == null ||
                            !FulfillmentRepository.validAwb(awb!)) {
                          return 'Gunakan 4–40 huruf atau angka. Tanda hubung hanya boleh di tengah.';
                        }
                        return null;
                      },
                    ),
                  ),
                ],
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Kembali'),
              ),
              FilledButton(
                onPressed: () {
                  if (!dispatch || form.currentState!.validate()) {
                    Navigator.pop(context, true);
                  }
                },
                child: Text(
                  adding
                      ? 'Simpan resi'
                      : dispatch
                      ? 'Ya, sudah dikirim'
                      : 'Ya, selesaikan pesanan',
                ),
              ),
            ],
          ),
        );
        if (confirmed != true || !mounted || order != widget.orderId) return;
      }
      setState(() => _busy = true);
      final result = action != null
          ? await repository.cancel(order, action)
          : write
          ? adding
                ? await repository.addWaybill(order, awb!)
                : await repository.confirm(order, awb: awb)
          : await repository.read(order);
      if (!mounted || order != widget.orderId) return;
      _error = null;
      _data = result;
      if (write) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(
            content: Text(
              action != null
                  ? action.copy.result
                  : adding
                  ? 'Nomor resi tersimpan.'
                  : result.kind == OrderStatusKind.completed
                  ? 'Pesanan selesai. Penerimaan sudah tercatat.'
                  : 'Pesanan ditandai Dikirim.',
            ),
          ),
        );
      }
      if (result.kind != widget.kind || action != null) widget.onChanged();
    } on FulfillmentFailure catch (failure) {
      if (!mounted || order != widget.orderId) return;
      _data = null;
      _error = failure;
    } finally {
      _confirming = false;
      if (mounted && _busy) setState(() => _busy = false);
    }
  }

  Widget _cancelButton(
    CancellationAction action,
    String label, {
    bool primary = false,
  }) {
    final tap = _busy ? null : () => _request(write: true, action: action);
    final child = Text(label, textAlign: TextAlign.center);
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: primary
          ? FilledButton(onPressed: tap, child: child)
          : OutlinedButton(
              style: OutlinedButton.styleFrom(foregroundColor: AppColors.error),
              onPressed: tap,
              child: child,
            ),
    );
  }

  Widget _step(String label, DateTime time) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(top: 2),
          child: Icon(
            Icons.check_circle_rounded,
            size: 17,
            color: AppColors.teal700,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  color: AppColors.navy900,
                ),
              ),
              Text(
                _stamp(time),
                style: const TextStyle(fontSize: 12, color: AppColors.navy900),
              ),
            ],
          ),
        ),
      ],
    ),
  );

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
    final state = row?.cancellation;
    final awaiting = state == CancellationState.requested;
    final restored = state == CancellationState.restocked;
    final warning = _error != null || awaiting || restored;
    final addWaybill =
        dispatch && sent != null && received == null && row?.awb == null;
    final canAct =
        row != null &&
        !awaiting &&
        (row.kind == OrderStatusKind.paid ||
            row.kind == OrderStatusKind.shipped) &&
        (dispatch
            ? sent == null || addWaybill
            : sent != null && received == null);
    final shippingTitle = _error != null
        ? 'Periksa pengiriman'
        : received != null
        ? 'Pesanan diterima'
        : sent != null
        ? 'Paket dalam perjalanan'
        : 'Persiapan pengiriman';
    final shippingHint =
        _error?.message ??
        (received != null
            ? 'Penerimaan sudah dikonfirmasi oleh pembeli.'
            : sent != null
            ? dispatch
                  ? 'Menunggu konfirmasi penerimaan dari pembeli.'
                  : 'Konfirmasi setelah paket sampai dan isinya sesuai.'
            : dispatch
            ? 'Tandai setelah paket diserahkan kepada kurir.'
            : 'Toko sedang menyiapkan pesananmu.');
    final (title, hint, icon) = switch (state) {
      CancellationState.requested => (
        'Pembatalan diajukan',
        dispatch
            ? 'Pengiriman ditahan. Periksa paket sebelum mengambil keputusan.'
            : 'Pengiriman ditahan sampai Admin memutuskan pengajuanmu. Dana belum dikembalikan.',
        Icons.pending_actions_outlined,
      ),
      CancellationState.restocked => (
        'Pesanan dibatalkan',
        dispatch
            ? 'Stok sudah kembali. Tindak lanjuti pengembalian dana. Pembayaran tetap tercatat lunas.'
            : 'Pembatalan disetujui. Pengembalian dana belum terkonfirmasi.',
        Icons.assignment_return_outlined,
      ),
      CancellationState.released => (
        'Pesanan dibatalkan',
        'Pembayaran belum dimulai. Stok yang ditahan sudah dilepas.',
        Icons.cancel_outlined,
      ),
      CancellationState.available => (
        'Belum dibayar',
        'Pesanan dapat dibatalkan sebelum sesi pembayaran dimulai.',
        Icons.schedule,
      ),
      CancellationState.protected => (
        'Menunggu kepastian pembayaran',
        'Sesi pembayaran sudah dimulai atau belum bisa dipastikan. Pembatalan dikunci agar stok tetap tersedia sampai status pembayaran terverifikasi.',
        Icons.lock_outline,
      ),
      _ => (
        shippingTitle,
        shippingHint,
        received != null
            ? Icons.task_alt_rounded
            : Icons.local_shipping_outlined,
      ),
    };
    return Container(
      margin: const EdgeInsets.only(top: 14),
      padding: const EdgeInsets.fromLTRB(16, 8, 12, 16),
      decoration: BoxDecoration(
        color: warning ? AppColors.warningSurface : AppColors.mint,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                icon,
                color: warning ? AppColors.warning : AppColors.teal700,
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
          if (row != null) ...[
            if (sent != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Nomor resi',
                      style: TextStyle(fontSize: 12, color: AppColors.slate500),
                    ),
                    if (row.awb != null)
                      SelectableText(
                        row.awb!,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          letterSpacing: .6,
                        ),
                      )
                    else
                      Text(
                        received != null ? 'Tidak dicatat' : 'Belum tersedia',
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
            _step('Pesanan dibuat', row.createdAt),
            if (row.paidAt != null)
              _step('Pembayaran terverifikasi · Diproses', row.paidAt!),
            if (row.requestedAt != null)
              _step('Pembatalan diajukan', row.requestedAt!),
            if (row.decidedAt != null)
              _step(
                state == CancellationState.declined
                    ? 'Pembatalan ditolak'
                    : restored
                    ? 'Pembatalan disetujui'
                    : 'Pesanan dibatalkan',
                row.decidedAt!,
              ),
            if (sent != null) _step('Dikirim', sent),
            if (row.awbAddedAt != null)
              _step('Resi ditambahkan', row.awbAddedAt!),
            if (received != null) _step('Diterima · Selesai', received),
          ],
          Text(
            hint,
            style: TextStyle(
              color: warning ? AppColors.warning : AppColors.navy900,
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
                addWaybill
                    ? 'Tambahkan resi'
                    : dispatch
                    ? 'Tandai dikirim'
                    : 'Konfirmasi penerimaan',
                textAlign: TextAlign.center,
              ),
            ),
          ],
          if (state == CancellationState.available)
            _cancelButton(CancellationAction.release, 'Batalkan pesanan'),
          if (!dispatch && row?.kind == OrderStatusKind.paid && state == null)
            _cancelButton(CancellationAction.request, 'Ajukan pembatalan'),
          if (dispatch && awaiting) ...[
            _cancelButton(
              CancellationAction.approve,
              'Setujui pembatalan',
              primary: true,
            ),
            _cancelButton(CancellationAction.decline, 'Tolak pembatalan'),
          ],
          if (_busy) const LinearProgressIndicator(),
        ],
      ),
    );
  }
}
