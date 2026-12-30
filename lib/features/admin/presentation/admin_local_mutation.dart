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
    required this.action,
    this.product,
  });

  final AdminReadRepository repository;
  final AdminAction action;
  final AdminReferenceProduct? product;

  @override
  State<AdminLocalMutation> createState() => _AdminLocalMutationState();
}

class _AdminLocalMutationState extends State<AdminLocalMutation> {
  final _target = TextEditingController();
  String _reason = 'restock';
  AdminStock? _stock;
  AdminEditableProduct? _current;
  Map<String, String> _categories = const {};
  final _values = <String, String>{};
  bool get _creating => widget.action == AdminAction.create;
  bool get _archive => widget.product?.isActive == true;
  String get _submit => switch (widget.action) {
    AdminAction.stock => 'Simpan stok',
    AdminAction.create => 'Simpan draf',
    AdminAction.edit => 'Simpan perubahan',
    AdminAction.visibility => _archive ? 'Arsipkan produk' : 'Aktifkan produk',
  };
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
      if (widget.action == AdminAction.stock) {
        _stock = (await widget.repository.fetchStock(widget.product!.id!)).data;
        if (!mounted) return;
        _target.clear();
      } else {
        final editor = (await widget.repository.fetchEditor(
          widget.action,
          widget.product?.id,
        )).data;
        if (!mounted) return;
        _current = editor.product;
        if (widget.action == AdminAction.visibility &&
            _current!.active != _archive) {
          // Another operator already completed the intended transition.
          // Never offer the inverse operation on a stale confirmation.
          Navigator.pop(context, true);
          return;
        }
        _categories = editor.categories;
        final details = _current?.details;
        _values
          ..clear()
          ..addAll({
            'name': details?.name ?? '',
            'description': details?.description ?? '',
            'category': _categories.containsKey(details?.categoryId)
                ? details!.categoryId!
                : '',
            'price': details?.price.toString() ?? '',
            'weight': details?.weight?.toString() ?? '',
            'unit': details?.unit ?? '',
          });
      }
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
    AdminReadFailure.identityConflict =>
      'SKU atau slug sudah dipakai. Pilih yang lain.',
    AdminReadFailure.dependencyConflict =>
      'Produk masih direservasi atau dipakai bundel aktif. Arsip ditunda.',
    AdminReadFailure.incompleteProduct =>
      'Periksa kategori aktif, nama, SKU, slug, serta harga dan berat di atas nol sebelum mengaktifkan produk.',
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
    if (widget.action == AdminAction.visibility) {
      final current = _current!;
      final key = newIdempotencyKey();
      return () =>
          widget.repository.changeVisibility(current: current, key: key);
    }
    if (widget.action != AdminAction.stock) return _prepareDetails();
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

  Future<void> Function()? _prepareDetails() {
    String value(String field) => _values[field]?.trim() ?? '';
    final sku = value('sku');
    final slug = value('slug');
    final validation = validateAdminProductDraft(
      name: value('name'),
      sku: sku,
      slug: slug,
      category: value('category'),
      priceRaw: value('price'),
      weightRaw: value('weight'),
      imageUrl: '',
      isCreateMode: _creating,
    );
    if (!validation.isValid) {
      _error = validation.summaryErrors.first;
      return null;
    }
    if (value('unit').isEmpty) {
      _error = 'Isi satuan penjualan.';
      return null;
    }
    final current = _current;
    final details = (
      name: value('name'),
      description: value('description'),
      categoryId: value('category'),
      price: int.parse(value('price')),
      weight: int.parse(value('weight')),
      unit: value('unit'),
    );
    if (details.price == 0 && current?.active == true) {
      _error = 'Harga produk aktif harus lebih dari Rp0.';
      return null;
    }
    if (details == current?.details) {
      _error = 'Belum ada perubahan untuk disimpan.';
      return null;
    }
    final key = newIdempotencyKey();
    return () => widget.repository.saveProduct(
      current: current,
      key: key,
      details: details,
      sku: sku,
      slug: slug,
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
              error != AdminReadFailure.identityConflict &&
              error != AdminReadFailure.rateLimited;
        }
      });
    }
  }

  Widget _input(
    String field,
    String label, {
    bool numeric = false,
    int? limit,
  }) => Padding(
    padding: const EdgeInsets.only(top: 14),
    child: TextFormField(
      key: ValueKey('product-$field'),
      initialValue: _values[field],
      maxLength: limit,
      maxLines: field == 'description' ? 3 : 1,
      keyboardType: numeric ? TextInputType.number : null,
      decoration: InputDecoration(labelText: label, counterText: ''),
      onChanged: (value) {
        _values[field] = value;
        if (_error != null) setState(() => _error = null);
      },
    ),
  );

  Widget _productFields() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        _creating
            ? 'Produk baru disimpan nonaktif dengan stok nol. Isi harga dan berat per satuan.'
            : 'SKU ${widget.product!.sku} · Stok dan status tayang diatur terpisah.',
      ),
      _input('name', 'Nama produk', limit: 160),
      if (_creating) ...[
        _input('sku', 'SKU', limit: 40),
        _input('slug', 'Slug', limit: 120),
      ],
      const SizedBox(height: 14),
      DropdownButtonFormField<String>(
        isExpanded: true,
        initialValue: _categories.containsKey(_values['category'])
            ? _values['category']
            : null,
        decoration: const InputDecoration(labelText: 'Kategori produk'),
        hint: Text(
          _categories.isEmpty ? 'Belum ada kategori aktif' : 'Pilih kategori',
        ),
        items: [
          for (final entry in _categories.entries)
            DropdownMenuItem(
              value: entry.key,
              child: Text(entry.value, overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: _categories.isEmpty
            ? null
            : (id) => setState(() {
                _values['category'] = id ?? '';
                _error = null;
              }),
      ),
      _input('price', 'Harga (Rp)', numeric: true),
      _input('weight', 'Berat (gram)', numeric: true),
      _input('unit', 'Satuan penjualan', limit: 40),
      _input('description', 'Deskripsi (opsional)', limit: 2000),
    ],
  );

  Widget _fields() {
    if (widget.action == AdminAction.visibility) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(_current!.details.name, style: AdminTokens.cardTitleStyle),
          const SizedBox(height: 12),
          Text(
            _archive
                ? 'Produk akan disembunyikan dari toko demo. Pesanan lama tetap tersimpan. Produk dengan reservasi atau bundel aktif tidak dapat diarsipkan.'
                : 'Produk akan tampil di toko demo. Pembelian tetap mengikuti stok yang tersedia.',
          ),
        ],
      );
    }
    if (widget.action != AdminAction.stock) return _productFields();
    final current = _stock!;
    final target = parseStrictNonNegativeInt(_target.text);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(widget.product!.name, style: AdminTokens.cardTitleStyle),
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
        title: Text(switch (widget.action) {
          AdminAction.stock => 'Sesuaikan stok',
          AdminAction.create => 'Tambah produk',
          AdminAction.edit => 'Edit produk',
          AdminAction.visibility => '$_submit?',
        }),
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
                    : _submit,
              ),
            ),
        ],
      ),
    );
  }
}
