import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_tokens.dart';

class OngkirinHeader extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final Widget? titleWidget;
  final List<Widget> actions;
  final VoidCallback? onBack;
  final bool light;

  const OngkirinHeader({
    super.key,
    required this.title,
    this.titleWidget,
    this.actions = const [],
    this.onBack,
    this.light = false,
  });

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      title: titleWidget ?? Text(title),
      leading: onBack == null
          ? null
          : IconButton(
              tooltip: 'Kembali',
              onPressed: onBack,
              icon: const Icon(Icons.arrow_back_rounded),
            ),
      actions: actions,
      backgroundColor: light ? AppColors.mint : AppColors.navy900,
      foregroundColor: light ? AppColors.navy900 : Colors.white,
    );
  }
}

/// A compact code-built fallback for the approved Ongkirin wordmark.
///
/// The creative handoff intentionally ships visual reference boards instead of
/// a runtime logo asset. This keeps the demo branded without treating a board
/// screenshot as production artwork.
class OngkirinBrandMark extends StatelessWidget {
  final bool compact;
  final bool showWordmark;

  const OngkirinBrandMark({
    super.key,
    this.compact = false,
    this.showWordmark = true,
  });

  @override
  Widget build(BuildContext context) {
    final iconSize = compact ? 30.0 : 38.0;
    return Semantics(
      label: 'Ongkirin',
      image: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: iconSize,
            height: iconSize,
            decoration: BoxDecoration(
              color: AppColors.teal700,
              borderRadius: BorderRadius.circular(compact ? 10 : 12),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Icon(
                  Icons.inventory_2_rounded,
                  size: iconSize * .62,
                  color: Colors.white,
                ),
                Positioned(
                  right: iconSize * .12,
                  top: iconSize * .1,
                  child: Container(
                    width: iconSize * .22,
                    height: iconSize * .22,
                    decoration: const BoxDecoration(
                      color: AppColors.amber500,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (showWordmark) ...[
            SizedBox(width: compact ? 8 : 10),
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'ONGKIRIN',
                  style: TextStyle(
                    color: AppColors.navy900,
                    fontSize: compact ? 15 : 19,
                    fontWeight: FontWeight.w900,
                    letterSpacing: compact ? .3 : .5,
                    height: 1,
                  ),
                ),
                const SizedBox(height: 4),
                Container(
                  width: compact ? 44 : 62,
                  height: 3,
                  decoration: BoxDecoration(
                    color: AppColors.amber500,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class OngkirinParcelIllustration extends StatelessWidget {
  final bool compact;

  const OngkirinParcelIllustration({super.key, this.compact = false});

  @override
  Widget build(BuildContext context) {
    final size = compact ? 112.0 : 148.0;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          Positioned(
            bottom: 5,
            child: Container(
              width: size * .78,
              height: size * .42,
              decoration: BoxDecoration(
                color: AppColors.teal500.withAlpha(34),
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ),
          Positioned(
            left: size * .1,
            top: size * .08,
            child: Container(
              width: size * .76,
              height: size * .76,
              decoration: BoxDecoration(
                color: Colors.white.withAlpha(160),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white.withAlpha(220)),
              ),
            ),
          ),
          Positioned(
            bottom: size * .16,
            child: Transform.rotate(
              angle: -.05,
              child: Container(
                width: size * .5,
                height: size * .4,
                decoration: BoxDecoration(
                  color: AppColors.amber500,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.navy900.withAlpha(22),
                      blurRadius: 12,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.inventory_2_rounded,
                  color: AppColors.navy900,
                  size: 34,
                ),
              ),
            ),
          ),
          Positioned(
            right: size * .02,
            top: size * .02,
            child: Icon(
              Icons.location_on_rounded,
              color: AppColors.teal700,
              size: size * .26,
            ),
          ),
          Positioned(
            left: size * .02,
            top: size * .35,
            child: Icon(
              Icons.local_shipping_rounded,
              color: AppColors.teal700,
              size: size * .22,
            ),
          ),
        ],
      ),
    );
  }
}

class OngkirinCategoryShortcut {
  final String label;
  final String slug;
  final IconData icon;
  final Color tint;

  const OngkirinCategoryShortcut({
    required this.label,
    required this.slug,
    required this.icon,
    required this.tint,
  });
}

const ongkirinDefaultCategoryShortcuts = <OngkirinCategoryShortcut>[
  OngkirinCategoryShortcut(
    label: 'Kemasan',
    slug: 'kemasan',
    icon: Icons.inventory_2_outlined,
    tint: Color(0xFFFFF2DF),
  ),
  OngkirinCategoryShortcut(
    label: 'Pelindung',
    slug: 'pelindung',
    icon: Icons.shield_outlined,
    tint: Color(0xFFE7F5FA),
  ),
  OngkirinCategoryShortcut(
    label: 'Perekat',
    slug: 'perekat',
    icon: Icons.link_rounded,
    tint: Color(0xFFFFF0DD),
  ),
  OngkirinCategoryShortcut(
    label: 'Alat Seller',
    slug: 'alat-seller',
    icon: Icons.print_outlined,
    tint: Color(0xFFE8F6F4),
  ),
  OngkirinCategoryShortcut(
    label: 'Branding',
    slug: 'label-branding',
    icon: Icons.sell_outlined,
    tint: Color(0xFFF6ECFF),
  ),
  OngkirinCategoryShortcut(
    label: 'Hadiah',
    slug: 'gift-hampers',
    icon: Icons.redeem_outlined,
    tint: Color(0xFFFFEDEF),
  ),
  OngkirinCategoryShortcut(
    label: 'Bundling',
    slug: 'paket-bundling',
    icon: Icons.all_inbox_outlined,
    tint: Color(0xFFFFF2DF),
  ),
];

class PrimaryAction extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool busy;
  final String? disabledReason;
  final IconData? icon;

  const PrimaryAction({
    super.key,
    required this.label,
    required this.onPressed,
    this.busy = false,
    this.disabledReason,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final button = SizedBox(
      width: double.infinity,
      height: AppSizes.primaryActionMinHeight,
      child: FilledButton.icon(
        onPressed: busy ? null : onPressed,
        icon: busy
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Icon(icon ?? Icons.arrow_forward_rounded),
        label: Text(busy ? '$label...' : label),
      ),
    );
    if (disabledReason == null || onPressed != null) return button;
    return Semantics(label: '$label. $disabledReason', child: button);
  }
}

class AuthRequiredPanel extends StatelessWidget {
  final String title;
  final String message;
  final VoidCallback onSignIn;

  const AuthRequiredPanel({
    super.key,
    required this.title,
    required this.message,
    required this.onSignIn,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          children: [
            const Icon(
              Icons.lock_outline_rounded,
              size: 44,
              color: AppColors.teal700,
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.slate500, height: 1.4),
            ),
            const SizedBox(height: AppSpacing.lg),
            PrimaryAction(
              label: 'Masuk atau daftar',
              onPressed: onSignIn,
              icon: Icons.login_rounded,
            ),
          ],
        ),
      ),
    );
  }
}

class FeatureUnavailablePanel extends StatelessWidget {
  final String title;
  final String message;

  const FeatureUnavailablePanel({
    super.key,
    required this.title,
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          children: [
            const Icon(
              Icons.hourglass_empty_rounded,
              size: 42,
              color: AppColors.slate500,
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.slate500, height: 1.4),
            ),
          ],
        ),
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  final String title;
  final String message;
  final IconData icon;
  final VoidCallback? onAction;
  final String actionLabel;

  const EmptyState({
    super.key,
    required this.title,
    required this.message,
    this.icon = Icons.inbox_outlined,
    this.onAction,
    this.actionLabel = 'Coba lagi',
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          children: [
            Icon(icon, size: 42, color: AppColors.slate500),
            const SizedBox(height: AppSpacing.md),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.slate500, height: 1.4),
            ),
            if (onAction != null) ...[
              const SizedBox(height: AppSpacing.lg),
              OutlinedButton(onPressed: onAction, child: Text(actionLabel)),
            ],
          ],
        ),
      ),
    );
  }
}

