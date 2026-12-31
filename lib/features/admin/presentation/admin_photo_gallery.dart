import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../core/idempotency_key.dart';
import '../../../data/models/admin_read.dart';
import '../../../data/repositories/admin_read_repository.dart';
import '../../orders/claim_photo_stub.dart'
    if (dart.library.html) '../../orders/claim_photo_web.dart';
import 'admin_preview_state.dart';
import 'admin_tokens.dart';

class AdminPhotoGallery extends StatefulWidget {
  const AdminPhotoGallery({
    super.key,
    required this.product,
    required this.repository,
    this.pickPhoto = pickProductPhoto,
  });
  final AdminReferenceProduct product;
  final AdminReadRepository repository;
  final Future<Uint8List?> Function() pickPhoto;

  @override
  State<AdminPhotoGallery> createState() => _AdminPhotoGalleryState();
}

class _AdminPhotoGalleryState extends State<AdminPhotoGallery> {
  AdminGallery? _gallery;
  String? _selected;
  String? _error;
  bool _busy = false;
  bool _changed = false;
  bool _reload = false;
  Future<AdminGallery> Function()? _retry;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() => _run(
    () => widget.repository.fetchGallery(widget.product.id!),
    write: false,
  );

  Future<void> _run(
    Future<AdminGallery> Function() request, {
    bool write = true,
  }) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
      _retry = null;
      _reload = false;
    });
    try {
      final fresh = await request();
      if (!mounted) return;
      final old = _gallery;
      _gallery = fresh;
      if (old != null && fresh.items.length > old.items.length) {
        _selected = fresh.items.last.id;
      } else if (!fresh.items.any((image) => image.id == _selected)) {
        _selected = fresh.items.firstOrNull?.id;
      }
      if (write) {
        _changed = true;
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(const SnackBar(content: Text('Galeri disimpan.')));
      }
    } on AdminReadFailure catch (e) {
      _reload = true;
      _error = switch (e) {
        AdminReadFailure.authRequired => 'Sesi berakhir. Masuk kembali.',
        AdminReadFailure.forbidden => 'Akses pengelolaan foto ditolak.',
        AdminReadFailure.notFound => 'Produk sudah tidak tersedia.',
        AdminReadFailure.conflict =>
          'Data produk berubah. Muat ulang sebelum melanjutkan.',
        AdminReadFailure.invalidRequest =>
          'Foto atau urutan tidak valid. Periksa berkas dan jumlah foto.',
        _ => 'Galeri belum dapat diperbarui. Coba lagi.',
      };
      if (write &&
          (e == AdminReadFailure.unavailable ||
              e == AdminReadFailure.rateLimited)) {
        _retry = request;
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pick({String? target}) async {
    if (_busy || _reload) return;
    final current = _gallery!;
    setState(() {
      _busy = true;
      _error = null;
    });
    Uint8List? bytes;
    try {
      bytes = await widget.pickPhoto();
      if (!mounted || bytes == null) return;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(target == null ? 'Tambahkan foto?' : 'Ganti foto ini?'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 320,
                  height: 190,
                  child: Image.memory(bytes!, fit: BoxFit.contain),
                ),
                const SizedBox(height: 12),
                Text(
                  'Foto untuk ${widget.product.name} akan tersedia melalui tautan publik. Pastikan kamu memiliki hak penggunaan dan foto bebas data pribadi.',
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(target == null ? 'Unggah' : 'Ganti'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    } on TimeoutException {
      _error = 'Pemilihan foto berakhir. Pilih lagi.';
      return;
    } catch (_) {
      _error =
          'Foto tidak dapat dibuka. Pilih JPG, PNG, atau WebP maksimal 4 MB.';
      return;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    final key = newIdempotencyKey();
    await _run(
      () => widget.repository.savePhoto(current, bytes!, key, target: target),
    );
  }

  Future<void> _move(int from, int to) async {
    if (_busy || _reload) return;
    final current = _gallery!;
    final order = current.items.map((image) => image.id).toList();
    final id = order.removeAt(from);
    order.insert(to, id);
    final key = newIdempotencyKey();
    await _run(() => widget.repository.reorderGallery(current, order, key));
  }

  Widget _image(AdminPhoto photo, {bool small = false}) => Image.network(
    photo.url,
    key: ValueKey(photo.url),
    fit: small ? BoxFit.cover : BoxFit.contain,
    errorBuilder: (_, _, _) => Center(
      child: small
          ? const Icon(Icons.broken_image_outlined)
          : const Text(
              'Foto tidak dapat ditampilkan.',
              textAlign: TextAlign.center,
            ),
    ),
  );

  Widget _preview(List<AdminPhoto> photos, int index) {
    final selected = index < 0 ? null : photos[index];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AspectRatio(
          aspectRatio: 1.35,
          child: Container(
            decoration: BoxDecoration(
              color: AdminTokens.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AdminTokens.border),
            ),
            clipBehavior: Clip.antiAlias,
            child: selected == null
                ? const Center(
                    child: Icon(
                      Icons.add_photo_alternate_outlined,
                      size: 76,
                      color: AdminTokens.teal,
                    ),
                  )
                : _image(selected),
          ),
        ),
        const SizedBox(height: 12),
        if (selected != null)
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              if (index > 0)
                FilledButton.tonalIcon(
                  icon: const Icon(Icons.star_outline_rounded),
                  label: const Text('Jadikan utama'),
                  onPressed: _busy || _reload ? null : () => _move(index, 0),
                ),
              OutlinedButton.icon(
                icon: const Icon(Icons.swap_horiz_rounded),
                label: const Text('Ganti foto'),
                onPressed: _busy || _reload
                    ? null
                    : () => _pick(target: selected.id),
              ),
            ],
          ),
      ],
    );
  }

  Widget _list(List<AdminPhoto> photos, int selected) {
    final locked = _busy || _reload;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Urutan foto · ${photos.length}/8',
          style: const TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 18,
            color: AdminTokens.ink,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          photos.isEmpty
              ? 'Belum ada foto. Foto pertama akan menjadi sampul produk.'
              : 'Foto paling atas menjadi sampul di Toko dan keranjang.',
          style: const TextStyle(color: AdminTokens.muted),
        ),
        const SizedBox(height: 12),
        for (final (index, photo) in photos.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Material(
              color: index == selected
                  ? AdminTokens.mintSoft
                  : AdminTokens.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(
                  color: index == selected
                      ? AdminTokens.teal
                      : AdminTokens.border,
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Semantics(
                      selected: selected == index,
                      button: true,
                      child: InkWell(
                        onTap: locked
                            ? null
                            : () => setState(() => _selected = photo.id),
                        borderRadius: BorderRadius.circular(12),
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: Wrap(
                            spacing: 12,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: SizedBox.square(
                                  dimension: 50,
                                  child: _image(photo, small: true),
                                ),
                              ),
                              Text(
                                index == 0 ? 'Utama' : 'Foto ${index + 1}',
                                style: const TextStyle(
                                  color: AdminTokens.tealDark,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Naikkan foto ${index + 1}',
                    onPressed: locked || index == 0
                        ? null
                        : () => _move(index, index - 1),
                    icon: const Icon(Icons.arrow_upward_rounded),
                  ),
                  IconButton(
                    tooltip: 'Turunkan foto ${index + 1}',
                    onPressed: locked || index == photos.length - 1
                        ? null
                        : () => _move(index, index + 1),
                    icon: const Icon(Icons.arrow_downward_rounded),
                  ),
                ],
              ),
            ),
          ),
        FilledButton.icon(
          icon: const Icon(Icons.add_photo_alternate_outlined),
          onPressed: locked || photos.length >= 8 ? null : () => _pick(),
          label: Text(photos.length >= 8 ? 'Galeri penuh' : 'Tambah foto'),
        ),
        const SizedBox(height: 6),
        const Text(
          'JPG, PNG, atau WebP hingga 4 MB. Perubahan langsung disimpan.',
          style: TextStyle(fontSize: 13, color: AdminTokens.muted),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final items = _gallery?.items ?? const <AdminPhoto>[];
    final index = items.indexWhere((item) => item.id == _selected);
    return PopScope<bool>(
      canPop: !_busy && !_changed,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && !_busy) Navigator.of(context).pop(_changed);
      },
      child: Scaffold(
        backgroundColor: AdminTokens.canvas,
        appBar: AppBar(
          title: const Text('Foto produk'),
          leading: BackButton(
            onPressed: () => _busy ? null : Navigator.pop(context, _changed),
          ),
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 960),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      widget.product.sku,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AdminTokens.tealDark,
                      ),
                    ),
                    Text(
                      widget.product.name,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: AdminTokens.ink,
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (_busy && ModalRoute.isCurrentOf(context) == true)
                      const LinearProgressIndicator(),
                    if (_error != null)
                      Semantics(
                        liveRegion: true,
                        child: Card(
                          color: AdminTokens.warningBg,
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _error!,
                                  style: const TextStyle(
                                    color: AdminTokens.warningFg,
                                  ),
                                ),
                                Wrap(
                                  children: [
                                    if (_retry != null)
                                      TextButton(
                                        onPressed: () => _run(_retry!),
                                        child: const Text('Coba lagi'),
                                      ),
                                    if (_reload)
                                      TextButton(
                                        onPressed: _load,
                                        child: const Text('Muat ulang'),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    if (_gallery != null)
                      LayoutBuilder(
                        builder: (context, box) {
                          final preview = _preview(items, index);
                          final list = _list(items, index);
                          if (box.maxWidth < 760 ||
                              MediaQuery.textScalerOf(context).scale(14) > 20) {
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                preview,
                                const SizedBox(height: 16),
                                list,
                              ],
                            );
                          }
                          return Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: preview),
                              const SizedBox(width: 24),
                              Expanded(child: list),
                            ],
                          );
                        },
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
