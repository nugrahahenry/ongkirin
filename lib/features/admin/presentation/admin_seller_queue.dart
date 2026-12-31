import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../data/repositories/seller_repository.dart';

class AdminSellerQueue extends StatefulWidget {
  const AdminSellerQueue({super.key, required this.repository});
  final SellerRepository repository;
  @override
  State<AdminSellerQueue> createState() => _AdminSellerQueueState();
}

class _AdminSellerQueueState extends State<AdminSellerQueue> {
  SellerQueue? _queue;
  SellerFailure? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  String _reference(SellerApplication row) =>
      '#${row.id.substring(0, 8).toUpperCase()}';

  Future<void> _load({SellerApplication? row, SellerDecision? choice}) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (row != null && choice != null) {
        await widget.repository.review(row.id, choice);
        if (!mounted) return;
        final verb = choice == SellerDecision.approve ? 'disetujui' : 'ditolak';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Pengajuan ${_reference(row)} $verb.')),
        );
      }
      final queue = await widget.repository.queue();
      if (mounted) setState(() => _queue = queue);
    } on SellerFailure catch (error) {
      if (mounted) {
        setState(() {
          _error = error;
          _queue = null;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _decide(SellerApplication row, bool approve) async {
    SellerDecision? choice = approve ? SellerDecision.approve : null;
    bool checked = false;
    final result = await showDialog<SellerDecision>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, change) => AlertDialog(
          scrollable: true,
          title: Text('${approve ? 'Setujui' : 'Tolak'} ${_reference(row)}?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('${row.business.label} · ${row.volume.label} per bulan'),
              const SizedBox(height: 12),
              if (!approve) ...[
                const Text('Pilih alasan yang akan dilihat pemohon.'),
                for (final reason in SellerDecision.values.where(
                  (v) => v.reason != null,
                ))
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: choice == reason,
                    title: Text(reason.label),
                    onChanged: (_) => change(() => choice = reason),
                  ),
              ] else
                const Text(
                  'Status seller berlaku untuk pembelian berikutnya. Hak akses akun tetap sama.',
                ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: checked,
                title: const Text('Saya sudah memeriksa data usaha pemohon.'),
                onChanged: (v) => change(() => checked = v == true),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: !checked || choice == null
                  ? null
                  : () => Navigator.pop(context, choice),
              child: Text(approve ? 'Ya, setujui' : 'Ya, tolak'),
            ),
          ],
        ),
      ),
    );
    if (mounted && result != null) await _load(row: row, choice: result);
  }

  String _submitted(DateTime timestamp) {
    final date = timestamp.toLocal();
    String two(int value) => value.toString().padLeft(2, '0');
    return '${two(date.day)}/${two(date.month)}/${date.year} · ${two(date.hour)}.${two(date.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    final queue = _queue;
    final text = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: AppColors.slate50,
      appBar: AppBar(
        title: const Text('Verifikasi seller'),
        actions: [
          IconButton(
            tooltip: 'Muat ulang antrean',
            onPressed: _busy ? null : _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 740),
          child: ListView(
            padding: const EdgeInsets.all(18),
            children: [
              Wrap(
                spacing: 12,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text('Pengajuan masuk', style: text.headlineSmall),
                  if (queue != null && !_busy)
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: const Color(0xFFDCF5EC),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: 6,
                          horizontal: 12,
                        ),
                        child: Text(
                          '${queue.items.length}${queue.hasMore ? '+' : ''} menunggu',
                          style: const TextStyle(
                            color: AppColors.teal700,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              const Text(
                'Periksa jenis usaha dan volume pengiriman. Pengajuan paling awal ditampilkan lebih dulu.',
              ),
              const SizedBox(height: 16),
              if (_busy) const LinearProgressIndicator(),
              if (_error != null) ...[
                Text(_error!.message),
                OutlinedButton(
                  onPressed: _load,
                  child: const Text('Muat ulang'),
                ),
              ] else if (queue != null) ...[
                if (queue.items.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 48),
                    child: Column(
                      children: [
                        Icon(
                          Icons.task_alt_rounded,
                          size: 40,
                          color: AppColors.teal700,
                        ),
                        SizedBox(height: 12),
                        Text(
                          'Semua pengajuan sudah ditinjau.',
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                for (final row in queue.items)
                  Card(
                    margin: const EdgeInsets.only(bottom: 16),
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Pengajuan ${_reference(row)}',
                            style: text.titleMedium,
                          ),
                          const SizedBox(height: 6),
                          Text(_submitted(row.submittedAt)),
                          const Divider(height: 28),
                          Text(row.business.label, style: text.titleMedium),
                          Text('${row.volume.label} per bulan'),
                          const SizedBox(height: 16),
                          Wrap(
                            spacing: 12,
                            runSpacing: 8,
                            children: [
                              FilledButton.icon(
                                onPressed: _busy
                                    ? null
                                    : () => _decide(row, true),
                                icon: const Icon(Icons.verified_outlined),
                                label: const Text('Setujui'),
                              ),
                              OutlinedButton(
                                onPressed: _busy
                                    ? null
                                    : () => _decide(row, false),
                                child: const Text('Tolak'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                if (queue.hasMore)
                  const Text(
                    '25 pengajuan terlama ditampilkan. Pengajuan berikutnya muncul setelah peninjauan.',
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
