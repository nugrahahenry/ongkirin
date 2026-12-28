import 'package:flutter/material.dart';

import 'admin_preview_state.dart';
import 'admin_preview_widgets.dart';
import 'admin_tokens.dart';

/// Separate Stock Adjustment preview drawer (`ADM-STOCK`, disabled until A3).
///
/// Always displays `stock`, `reserved_stock` (read-only), and
/// `available = stock - reserved_stock` (or `—` when either value is missing).
Future<void> showAdminStockAdjustmentDrawer({
  required BuildContext context,
  required AdminReferenceProduct product,
  FocusNode? returnFocusNode,
}) {
  return showAdminDrawer(
    context: context,
    eyebrow: 'Penyesuaian stok · preview A0',
    title: '${product.name} (${product.sku})',
    returnFocusNode: returnFocusNode,
    body: _AdminStockAdjustmentBody(product: product),
    footer: Wrap(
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
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Tutup'),
        ),
        Tooltip(
          message: 'Mutasi stok server dinonaktifkan sampai tahap A3.',
          child: FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: const Size(168, 44),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AdminTokens.controlRadius),
              ),
            ),
            onPressed: null,
            child: const Text('Ajukan · menunggu A3'),
          ),
        ),
      ],
    ),
  );
}

class _AdminStockAdjustmentBody extends StatefulWidget {
  const _AdminStockAdjustmentBody({required this.product});

  final AdminReferenceProduct product;

  @override
  State<_AdminStockAdjustmentBody> createState() =>
      _AdminStockAdjustmentBodyState();
}

class _AdminStockAdjustmentBodyState extends State<_AdminStockAdjustmentBody> {
  final TextEditingController _targetController = TextEditingController();
  final TextEditingController _reasonController = TextEditingController();
  String _reasonCategory = 'Stock opname';
  String? _validationMessage;
  bool _validationOk = false;

  @override
  void dispose() {
    _targetController.dispose();
    _reasonController.dispose();
    super.dispose();
  }

