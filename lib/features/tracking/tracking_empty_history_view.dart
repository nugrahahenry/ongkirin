import 'package:flutter/material.dart';

import '../../core/config/supabase_config.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/ongkirin_components.dart';

/// Empty-state view for tracking history modeled on Phase 3.6.4-B
/// (`state-tracking-empty-history-native.png` from Cross-Workstream Sync RC1).
///
/// Displays honest gate status when [SupabaseConfig.e8TrackingEnabled] is off,
/// and never fabricates shipments or courier timelines.
class TrackingEmptyHistoryView extends StatelessWidget {
  final String? actionLabel;
  final VoidCallback? onAction;

  const TrackingEmptyHistoryView({super.key, this.actionLabel, this.onAction});

  static const assetPath =
      'assets/states/state-tracking-empty-history-512.webp';

  @override
  Widget build(BuildContext context) {
    final gated = !SupabaseConfig.e8TrackingEnabled;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadii.card + 4),
        border: Border.all(color: const Color(0xFFE2ECE8)),
        boxShadow: [
          BoxShadow(
            color: AppColors.navy900.withAlpha(8),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(
              vertical: AppSpacing.md,
              horizontal: AppSpacing.lg,
            ),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [
                  Color(0xFFDFF4EC),
                  Color(0xFFF3FAF7),
                  Color(0xFFFFF8EC),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(AppRadii.card + 2),
              border: Border.all(color: const Color(0xFFCDE7DD)),
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 210),
                child: AspectRatio(
                  aspectRatio: 1,
                  child: Image.asset(
                    assetPath,
                    fit: BoxFit.contain,
                    semanticLabel:
                        'Rin dan Kardus Rin membuka buku riwayat pelacakan kosong',
                    errorBuilder: (_, _, _) => Container(
                      decoration: const BoxDecoration(
                        color: AppColors.mint,
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: const Icon(
                        Icons.menu_book_outlined,
                        color: AppColors.teal700,
                        size: 58,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          const Text(
            'Belum ada riwayat pelacakan',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.navy900,
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -.2,
            ),
          ),
          const SizedBox(height: AppSpacing.xs + 2),
          Text(
            gated
                ? 'Fitur lacak resi menunggu adapter kurir resmi yang terverifikasi. Build ini tidak menampilkan status pengiriman fiktif.'
                : 'Riwayat cek resi akan tersimpan di sini setelah kamu memeriksa nomor resi pertamamu.',
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.slate500, height: 1.45),
          ),
          if (gated) ...[
            const SizedBox(height: AppSpacing.md),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: AppColors.slate50,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: AppColors.slate200),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.lock_outline_rounded,
                    size: 14,
                    color: AppColors.slate500,
                  ),
                  SizedBox(width: 5),
                  Flexible(
                    child: Text(
                      'Menunggu adapter kurir resmi',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AppColors.slate500,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (onAction != null && actionLabel != null) ...[
            const SizedBox(height: AppSpacing.lg),
            PrimaryAction(
              label: actionLabel!,
              icon: Icons.arrow_back_rounded,
              onPressed: onAction,
            ),
          ],
        ],
      ),
    );
  }
}
