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
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: AdminTokens.warningBg,
              borderRadius: BorderRadius.circular(11),
            ),
            alignment: Alignment.center,
            child: const Icon(
              Icons.archive_outlined,
              size: 20,
              color: AdminTokens.warningFg,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              '$actionWord ${product.name}? (preview)',
              style: const TextStyle(
                color: AdminTokens.ink,
                fontSize: 17,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.2,
              ),
            ),
          ),
        ],
      ),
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
              icon: Icons.shield_outlined,
              tone: AdminPillTone.warning,
            ),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.info_outline_rounded,
                  size: 16,
                  color: AdminTokens.subtle,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Status saat ini: ${product.isActive == null
                        ? "Belum diketahui"
                        : product.isActive!
                        ? "Aktif"
                        : "Arsip"}. Perubahan status produk ke server baru akan aktif pada tahap A3.',
                    style: const TextStyle(
                      color: AdminTokens.muted,
                      fontSize: 13,
                      height: 1.45,
                    ),
                  ),
                ),
              ],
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
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: AdminTokens.dangerFg,
            ),
            onPressed: null,
            icon: const Icon(Icons.lock_outline_rounded, size: 16),
            label: Text('$actionWord · menunggu A3'),
          ),
        ),
      ],
    ),
  );
}