  void _checkLocal() {
    final target = parseStrictNonNegativeInt(_targetController.text);
    if (target == null) {
      setState(() {
        _validationOk = false;
        _validationMessage = 'Target stok harus bilangan bulat ≥ 0.';
      });
      return;
    }
    if (widget.product.stock == null || widget.product.reservedStock == null) {
      setState(() {
        _validationOk = false;
        _validationMessage =
            'Nilai stock dan reserved_stock belum diketahui dari server. Validasi batas reservasi tidak dapat disimpulkan.';
      });
      return;
    }
    final within = adminTargetWithinReservation(
      stock: widget.product.stock,
      reserved: widget.product.reservedStock,
      target: target,
    );
    if (!within) {
      setState(() {
        _validationOk = false;
        _validationMessage =
            'Target stok tidak boleh di bawah reserved_stock (${widget.product.reservedStock}).';
      });
      return;
    }
    setState(() {
      _validationOk = true;
      _validationMessage =
          'Format lokal valid. Server tetap wajib memverifikasi row lock, expected_revision, dan idempotency_key.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.product;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const AdminNoticeBanner(
          title: 'Reserved stock terlindungi',
          message:
              'Penyesuaian stok hanya boleh menargetkan total fisik (stock) melalui transaksi terkunci di server. reserved_stock bersifat read-only.',
          icon: Icons.lock_outline_rounded,
          tone: AdminPillTone.teal,
        ),
        const SizedBox(height: 16),
        const AdminSectionHeader(
          icon: Icons.warehouse_outlined,
          title: 'Ringkasan stok produk',
          subtitle: 'Batas stok fisik, reservasi aktif, dan unit tersedia.',
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            _metricTile(
              'Stock saat ini',
              p.stock?.toString() ?? '—',
              icon: Icons.inventory_2_outlined,
              tint: AdminTokens.mintSoft,
              iconColor: AdminTokens.teal,
            ),
            _metricTile(
              'Reserved (read-only)',
              p.reservedStock?.toString() ?? '—',
              icon: Icons.lock_outline_rounded,
              tint: AdminTokens.warningBg,
              iconColor: AdminTokens.warningFg,
            ),
            _metricTile(
              'Stok tersedia',
              p.availableQuantity?.toString() ?? '—',
              icon: Icons.check_circle_outline_rounded,
              tint: AdminTokens.successBg,
              iconColor: AdminTokens.successFg,
            ),
          ],
        ),
        const SizedBox(height: 20),
        const Divider(height: 1, color: AdminTokens.border),
        const SizedBox(height: 16),
        const AdminSectionHeader(
          icon: Icons.tune_rounded,
          title: 'Parameter penyesuaian',
          subtitle:
              'Isi angka target fisik dan alasan singkat tanpa data pribadi.',
          tint: Color(0xFFE8F4FC),
          iconColor: Color(0xFF0369A1),
        ),
        const SizedBox(height: 14),
        const Text('Target stock baru', style: AdminTokens.labelStyle),
        const SizedBox(height: 6),
        TextField(
          key: const ValueKey('admin-stock-target'),
          controller: _targetController,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            hintText: 'Bilangan bulat ≥ 0',
            prefixIcon: Icon(
              Icons.pin_outlined,
              size: 18,
              color: AdminTokens.teal,
            ),
          ),
        ),
        const SizedBox(height: 14),
        const Text('Alasan penyesuaian', style: AdminTokens.labelStyle),
        const SizedBox(height: 6),
        DropdownButtonFormField<String>(
          initialValue: _reasonCategory,
          isExpanded: true,
          decoration: const InputDecoration(
            prefixIcon: Icon(
              Icons.assignment_outlined,
              size: 18,
              color: AdminTokens.teal,
            ),
          ),
          items: const [
            DropdownMenuItem(
              value: 'Stock opname',
              child: Text('Stock opname'),
            ),
            DropdownMenuItem(
              value: 'Barang masuk',
              child: Text('Barang masuk'),
            ),
            DropdownMenuItem(
              value: 'Barang rusak',
              child: Text('Barang rusak'),
            ),
            DropdownMenuItem(
              value: 'Koreksi input',
              child: Text('Koreksi input'),
            ),
          ],
          onChanged: (v) {
            if (v != null) setState(() => _reasonCategory = v);
          },
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _reasonController,
          maxLines: 2,
          decoration: const InputDecoration(
            hintText: 'Catatan opsional (tanpa PII)',
            prefixIcon: Padding(
              padding: EdgeInsets.only(bottom: 20),
              child: Icon(
                Icons.notes_rounded,
                size: 18,
                color: AdminTokens.subtle,
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        const Row(
          children: [
            Expanded(
              child: _ReadOnlyMeta(
                icon: Icons.history_rounded,
                label: 'Expected revision',
                value: '— (dari server)',
              ),
            ),
            SizedBox(width: 10),
            Expanded(
              child: _ReadOnlyMeta(
                icon: Icons.fingerprint_rounded,
                label: 'Idempotency key',
                value: '— (dibuat saat A3)',
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            onPressed: _checkLocal,
            icon: const Icon(Icons.fact_check_outlined, size: 18),
            label: const Text('Periksa batas lokal'),
          ),
        ),
        if (_validationMessage != null) ...[
          const SizedBox(height: 12),
          AdminNoticeBanner(
            title: _validationOk
                ? 'Pemeriksaan lokal lulus'
                : 'Belum dapat dilanjutkan',
            message: _validationMessage!,
            icon: _validationOk
                ? Icons.check_circle_outline_rounded
                : Icons.warning_amber_rounded,
            tone: _validationOk ? AdminPillTone.teal : AdminPillTone.warning,
          ),
        ],
      ],
    );
  }

  Widget _metricTile(
    String label,
    String value, {
    required IconData icon,
    required Color tint,
    required Color iconColor,
  }) {
    return Container(
      constraints: const BoxConstraints(minWidth: 148),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AdminTokens.surfaceMuted,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AdminTokens.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: tint,
              borderRadius: BorderRadius.circular(10),
            ),
            alignment: Alignment.center,
            child: Icon(icon, size: 18, color: iconColor),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: const TextStyle(
                  color: AdminTokens.muted,
                  fontSize: 11.5,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: const TextStyle(
                  color: AdminTokens.ink,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ReadOnlyMeta extends StatelessWidget {
  const _ReadOnlyMeta({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AdminTokens.surfaceMuted,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AdminTokens.border),
      ),
      child: Row(
        children: [
          Icon(icon, size: 16, color: AdminTokens.subtle),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    color: AdminTokens.muted,
                    fontSize: 11,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(
                    color: AdminTokens.inkSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
