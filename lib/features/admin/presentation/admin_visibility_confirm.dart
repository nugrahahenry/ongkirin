import 'package:flutter/material.dart';

import 'admin_preview_state.dart';
import 'admin_preview_widgets.dart';
import 'admin_tokens.dart';

/// Destructive/visibility confirmation preview (`ADM-ACTIVE`).
///
/// Never performs hard delete, never cancels orders, and never releases held
/// reservations. Server confirm button stays disabled until stage A3.
Future<void> showAdminVisibilityConfirmDialog({
  required BuildContext context,
  required AdminReferenceProduct product,
}) {
  final isCurrentlyActive = product.isActive == true;
  final actionWord = isCurrentlyActive ? 'Arsipkan' : 'Ubah status';
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text('$actionWord ${product.name}? (preview)'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AdminNoticeBanner(
              title: 'Tidak ada penghapusan permanen',
              message:
                  'Mengarsipkan produk (${product.sku}) tidak menghapus riwayat pesanan, harga snapshot, maupun reservasi aktif yang sedang berjalan.',
              icon: Icons.archive_outlined,
              tone: AdminPillTone.warning,
            ),
            const SizedBox(height: 12),
            Text(
              'Status saat ini: ${product.isActive == null
                  ? "Belum diketahui"
                  : product.isActive!
                  ? "Aktif"
                  : "Arsip"}.\nOperasi server ADM-ACTIVE masih dinonaktifkan pada tahap A0.',
              style: const TextStyle(
                color: AdminTokens.muted,
                fontSize: 13,
                height: 1.45,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: const Text('Batal'),
        ),
        Tooltip(
          message: 'Menunggu persetujuan kontrak mutasi A3.',
          child: FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AdminTokens.dangerFg,
            ),
            onPressed: null,
            child: Text('$actionWord · menunggu A3'),
          ),
        ),
      ],
    ),
  );
}
