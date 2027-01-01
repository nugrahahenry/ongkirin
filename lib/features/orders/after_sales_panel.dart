import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/formatting/formatters.dart';
import '../../core/theme/app_colors.dart';
import '../../data/models/after_sales.dart';
import '../../core/widgets/ongkirin_refresh.dart';
import '../../data/repositories/fulfillment_repository.dart';
import 'claim_form.dart';

String caseTime(DateTime value) =>
    DateFormat('dd/MM/yyyy · HH:mm').format(value.toLocal());

class AfterSalesPanel extends StatefulWidget {
  const AfterSalesPanel({
    super.key,
    required this.repository,
    required this.support,
    required this.id,
    required this.invoice,
    required this.received,
    required this.refresh,
    this.pickPhoto,
  });
  final FulfillmentRepository repository;
  final OrderSupport support;
  final String id, invoice;
  final bool received;
  final VoidCallback refresh;
  final PhotoPicker? pickPhoto;
  @override
  State<AfterSalesPanel> createState() => _AfterSalesPanelState();
}

class _AfterSalesPanelState extends State<AfterSalesPanel> {
  bool _busy = false;
  String? _error;

  Future<void> _run(String action, String title) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final repo = widget.repository;
    final id = widget.id;
    final support = widget.support;
    try {
      if (action == 'open') {
        final proof = await showClaimForm(
          context,
          invoice: widget.invoice,
          cancellation: false,
          received: widget.received,
          picker: widget.pickPhoto,
        );
        if (!mounted || proof == null || id != widget.id) return;
        await repo.submitIssue(id, proof);
      } else {
        final proof = repo.operator || action == 'proof'
            ? await repo.proof(id)
            : null;
        if (!mounted || id != widget.id) return;
        final confirm = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            scrollable: true,
            title: Text(title),
            content: SizedBox(
              width: 410,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(widget.invoice),
                  if (proof != null) EvidenceView(proof),
                  if (action != 'proof')
                    Text(switch (action) {
                      'approve_refund' =>
                        'Seluruh tagihan ${OngkirinFormatters.idr(support.total)} langsung masuk ke Saldo Ongkirin pembeli. Stok barang yang telah dikirim tidak berubah. Tindakan ini tidak dapat dibatalkan.',
                      'accept_solution' =>
                        'Komplain akan ditutup tanpa pengembalian dana. Konfirmasi penerimaan tetap terpisah.',
                      _ => caseLabels[action]!,
                    }),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Kembali'),
              ),
              if (action != 'proof')
                FilledButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text('Konfirmasi'),
                ),
            ],
          ),
        );
        if (!mounted || confirm != true || id != widget.id) return;
        await repo.decide(id, action, support.history.length);
      }
      if (mounted) widget.refresh();
    } on FulfillmentFailure catch (error) {
      _error = error.message;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _button(String action, String label, {bool primary = false}) {
    final callback = _busy ? null : () => _run(action, label);
    final child = Text(label, textAlign: TextAlign.center);
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: primary
          ? FilledButton(onPressed: callback, child: child)
          : OutlinedButton(onPressed: callback, child: child),
    );
  }

  @override
  Widget build(BuildContext context) {
    final support = widget.support;
    final staff = widget.repository.operator;
    final last = support.latest;
    final refunded = support.creditedAt != null;
    final proposed = ['check_delivery', 'check_contents'].contains(last);
    final reviewing = complaintReasons.containsKey(last) || last == 'reopen';
    if (last == null && (staff || support.reason != null)) {
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Divider(height: 24),
        if (last == null)
          _button('open', 'Ajukan komplain')
        else ...[
          Text(
            refunded
                ? 'Saldo dikreditkan'
                : last == 'accept_solution'
                ? 'Komplain selesai'
                : last == 'cancel_refund'
                ? 'Riwayat pengembalian'
                : proposed
                ? 'Usulan solusi'
                : 'Komplain dalam tinjauan',
            style: const TextStyle(
              color: AppColors.navy900,
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),
          if (refunded)
            Container(
              margin: const EdgeInsets.symmetric(vertical: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Saldo Ongkirin'),
                  Text(
                    '+ ${OngkirinFormatters.idr(support.total)}',
                    style: const TextStyle(
                      color: AppColors.teal700,
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(caseTime(support.creditedAt!)),
                  const Text(
                    'Hanya untuk belanja di Ongkirin. Tidak dapat dicairkan.',
                  ),
                ],
              ),
            ),
          for (final event in support.history)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(caseLabels[event.action]!),
                  Text(
                    caseTime(event.at),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          if (support.reason != null) _button('proof', 'Lihat bukti'),
          if (staff && reviewing) ...[
            _button('approve_refund', 'Setujui refund penuh', primary: true),
            _button('check_delivery', 'Sarankan cek penerimaan'),
            _button('check_contents', 'Sarankan cek isi paket'),
          ],
          if (!staff && proposed) ...[
            _button('accept_solution', 'Terima solusi', primary: true),
            _button('reopen', 'Masih bermasalah'),
          ],
        ],
        if (_busy) const Text('Menunggu konfirmasi…'),
        if (_error != null)
          Text(_error!, style: const TextStyle(color: AppColors.warning)),
      ],
    );
  }
}

class CaseQueueScreen extends StatefulWidget {
  const CaseQueueScreen(this.repository, {super.key});
  final FulfillmentRepository repository;
  @override
  State<CaseQueueScreen> createState() => _CaseQueueScreenState();
}

class _CaseQueueScreenState extends State<CaseQueueScreen> {
  String _bucket = 'complaints';
  final _pages = <String?>[null];
  late Future<CasePage> _request = widget.repository.cases(_bucket);
  void _load() => setState(() {
    _request = widget.repository.cases(_bucket, after: _pages.last);
  });
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Purnajual'),
      actions: [
        AnimatedRefreshIconButton(
          tooltip: 'Muat ulang',
          onPressed: () {
            _pages
              ..clear()
              ..add(null);
            _load();
          },
        ),
      ],
    ),
    body: SafeArea(
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 780),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final e in const {
                    'complaints': 'Pengajuan',
                    'refunds': 'Riwayat refund',
                    'closed': 'Solusi diterima',
                  }.entries)
                    ChoiceChip(
                      label: Text(e.value),
                      selected: _bucket == e.key,
                      onSelected: (_) {
                        _bucket = e.key;
                        _pages
                          ..clear()
                          ..add(null);
                        _load();
                      },
                    ),
                ],
              ),
              const SizedBox(height: 14),
              FutureBuilder<CasePage>(
                future: _request,
                builder: (_, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const LinearProgressIndicator();
                  }
                  if (snapshot.hasError) {
                    return const Text(
                      'Daftar belum tersedia. Muat ulang atau periksa izin akun.',
                    );
                  }
                  final page = snapshot.requireData;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (page.items.isEmpty)
                        const Text('Belum ada pengajuan di sini.'),
                      for (final row in page.items)
                        Card(
                          child: ListTile(
                            title: Text(caseLabels[row.event.action]!),
                            subtitle: Text(
                              '${row.invoice}\n${caseTime(row.event.at)}',
                            ),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => Navigator.pop(context, row.orderId),
                          ),
                        ),
                      Wrap(
                        spacing: 12,
                        children: [
                          if (_pages.length > 1)
                            TextButton(
                              onPressed: () {
                                _pages.removeLast();
                                _load();
                              },
                              child: const Text('Sebelumnya'),
                            ),
                          if (page.more)
                            TextButton(
                              onPressed: () {
                                _pages.add(page.items.last.orderId);
                                _load();
                              },
                              child: const Text('Berikutnya'),
                            ),
                        ],
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
