import 'package:flutter/material.dart';

import 'admin_preview_state.dart';
import 'admin_preview_widgets.dart';
import 'admin_tokens.dart';

/// Opens the AD-03 v0.3 Product Editor drawer (create or edit preview).
///
/// Server write stays disabled until A3 contract & authorization approval.
/// Validates local draft format strictly without silent numeric coercion and
/// prompts before discarding unsaved local edits.
Future<void> showAdminProductEditorDrawer({
  required BuildContext context,
  AdminReferenceProduct? existingProduct,
  FocusNode? returnFocusNode,
}) {
  final controller = _AdminProductEditorController(
    existingProduct: existingProduct,
  );
  return showAdminDrawer(
    context: context,
    eyebrow: 'Pratinjau · tidak terhubung',
    title: existingProduct == null
        ? 'Tambah produk · preview'
        : 'Detail produk · ${existingProduct.sku}',
    onConfirmClose: () async {
      if (!controller.isDirty) return true;
      return showAdminDiscardDialog(context);
    },
    returnFocusNode: returnFocusNode,
    body: _AdminProductEditorBody(controller: controller),
    footer: ListenableBuilder(
      listenable: controller,
      builder: (footerContext, _) => Wrap(
        alignment: WrapAlignment.end,
        spacing: 10,
        runSpacing: 8,
        children: [
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(88, 44),
              foregroundColor: AdminTokens.ink,
              side: const BorderSide(color: AdminTokens.borderStrong),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AdminTokens.controlRadius),
              ),
            ),
            onPressed: () async {
              if (controller.isDirty) {
                final discard = await showAdminDiscardDialog(footerContext);
                if (!discard || !footerContext.mounted) return;
              }
              if (footerContext.mounted) Navigator.of(footerContext).pop();
            },
            child: const Text('Batal'),
          ),
          Tooltip(
            message: 'Write server dinonaktifkan sampai tahap A3 disetujui.',
            child: FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size(160, 44),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(
                    AdminTokens.controlRadius,
                  ),
                ),
              ),
              onPressed: null,
              child: const Text('Simpan · menunggu kontrak'),
            ),
          ),
        ],
      ),
    ),
  );
}

class _AdminProductEditorController extends ChangeNotifier {
  _AdminProductEditorController({this.existingProduct})
    : isCreateMode = existingProduct == null,
      name = TextEditingController(text: existingProduct?.name ?? ''),
      sku = TextEditingController(text: existingProduct?.sku ?? ''),
      slug = TextEditingController(text: existingProduct?.slug ?? ''),
      unit = TextEditingController(text: existingProduct?.unit ?? ''),
      price = TextEditingController(
        text: existingProduct?.price?.toString() ?? '',
      ),
      weight = TextEditingController(
        text: existingProduct?.weightGrams?.toString() ?? '',
      ),
      imageUrl = TextEditingController(text: existingProduct?.imageUrl ?? ''),
      category = existingProduct?.category ?? '' {
    _initialSnapshot = _snapshot();
    for (final ctrl in [name, sku, slug, unit, price, weight, imageUrl]) {
      ctrl.addListener(_handleChange);
    }
  }

  final AdminReferenceProduct? existingProduct;
  final bool isCreateMode;

  final TextEditingController name;
  final TextEditingController sku;
  final TextEditingController slug;
  final TextEditingController unit;
  final TextEditingController price;
  final TextEditingController weight;
  final TextEditingController imageUrl;

  String category;
  bool isDirty = false;
  AdminProductDraftValidation? validation;
  late final String _initialSnapshot;

  String _snapshot() => [
    name.text,
    sku.text,
    slug.text,
    category,
    unit.text,
    price.text,
    weight.text,
    imageUrl.text,
  ].join('\u0000');

  void _handleChange() {
    final nextDirty = _snapshot() != _initialSnapshot;
    if (nextDirty != isDirty || validation != null) {
      isDirty = nextDirty;
      notifyListeners();
    }
  }

  void setCategory(String value) {
    category = value;
    isDirty = _snapshot() != _initialSnapshot;
    notifyListeners();
  }

