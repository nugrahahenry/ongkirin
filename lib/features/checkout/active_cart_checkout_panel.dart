import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';

class ActiveCartCheckoutPanel extends StatelessWidget {
  final VoidCallback? onOpenOrders;

  const ActiveCartCheckoutPanel({super.key, this.onOpenOrders});

  @override
  Widget build(BuildContext context) {
    return Card(
      color: AppColors.warningSurface,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.schedule_rounded, color: AppColors.warning),
                SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    'Ada pesanan cart yang masih menunggu pembayaran.',
                    style: TextStyle(
                      color: Color(0xFF854D0E),
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            const Text(
              'Lanjutkan pesanan pending dari menu Pesanan. Checkout baru ditahan agar stok dan klaim cart tidak dibuat dua kali.',
              style: TextStyle(color: Color(0xFF854D0E), height: 1.4),
            ),
            if (onOpenOrders != null) ...[
              const SizedBox(height: AppSpacing.md),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: onOpenOrders,
                  icon: const Icon(Icons.receipt_long_outlined),
                  label: const Text('Buka pesanan pending'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
