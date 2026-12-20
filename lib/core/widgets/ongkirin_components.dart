import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_tokens.dart';

class OngkirinHeader extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final List<Widget> actions;
  final VoidCallback? onBack;
  final bool light;

  const OngkirinHeader({
    super.key,
    required this.title,
    this.actions = const [],
    this.onBack,
    this.light = false,
  });

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      title: Text(title),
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
    return Semantics(
      label: '$label. $disabledReason',
      child: button,
    );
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