  void validateLocally() {
    validation = validateAdminProductDraft(
      name: name.text,
      sku: sku.text,
      slug: slug.text,
      category: category,
      priceRaw: price.text,
      weightRaw: weight.text,
      imageUrl: imageUrl.text,
      isCreateMode: isCreateMode,
    );
    notifyListeners();
  }

  @override
  void dispose() {
    for (final ctrl in [name, sku, slug, unit, price, weight, imageUrl]) {
      ctrl.removeListener(_handleChange);
      ctrl.dispose();
    }
    super.dispose();
  }
}

class _AdminProductEditorBody extends StatefulWidget {
  const _AdminProductEditorBody({required this.controller});

  final _AdminProductEditorController controller;

  @override
  State<_AdminProductEditorBody> createState() =>
      _AdminProductEditorBodyState();
}

class _AdminProductEditorBodyState extends State<_AdminProductEditorBody> {
  _AdminProductEditorController get controller => widget.controller;

  @override
  void dispose() {
    widget.controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final existing = controller.existingProduct;
        final errors = controller.validation?.fieldErrors ?? const {};
        final validation = controller.validation;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const AdminSectionHeader(
              icon: Icons.inventory_2_outlined,
              title: 'Informasi dasar',
              subtitle:
                  'Nama, kode SKU, slug URL, dan kategori kemasan produk.',
            ),
            const SizedBox(height: 14),
            _fieldLabel('Nama produk'),
            const SizedBox(height: 6),
            TextField(
              key: const ValueKey('admin-editor-name'),
              controller: controller.name,
              decoration: InputDecoration(
                hintText: 'Contoh: Kardus M',
                prefixIcon: const Icon(
                  Icons.edit_note_rounded,
                  size: 20,
                  color: AdminTokens.teal,
                ),
                errorText: errors['name'],
              ),
            ),
            const SizedBox(height: 14),
            _twoCol(
              left: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _fieldLabel(
                    controller.isCreateMode ? 'SKU' : 'SKU (terkunci)',
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    key: const ValueKey('admin-editor-sku'),
                    controller: controller.sku,
                    readOnly: !controller.isCreateMode,
                    decoration: InputDecoration(
                      hintText: 'Contoh: PKG-031',
                      prefixIcon: Icon(
                        controller.isCreateMode
                            ? Icons.qr_code_2_rounded
                            : Icons.lock_outline_rounded,
                        size: 18,
                        color: AdminTokens.subtle,
                      ),
                      filled: !controller.isCreateMode,
                      fillColor: AdminTokens.surfaceMuted,
                      errorText: errors['sku'],
                    ),
                  ),
                ],
              ),
              right: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _fieldLabel(
                    controller.isCreateMode ? 'Slug' : 'Slug (terkunci)',
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    key: const ValueKey('admin-editor-slug'),
                    controller: controller.slug,
                    readOnly: !controller.isCreateMode,
                    decoration: InputDecoration(
                      hintText: 'contoh-kardus-m',
                      prefixIcon: Icon(
                        controller.isCreateMode
                            ? Icons.link_rounded
                            : Icons.lock_outline_rounded,
                        size: 18,
                        color: AdminTokens.subtle,
                      ),
                      filled: !controller.isCreateMode,
                      fillColor: AdminTokens.surfaceMuted,
                      errorText: errors['slug'],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            _fieldLabel('Kategori (nama referensi · ID server belum ada)'),
            const SizedBox(height: 6),
            DropdownButtonFormField<String>(
              key: const ValueKey('admin-editor-category'),
              initialValue: controller.category.isEmpty
                  ? null
                  : controller.category,
              isExpanded: true,
              hint: const Text('Pilih kategori'),
              decoration: InputDecoration(
                prefixIcon: const Icon(
                  Icons.category_outlined,
                  size: 18,
                  color: AdminTokens.teal,
                ),
                errorText: errors['category'],
              ),
              items: [
                for (final cat in kAdminReferenceCategories)
                  DropdownMenuItem(
                    value: cat,
                    child: _categoryDropdownItem(cat),
                  ),
              ],
              onChanged: (v) => controller.setCategory(v ?? ''),
            ),
            const SizedBox(height: 20),
            const Divider(height: 1, color: AdminTokens.border),
            const SizedBox(height: 18),
            const AdminSectionHeader(
              icon: Icons.payments_outlined,
              title: 'Harga, dimensi & media',
              subtitle:
                  'Pastikan harga dan berat berupa bilangan bulat sesuai aturan.',
              tint: Color(0xFFE8F4FC),
              iconColor: Color(0xFF0369A1),
            ),
            const SizedBox(height: 14),
            _twoCol(
              left: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _fieldLabel('Harga (Rp)'),
                  const SizedBox(height: 6),
                  TextField(
                    key: const ValueKey('admin-editor-price'),
                    controller: controller.price,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      hintText: 'Bilangan bulat ≥ 0',
                      prefixIcon: const Icon(
                        Icons.sell_outlined,
                        size: 18,
                        color: AdminTokens.teal,
                      ),
                      errorText: errors['price'],
                    ),
                  ),
                ],
              ),
              right: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _fieldLabel('Berat (g)'),
                  const SizedBox(height: 6),
                  TextField(
                    key: const ValueKey('admin-editor-weight'),
                    controller: controller.weight,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      hintText: 'Bilangan bulat > 0',
                      prefixIcon: const Icon(
                        Icons.scale_outlined,
                        size: 18,
                        color: AdminTokens.teal,
                      ),
                      errorText: errors['weight'],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            _twoCol(
              left: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _fieldLabel('Satuan'),
                  const SizedBox(height: 6),
                  TextField(
                    controller: controller.unit,
                    decoration: const InputDecoration(
                      hintText: '1 pcs',
                      prefixIcon: Icon(
                        Icons.straighten_rounded,
                        size: 18,
                        color: AdminTokens.subtle,
                      ),
                    ),
                  ),
                ],
              ),
              right: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _fieldLabel('Image URL'),
                  const SizedBox(height: 6),
                  TextField(
                    key: const ValueKey('admin-editor-image-url'),
                    controller: controller.imageUrl,
                    decoration: InputDecoration(
                      hintText: 'https://... (allowlist server)',
                      prefixIcon: const Icon(
                        Icons.image_outlined,
                        size: 18,
                        color: AdminTokens.subtle,
                      ),
                      errorText: errors['imageUrl'],
                      errorMaxLines: 2,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            // Honest image preview slot — NEVER fetches arbitrary network URLs.
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AdminTokens.surfaceMuted,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AdminTokens.border),
              ),
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: AdminTokens.mintSoft,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AdminTokens.border),
                    ),
                    alignment: Alignment.center,
                    child: const Icon(
                      Icons.image_outlined,
                      color: AdminTokens.subtle,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      controller.imageUrl.text.trim().isEmpty
                          ? 'Belum ada foto terverifikasi. Ruang kerja lokal tidak mengunduh gambar dari jaringan.'
                          : 'Origin & path gambar harus masuk daftar izin storage server sebelum tampil di produksi.',
                      style: const TextStyle(
                        color: AdminTokens.muted,
                        fontSize: 12,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            const Divider(height: 1, color: AdminTokens.border),
            const SizedBox(height: 18),
            const AdminSectionHeader(
              icon: Icons.lock_outline_rounded,
              title: 'Stok & status (read-only)',
              subtitle:
                  'Nilai stok dan flag status hanya berubah lewat operasi server.',
              tint: AdminTokens.neutralBg,
              iconColor: AdminTokens.muted,
            ),
            const SizedBox(height: 14),
            _fieldLabel('Stock'),
            const SizedBox(height: 6),
            TextField(
              readOnly: true,
              decoration: InputDecoration(
                hintText:
                    existing?.stock?.toString() ??
                    'Server-only · perlu kontrak',
                prefixIcon: const Icon(
                  Icons.inventory_2_outlined,
                  size: 18,
                  color: AdminTokens.subtle,
                ),
                filled: true,
                fillColor: AdminTokens.surfaceMuted,
              ),
            ),
            const SizedBox(height: 12),
            _twoCol(
              left: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _fieldLabel('Reserved stock'),
                  const SizedBox(height: 6),
                  TextField(
                    readOnly: true,
                    decoration: InputDecoration(
                      hintText: existing?.reservedStock?.toString() ?? '—',
                      prefixIcon: const Icon(
                        Icons.lock_outline_rounded,
                        size: 18,
                        color: AdminTokens.subtle,
                      ),
                      filled: true,
                      fillColor: AdminTokens.surfaceMuted,
                    ),
                  ),
                ],
              ),
              right: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _fieldLabel('Stok tersedia'),
                  const SizedBox(height: 6),
                  TextField(
                    readOnly: true,
                    decoration: InputDecoration(
                      hintText: existing?.availableQuantity?.toString() ?? '—',
                      prefixIcon: const Icon(
                        Icons.check_circle_outline_rounded,
                        size: 18,
                        color: AdminTokens.subtle,
                      ),
                      filled: true,
                      fillColor: AdminTokens.surfaceMuted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            _readonlyFlag(
              'Aktif (belum diketahui)',
              checked: existing?.isActive ?? false,
              icon: Icons.toggle_on_outlined,
            ),
            _readonlyFlag(
              'Bundle (BOM perlu validasi)',
              checked: existing?.isBundle ?? false,
              icon: Icons.all_inbox_outlined,
            ),
            _readonlyFlag(
              'Demo (scope dari server)',
              checked: existing?.isDemo ?? false,
              icon: Icons.science_outlined,
            ),
            const SizedBox(height: 14),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                key: const ValueKey('admin-validate-draft-btn'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(160, 44),
                  foregroundColor: AdminTokens.ink,
                  side: const BorderSide(color: AdminTokens.borderStrong),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(
                      AdminTokens.controlRadius,
                    ),
                  ),
                ),
                onPressed: controller.validateLocally,
                icon: const Icon(Icons.fact_check_outlined, size: 18),
                label: const Text('Periksa draft lokal'),
              ),
            ),
            if (validation != null) ...[
              const SizedBox(height: 14),
              if (validation.isValid)
                const AdminNoticeBanner(
                  title: 'Validasi format lokal lulus',
                  message:
                      'Belum siap disimpan: category_id, SKU/slug uniqueness, role, stock, BOM, approved image source dan kontrak server masih harus diperiksa.',
                  icon: Icons.check_circle_outline_rounded,
                  tone: AdminPillTone.teal,
                )
              else
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AdminTokens.dangerBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AdminTokens.dangerDot),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(
                            Icons.error_outline_rounded,
                            size: 18,
                            color: AdminTokens.dangerFg,
                          ),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Draft perlu diperbaiki',
                              style: TextStyle(
                                color: AdminTokens.dangerFg,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      for (final err in validation.summaryErrors)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 3),
                          child: Text(
                            '• $err',
                            style: const TextStyle(
                              color: AdminTokens.dangerFg,
                              fontSize: 12.5,
                              height: 1.35,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ],
        );
      },
    );
  }

  Widget _fieldLabel(String text) {
    return Text(text, style: AdminTokens.labelStyle);
  }

  Widget _categoryDropdownItem(String category) {
    final (icon, bg, fg) = AdminTokens.categoryVisual(category);
    return Row(
      children: [
        Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(7),
          ),
          alignment: Alignment.center,
          child: Icon(icon, size: 14, color: fg),
        ),
        const SizedBox(width: 10),
        Flexible(child: Text(category, overflow: TextOverflow.ellipsis)),
      ],
    );
  }

  Widget _twoCol({required Widget left, required Widget right}) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
        if (constraints.maxWidth < 380 || scale >= 1.5) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [left, const SizedBox(height: 12), right],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: left),
            const SizedBox(width: 12),
            Expanded(child: right),
          ],
        );
      },
    );
  }

  Widget _readonlyFlag(String label, {required bool checked, IconData? icon}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(
            checked
                ? Icons.check_box_outlined
                : Icons.check_box_outline_blank_rounded,
            size: 20,
            color: AdminTokens.subtle,
          ),
          if (icon != null) ...[
            const SizedBox(width: 8),
            Icon(icon, size: 16, color: AdminTokens.muted),
          ],
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                color: AdminTokens.ink,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