class OrderStatusChip extends StatelessWidget {
  final String status;
  final String paymentStatus;

  const OrderStatusChip({
    super.key,
    required this.status,
    required this.paymentStatus,
  });

  @override
  Widget build(BuildContext context) {
    final normalizedPayment = paymentStatus.trim().toLowerCase();
    final normalizedStatus = status.trim().toLowerCase();
    final isPaid = normalizedPayment == 'paid';
    final isCancelled = normalizedStatus == 'cancelled';
    final isPending = normalizedPayment == 'pending';
    final color = isCancelled
        ? AppColors.error
        : isPaid
        ? AppColors.success
        : isPending
        ? AppColors.warning
        : AppColors.slate500;
    final background = isCancelled
        ? AppColors.error.withAlpha(24)
        : isPaid
        ? AppColors.successSurface
        : isPending
        ? AppColors.warningSurface
        : AppColors.slate200;
    final label = isCancelled
        ? 'Dibatalkan'
        : isPaid
        ? 'Pembayaran terverifikasi'
        : isPending
        ? 'Menunggu pembayaran'
        : 'Status belum diketahui';
    final icon = isCancelled
        ? Icons.cancel_outlined
        : isPaid
        ? Icons.verified_outlined
        : isPending
        ? Icons.schedule_rounded
        : Icons.help_outline_rounded;
    return Semantics(
      label: label,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: color),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(color: color, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }
}
