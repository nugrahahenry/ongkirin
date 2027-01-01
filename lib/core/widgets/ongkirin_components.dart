import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_tokens.dart';
import 'asset_artwork.dart';
import 'ongkirin_refresh.dart';
import 'brand_logo.dart';

class OngkirinHeader extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final String? subtitle;
  final IconData? leadingIcon;
  final Color? leadingIconColor;
  final Widget? titleWidget;
  final List<Widget> actions;
  final VoidCallback? onBack;
  final bool light;
  final String? backgroundAsset;

  const OngkirinHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.leadingIcon,
    this.leadingIconColor,
    this.titleWidget,
    this.actions = const [],
    this.onBack,
    this.light = false,
    this.backgroundAsset,
  });

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight + 6);

  Widget _buildDefaultTitle() {
    if (leadingIcon == null && subtitle == null) {
      return Text(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: light ? AppColors.navy900 : Colors.white,
          fontSize: 17.5,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.25,
        ),
      );
    }
    final accent = leadingIconColor ?? AppColors.teal700;
    return Row(
      children: [
        if (leadingIcon != null) ...[
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: light
                  ? Colors.white.withAlpha(235)
                  : Colors.white.withAlpha(32),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: light
                    ? const Color(0xFFC8E7DC)
                    : Colors.white.withAlpha(56),
              ),
              boxShadow: light
                  ? [
                      BoxShadow(
                        color: AppColors.teal700.withAlpha(18),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ]
                  : const [],
            ),
            alignment: Alignment.center,
            child: Icon(
              leadingIcon,
              size: 19,
              color: light ? accent : Colors.white,
            ),
          ),
          const SizedBox(width: 10),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: light ? AppColors.navy900 : Colors.white,
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800,
                  height: 1.12,
                  letterSpacing: -0.25,
                ),
              ),
              if (subtitle != null)
                Text(
                  subtitle!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: light ? AppColors.slate500 : const Color(0xFFD5F1E7),
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    height: 1.18,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final motif = backgroundAsset;
    return AppBar(
      toolbarHeight: preferredSize.height,
      title: titleWidget ?? _buildDefaultTitle(),
      leading: onBack == null
          ? null
          : IconButton(
              tooltip: 'Kembali',
              onPressed: onBack,
              icon: const Icon(Icons.arrow_back_rounded),
            ),
      actions: actions,
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      foregroundColor: light ? AppColors.navy900 : Colors.white,
      flexibleSpace: DecoratedBox(
        decoration: BoxDecoration(
          gradient: light
              ? const LinearGradient(
                  colors: [
                    Color(0xFFD5F1E7),
                    Color(0xFFEAF7F2),
                    Color(0xFFF6FCFA),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                )
              : const LinearGradient(
                  colors: [
                    Color(0xFF0F172A),
                    Color(0xFF0D3B49),
                    Color(0xFF0F766E),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
          border: Border(
            bottom: BorderSide(
              color: light
                  ? const Color(0xFFD3E9E1)
                  : Colors.white.withAlpha(24),
            ),
          ),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (motif != null)
              IgnorePointer(
                child: Opacity(
                  opacity: light ? .34 : .16,
                  child: Image.asset(
                    motif,
                    fit: BoxFit.cover,
                    alignment: Alignment.topRight,
                    excludeFromSemantics: true,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Elevated soft-white icon pill used inside light Ongkirin gradient headers.
class HeaderPillAction extends StatefulWidget {
  final String tooltip;
  final IconData icon;
  final VoidCallback? onPressed;
  final int badgeCount;
  final bool spinning;

  const HeaderPillAction({
    super.key,
    required this.tooltip,
    required this.icon,
    this.onPressed,
    this.badgeCount = 0,
    this.spinning = false,
  });

  @override
  State<HeaderPillAction> createState() => _HeaderPillActionState();
}

class _HeaderPillActionState extends State<HeaderPillAction>
    with RefreshSpinPulse<HeaderPillAction> {
  bool get _isRefreshIcon =>
      widget.spinning ||
      widget.icon == Icons.refresh_rounded ||
      widget.icon == Icons.refresh ||
      widget.icon == Icons.sync_rounded ||
      widget.icon == Icons.sync;

  void _handleTap() {
    final cb = widget.onPressed;
    if (cb == null) return;
    if (_isRefreshIcon) triggerRefreshPulse();
    cb();
  }

  @override
  Widget build(BuildContext context) {
    final rawIcon = _isRefreshIcon
        ? SpinningRefreshIcon(
            icon: widget.icon,
            size: 21,
            color: AppColors.navy900,
            spinning: widget.spinning || isSpinPulseActive,
          )
        : Icon(widget.icon, size: 21, color: AppColors.navy900);
    final glyph = widget.badgeCount > 0
        ? Badge(
            label: Text('${widget.badgeCount}'),
            backgroundColor: AppColors.teal700,
            textColor: Colors.white,
            child: rawIcon,
          )
        : rawIcon;
    return Padding(
      padding: const EdgeInsets.only(left: 6),
      child: Center(
        child: Material(
          color: Colors.white.withAlpha(232),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(13),
            side: const BorderSide(color: Color(0xFFD7EAE3)),
          ),
          elevation: 0,
          child: InkWell(
            onTap: widget.onPressed == null ? null : _handleTap,
            borderRadius: BorderRadius.circular(13),
            child: Tooltip(
              message: widget.tooltip,
              child: SizedBox(
                width: 40,
                height: 40,
                child: Center(child: glyph),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Canonical pastel surface gradients shared by Home and Toko category tiles
/// so the colored container accounts for ~75-80% of every tile.
LinearGradient ongkirinCategoryGradient(String slug) {
  final normalized = slug.trim().toLowerCase().replaceAll('_', '-');
  final pair = switch (normalized) {
    'kemasan' => const (Color(0xFFFFF3DF), Color(0xFFFFE5BE)),
    'pelindung' => const (Color(0xFFE8F6FC), Color(0xFFCDE9F7)),
    'perekat' => const (Color(0xFFFFF2D8), Color(0xFFFCE2B6)),
    'alat-seller' ||
    'alat seller' => const (Color(0xFFE5F7F2), Color(0xFFC9ECE3)),
    'branding' ||
    'label-branding' => const (Color(0xFFF5ECFF), Color(0xFFE6D5FC)),
    'hadiah' || 'gift-hampers' => const (Color(0xFFFFECEF), Color(0xFFFFD5DE)),
    'bundling' ||
    'paket-bundling' => const (Color(0xFFFFF2DC), Color(0xFFFCE2BE)),
    _ => const (Color(0xFFE4F5EF), Color(0xFFCDEBE1)),
  };
  return LinearGradient(
    colors: [pair.$1, pair.$2],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}

Color ongkirinCategoryAccent(String slug) {
  final normalized = slug.trim().toLowerCase().replaceAll('_', '-');
  return switch (normalized) {
    'kemasan' => const Color(0xFFD97706),
    'pelindung' => const Color(0xFF0284C7),
    'perekat' => const Color(0xFFB45309),
    'alat-seller' || 'alat seller' => AppColors.teal700,
    'branding' || 'label-branding' => const Color(0xFF7C3AED),
    'hadiah' || 'gift-hampers' => const Color(0xFFE11D48),
    'bundling' || 'paket-bundling' => const Color(0xFFC2410C),
    _ => AppColors.teal700,
  };
}

String? ongkirinCategoryAsset(String slug) {
  final normalized = slug.trim().toLowerCase().replaceAll('_', '-');
  return switch (normalized) {
    'kemasan' => 'assets/category_icons/ic-commerce-packaging-128.webp',
    'pelindung' => 'assets/category_icons/ic-commerce-protection-128.webp',
    'perekat' => 'assets/category_icons/ic-commerce-adhesives-128.webp',
    'alat-seller' ||
    'alat seller' => 'assets/category_icons/ic-commerce-seller-tools-128.webp',
    'branding' ||
    'label-branding' => 'assets/category_icons/ic-commerce-branding-128.webp',
    'hadiah' ||
    'gift-hampers' => 'assets/category_icons/ic-commerce-gift-128.webp',
    'bundling' ||
    'paket-bundling' => 'assets/category_icons/ic-commerce-bundles-128.webp',
    _ => null,
  };
}

IconData ongkirinCategoryIcon(String slug) {
  final normalized = slug.trim().toLowerCase().replaceAll('_', '-');
  return switch (normalized) {
    'kemasan' => Icons.inventory_2_outlined,
    'pelindung' => Icons.shield_outlined,
    'perekat' => Icons.link_rounded,
    'alat-seller' || 'alat seller' => Icons.print_outlined,
    'branding' || 'label-branding' => Icons.sell_outlined,
    'hadiah' || 'gift-hampers' => Icons.redeem_outlined,
    'bundling' || 'paket-bundling' => Icons.all_inbox_outlined,
    '' => Icons.grid_view_rounded,
    _ => Icons.category_outlined,
  };
}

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
    return BrandLogo(
      variant: showWordmark
          ? BrandLogoVariant.horizontal
          : BrandLogoVariant.mark,
      width: showWordmark ? (compact ? 140 : 174) : (compact ? 34 : 42),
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

/// One hit target for the illustration and its label, even at large text sizes.
class OngkirinCategoryTile extends StatelessWidget {
  const OngkirinCategoryTile({
    super.key,
    required this.category,
    required this.onTap,
    this.selected,
  });

  final OngkirinCategoryShortcut category;
  final VoidCallback onTap;
  final bool? selected;

  @override
  Widget build(BuildContext context) {
    final asset = ongkirinCategoryAsset(category.slug);
    final active = selected == true;
    final radius = BorderRadius.circular(AppRadii.input);
    final fallback = Icon(
      category.icon,
      color: ongkirinCategoryAccent(category.slug),
      size: 28,
    );
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: Column(
            children: [
              Ink(
                height: 48,
                width: double.infinity,
                decoration: BoxDecoration(
                  gradient: ongkirinCategoryGradient(category.slug),
                  borderRadius: radius,
                  border: active
                      ? Border.all(color: AppColors.teal700, width: 2)
                      : null,
                ),
                child: ExcludeSemantics(
                  child: asset == null
                      ? fallback
                      : Image.asset(
                          asset,
                          fit: BoxFit.contain,
                          errorBuilder: (_, _, _) => fallback,
                        ),
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                category.label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: active ? AppColors.teal700 : AppColors.navy900,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  height: 1.25,
                ),
              ),
            ],
          ),
        ),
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
    final button = ConstrainedBox(
      constraints: const BoxConstraints(
        minWidth: double.infinity,
        minHeight: AppSizes.primaryActionMinHeight,
      ),
      child: FilledButton.icon(
        onPressed: busy ? null : onPressed,
        icon: busy
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Icon(icon ?? Icons.arrow_forward_rounded),
        label: Text(busy ? '$label...' : label, textAlign: TextAlign.center),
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

class FeatureUnavailablePanel extends StatefulWidget {
  final String title;
  final String message;

  const FeatureUnavailablePanel({
    super.key,
    required this.title,
    required this.message,
  });

  @override
  State<FeatureUnavailablePanel> createState() =>
      _FeatureUnavailablePanelState();
}

class _FeatureUnavailablePanelState extends State<FeatureUnavailablePanel>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _pulse.stop();
      _pulse.value = 0;
    } else if (!_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: reduced ? 1 : 0, end: 1),
      duration: Duration(milliseconds: reduced ? 0 : 280),
      curve: Curves.easeOutCubic,
      builder: (_, value, child) => Opacity(
        opacity: value,
        child: Transform.translate(
          offset: Offset(0, (1 - value) * 10),
          child: child,
        ),
      ),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(AppSpacing.xl),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFFFFFFFF), Color(0xFFF3FAF7)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
          borderRadius: BorderRadius.circular(AppRadii.card + 4),
          border: Border.all(color: const Color(0xFFD5E8E1)),
          boxShadow: [
            BoxShadow(
              color: AppColors.teal700.withAlpha(14),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedBuilder(
              animation: _pulse,
              builder: (_, child) {
                final t = Curves.easeInOut.transform(_pulse.value);
                return Transform.scale(
                  scale: 1 + t * 0.06,
                  child: Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      color: AppColors.mint,
                      borderRadius: BorderRadius.circular(18),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.teal700.withAlpha(
                            (22 + t * 28).round(),
                          ),
                          blurRadius: 14 + t * 10,
                          spreadRadius: t * 2,
                        ),
                      ],
                    ),
                    alignment: Alignment.center,
                    child: child,
                  ),
                );
              },
              child: const Icon(
                Icons.cloud_sync_outlined,
                size: 30,
                color: AppColors.teal700,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              widget.title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppColors.navy900,
                letterSpacing: -0.2,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Text(
                widget.message,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.slate500,
                  height: 1.45,
                  fontSize: 13.5,
                ),
              ),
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
  final String? artworkAsset;
  final String? artworkLabel;
  final VoidCallback? onAction;
  final String actionLabel;

  const EmptyState({
    super.key,
    required this.title,
    required this.message,
    this.icon = Icons.inbox_outlined,
    this.artworkAsset,
    this.artworkLabel,
    this.onAction,
    this.actionLabel = 'Coba lagi',
  });

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final showArt = artworkAsset != null && scale < 1.8;
    final reduced = MediaQuery.disableAnimationsOf(context);
    final card = Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          children: [
            if (showArt)
              SizedBox(
                width: 128,
                height: 128,
                child: AssetArtwork(
                  assetPath: artworkAsset,
                  semanticLabel: artworkLabel ?? title,
                  fit: BoxFit.contain,
                  fallbackBuilder: (_) =>
                      Icon(icon, size: 42, color: AppColors.slate500),
                ),
              )
            else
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
              if (actionLabel.toLowerCase().contains('coba') ||
                  actionLabel.toLowerCase().contains('muat'))
                AnimatedRefreshButton(onPressed: onAction, label: actionLabel)
              else
                OutlinedButton(onPressed: onAction, child: Text(actionLabel)),
            ],
          ],
        ),
      ),
    );
    if (reduced) return card;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) => Opacity(
        opacity: value,
        child: Transform.translate(
          offset: Offset(0, (1 - value) * 10),
          child: child,
        ),
      ),
      child: card,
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
            Flexible(
              child: Text(
                label,
                style: TextStyle(color: color, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
