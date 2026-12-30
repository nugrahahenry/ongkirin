import 'package:flutter/material.dart';

import '../../../core/idempotency_key.dart';
import '../../../data/models/admin_read.dart';
import '../../../data/repositories/admin_read_repository.dart';
import 'admin_preview_state.dart';
import 'admin_tokens.dart';

class AdminLocalMutation extends StatefulWidget {
  const AdminLocalMutation({
    super.key,
    required this.repository,
    required this.product,
  });

  final AdminReadRepository repository;
  final AdminReferenceProduct product;

  @override
  State<AdminLocalMutation> createState() => _AdminLocalMutationState();
}

class _AdminLocalMutationState extends State<AdminLocalMutation> {
  final _target = TextEditingController();
  String _reason = 'restock';
  AdminStock? _stock;
  bool _loading = true;
  bool _saving = false;
  bool _needsReload = false;
  String? _error;
  // Retain the exact request and key if the server may have committed it.
  Future<void> Function()? _pending;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _target.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _needsReload = false;
      _error = null;
    });
    try {
      _stock = (await widget.repository.fetchStock(widget.product.id!)).data;
      if (!mounted) return;
      _target.clear();
    } on AdminReadFailure catch (error) {
      _error = _message(error);
      _needsReload = true;
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _message(AdminReadFailure failure) => switch (failure) {
    AdminReadFailure.conflict =>
      'Data berubah atau permintaan bertentangan. Muat ulang dan periksa lagi.',
    AdminReadFailure.notFound => 'Produk sudah tidak tersedia.',
    AdminReadFailure.invalidRequest => 'Periksa kembali isian produk.',
    AdminReadFailure.authRequired => 'Sesi berakhir. Masuk kembali.',
    AdminReadFailure.forbidden => 'Akses ditolak. Periksa izin operator.',
    AdminReadFailure.rateLimited =>
      'Terlalu banyak permintaan. Coba lagi sebentar.',
    _ =>
      'Hasil belum dapat dipastikan. Coba lagi untuk memeriksa permintaan yang sama.',
  };

  Future<void> Function()? _prepare() {
    final current = _stock!;
    final target = parseStrictNonNegativeInt(_target.text);
    if (target == null || target < current.reserved) {
      _error = 'Masukkan stok fisik minimal ${current.reserved} unit.';
      return null;
    }
    if (target == current.stock ||
        (_reason == 'restock' && target < current.stock) ||
        (_reason == 'damaged' && target > current.stock)) {
      _error = 'Sesuaikan jumlah baru dengan alasan perubahan.';
      return null;
    }
    final key = newIdempotencyKey();
    final reason = _reason;
    return () => widget.repository.adjustStock(
      current: current,
      target: target,
      reason: reason,
      key: key,
    );
  }

  Future<void> _save() async {
    if (_saving || _loading) return;
    _pending ??= _prepare();
    if (_pending == null) {
      setState(() {});
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await _pending!();
      if (mounted) Navigator.pop(context, true);
    } on AdminReadFailure catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = _message(error);
        if (error != AdminReadFailure.unavailable &&
            error != AdminReadFailure.invalidResponse) {
          _pending = null;
          _needsReload =
              error != AdminReadFailure.invalidRequest &&
              error != AdminReadFailure.rateLimited;
        }
      });
    }
  }

  Widget _fields() {
    final current = _stock!;
    final target = parseStrictNonNegativeInt(_target.text);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(widget.product.name, style: AdminTokens.cardTitleStyle),
        const SizedBox(height: 8),
        Text(
          'Fisik ${current.stock} · Reservasi ${current.reserved} · Tersedia ${current.stock - current.reserved}',
        ),
        const SizedBox(height: 20),
        TextField(
          controller: _target,
          keyboardType: TextInputType.number,
          onChanged: (_) => setState(() => _error = null),
          decoration: const InputDecoration(
            labelText: 'Stok fisik baru',
            hintText: 'Total setelah penyesuaian',
          ),
        ),
        if (target != null && target >= current.reserved)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              'Tersedia setelah disimpan · ${target - current.reserved} unit',
            ),
          ),
        const SizedBox(height: 16),
        DropdownButtonFormField<String>(
          initialValue: _reason,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Alasan'),
          items: const [
            DropdownMenuItem(value: 'restock', child: Text('Barang masuk')),
            DropdownMenuItem(value: 'stocktake', child: Text('Stock opname')),
            DropdownMenuItem(value: 'damaged', child: Text('Barang rusak')),
            DropdownMenuItem(value: 'correction', child: Text('Koreksi input')),
          ],
          onChanged: (value) => setState(() {
            _reason = value!;
            _error = null;
          }),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final locked = _pending != null;
    return PopScope(
      canPop: !_saving,
      child: AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        scrollable: true,
        title: const Text('Sesuaikan stok'),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_loading)
                const LinearProgressIndicator()
              else if (!_needsReload)
                ExcludeFocus(
                  excluding: locked,
                  child: IgnorePointer(ignoring: locked, child: _fields()),
                ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : () => Navigator.pop(context, false),
            child: const Text('Tutup'),
          ),
          if (!_loading)
            FilledButton(
              onPressed: _saving ? null : (_needsReload ? _load : _save),
              child: Text(
                _saving
                    ? 'Menyimpan…'
                    : _needsReload
                    ? 'Muat ulang'
                    : locked
                    ? 'Coba lagi'
                    : 'Simpan stok',
              ),
            ),
        ],
      ),
    );
  }
}
