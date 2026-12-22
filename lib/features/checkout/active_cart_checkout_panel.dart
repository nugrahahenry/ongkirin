import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';

class ActiveCartCheckoutPanel extends StatelessWidget {
  final VoidCallback? onOpenOrders;

  const ActiveCartCheckoutPanel({super.key, this.onOpenOrders});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.warningSurface, Color(0xFFFFF8E8)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(AppRadii.card + 2),
        border: Border.all(color: AppColors.amber500.withAlpha(115)),
        boxShadow: [
          BoxShadow(
            color: AppColors.amber500.withAlpha(24),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: AppColors.amber500.withAlpha(42),
                  borderRadius: BorderRadius.circular(11),
                ),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.schedule_rounded,
                  color: Color(0xFFA16207),
                  size: 21,
                ),
              ),
              const SizedBox(width: AppSpacing.sm + 2),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Ada pesanan cart yang masih menunggu pembayaran.',
                      style: TextStyle(
                        color: Color(0xFF854D0E),
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        height: 1.3,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Lanjutkan pesanan pending dari menu Pesanan. Checkout baru ditahan agar stok dan klaim cart tidak dibuat dua kali.',
                      style: TextStyle(
                        color: Color(0xFF92400E),
                        fontSize: 13,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (onOpenOrders != null) ...[
            const SizedBox(height: AppSpacing.md),
            ConstrainedBox(
              constraints: const BoxConstraints(
                minWidth: double.infinity,
                minHeight: AppSizes.primaryActionMinHeight,
              ),
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF92400E),
                  foregroundColor: Colors.white,
                ),
                onPressed: onOpenOrders,
                icon: const Icon(Icons.receipt_long_outlined, size: 19),
                label: const Text('Buka pesanan pending'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
