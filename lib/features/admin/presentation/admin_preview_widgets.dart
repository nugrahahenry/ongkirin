import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/widgets/ongkirin_skeleton.dart';
import 'admin_preview_state.dart';
import 'admin_tokens.dart';

/// Gentle staggered fade + upward slide entrance animation (respects reduced motion).
class AdminEntrance extends StatefulWidget {
  const AdminEntrance({
    super.key,
    required this.child,
    this.delayMs = 0,
    this.offsetY = 12,
  });

  final Widget child;
  final int delayMs;
  final double offsetY;

  @override
  State<AdminEntrance> createState() => _AdminEntranceState();
}

class _AdminEntranceState extends State<AdminEntrance> {
  bool _visible = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    if (widget.delayMs <= 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _visible = true);
      });
    } else {
      _timer = Timer(Duration(milliseconds: widget.delayMs), () {
        if (mounted) setState(() => _visible = true);
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    if (reduced) return widget.child;
    return AnimatedOpacity(
      opacity: _visible ? 1 : 0,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
      child: AnimatedSlide(
        offset: _visible ? Offset.zero : Offset(0, widget.offsetY / 240),
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}

/// Interactive hover-elevated card for desktop pointers.
class AdminHoverCard extends StatefulWidget {
  const AdminHoverCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.borderRadius = AdminTokens.cardRadius,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double borderRadius;

  @override
  State<AdminHoverCard> createState() => _AdminHoverCardState();
}

class _AdminHoverCardState extends State<AdminHoverCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: reduced ? Duration.zero : const Duration(milliseconds: 170),
        curve: Curves.easeOutCubic,
        width: double.infinity,
        padding: widget.padding,
        transform: (!reduced && _hovered)
            ? Matrix4.translationValues(0, -2, 0)
            : Matrix4.identity(),
        decoration: BoxDecoration(
          color: AdminTokens.surface,
          borderRadius: BorderRadius.circular(widget.borderRadius),
          border: Border.all(
            color: _hovered ? AdminTokens.mintBorder : AdminTokens.border,
          ),
          boxShadow: _hovered
              ? const [
                  BoxShadow(
                    color: Color(0x140F766E),
                    blurRadius: 16,
                    offset: Offset(0, 6),
                  ),
                ]
              : const [],
        ),
        child: widget.child,
      ),
    );
  }
}

/// Subtle breathing badge used inside state panels so empty/error/denied feel alive.
class _AnimatedStateBadge extends StatefulWidget {
  const _AnimatedStateBadge({
    required this.icon,
    required this.tint,
    required this.fg,
  });

  final IconData icon;
  final Color tint;
  final Color fg;

  @override
  State<_AnimatedStateBadge> createState() => _AnimatedStateBadgeState();
}

class _AnimatedStateBadgeState extends State<_AnimatedStateBadge>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1900),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
      _controller.value = 0;
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (_, child) {
        final t = Curves.easeInOut.transform(_controller.value);
        return Transform.scale(
          scale: 1 + (t * 0.06),
          child: Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: widget.tint,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: widget.fg.withAlpha((18 + t * 28).round()),
                  blurRadius: 12 + t * 10,
                  spreadRadius: t * 2,
                ),
              ],
            ),
            alignment: Alignment.center,
            child: child,
          ),
        );
      },
      child: Icon(widget.icon, size: 28, color: widget.fg),
    );
  }
}

enum AdminPillTone { neutral, teal, warning, info, success, danger }

/// Status pill with leading dot + text label (never relies on color alone).
class AdminStatusPill extends StatelessWidget {
  const AdminStatusPill({
    super.key,
    required this.label,
    this.tone = AdminPillTone.neutral,
    this.compact = false,
  });

  final String label;
  final AdminPillTone tone;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, dot) = switch (tone) {
      AdminPillTone.teal => (
        AdminTokens.mintSoft,
        AdminTokens.tealDark,
        AdminTokens.teal,
      ),
      AdminPillTone.warning => (
        AdminTokens.warningBg,
        AdminTokens.warningFg,
        AdminTokens.warningDot,
      ),
      AdminPillTone.info => (
        AdminTokens.infoBg,
        AdminTokens.infoFg,
        AdminTokens.infoDot,
      ),
      AdminPillTone.success => (
        AdminTokens.successBg,
        AdminTokens.successFg,
        AdminTokens.successDot,
      ),
      AdminPillTone.danger => (
        AdminTokens.dangerBg,
        AdminTokens.dangerFg,
        AdminTokens.dangerDot,
      ),
      AdminPillTone.neutral => (
        AdminTokens.neutralBg,
        AdminTokens.neutralFg,
        AdminTokens.neutralDot,
      ),
    };
    return Semantics(
      label: label,
      excludeSemantics: true,
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 8 : 10,
          vertical: compact ? 3 : 5,
        ),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: dot.withAlpha(45)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                style: TextStyle(
                  color: fg,
                  fontSize: compact ? 11.5 : 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Subtle outlined operational notice banner matching AD-03 green/amber strips.
class AdminNoticeBanner extends StatelessWidget {
  const AdminNoticeBanner({
    super.key,
    required this.title,
    required this.message,
    this.icon = Icons.verified_user_outlined,
    this.tone = AdminPillTone.teal,
  });

  final String title;
  final String message;
  final IconData icon;
  final AdminPillTone tone;

  @override
  Widget build(BuildContext context) {
    final (bg, border, fg) = switch (tone) {
      AdminPillTone.warning => (
        AdminTokens.warningBg,
        const Color(0xFFF5D8A8),
        AdminTokens.warningFg,
      ),
      AdminPillTone.danger => (
        AdminTokens.dangerBg,
        const Color(0xFFF3C6C6),
        AdminTokens.dangerFg,
      ),
      _ => (AdminTokens.mintSoft, AdminTokens.mintBorder, AdminTokens.tealDark),
    };
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(icon, size: 19, color: fg),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: fg,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  message,
                  style: const TextStyle(
                    color: AdminTokens.inkSecondary,
                    fontSize: 13.5,
                    height: 1.45,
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

/// White bordered panel container used across all five admin pages.
class AdminCard extends StatelessWidget {
  const AdminCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: AdminTokens.surface,
        borderRadius: BorderRadius.circular(AdminTokens.cardRadius),
        border: Border.all(color: AdminTokens.border),
        boxShadow: const [
          BoxShadow(
            color: Color(0x080F172A),
            blurRadius: 12,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: child,
    );
  }
}

/// Shared friendly page heading with icon badge, eyebrow label, title, subtitle,
/// Branded subtle gradient hero card with icon badge, eyebrow, title, subtitle,
/// optional decorative brand motif, and optional trailing action button.
class AdminPageHeading extends StatelessWidget {
  const AdminPageHeading({
    super.key,
    required this.eyebrow,
    required this.title,
    required this.subtitle,
    required this.icon,
    this.trailing,
    this.gradient,
    this.borderColor,
    this.motifAsset = 'assets/brand/motifs/brand-bg-header-wave-mint.png',
  });

  final String eyebrow;
  final String title;
  final String subtitle;
  final IconData icon;
  final Widget? trailing;
  final Gradient? gradient;
  final Color? borderColor;
  final String? motifAsset;

  @override
  Widget build(BuildContext context) {
    final titleBlock = Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: Colors.white.withAlpha(224),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: (borderColor ?? AdminTokens.mintBorder).withAlpha(220),
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x140F766E),
                blurRadius: 10,
                offset: Offset(0, 4),
              ),
            ],
          ),
          alignment: Alignment.center,
          child: Icon(icon, size: 24, color: AdminTokens.tealDark),
        ),
        const SizedBox(width: 14),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(eyebrow.toUpperCase(), style: AdminTokens.eyebrowStyle),
              const SizedBox(height: 2),
              Text(title, style: AdminTokens.pageTitleStyle),
              const SizedBox(height: 3),
              Text(subtitle, style: AdminTokens.pageSubtitleStyle),
            ],
          ),
        ),
      ],
    );
    return Container(
      decoration: BoxDecoration(
        gradient:
            gradient ??
            const LinearGradient(
              colors: [AdminTokens.mint, Color(0xFFEEF8F4), Colors.white],
              stops: [0.0, 0.58, 1.0],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor ?? AdminTokens.mintBorder),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0E0F766E),
            blurRadius: 14,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Stack(
          children: [
            if (motifAsset != null)
              Positioned.fill(
                child: IgnorePointer(
                  child: Opacity(
                    opacity: 0.24,
                    child: Image.asset(
                      motifAsset!,
                      fit: BoxFit.cover,
                      alignment: Alignment.topRight,
                      excludeFromSemantics: true,
                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                    ),
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
              child: trailing == null
                  ? titleBlock
                  : Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 14,
                      runSpacing: 12,
                      children: [titleBlock, trailing!],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Reusable section title row with soft pastel icon chip.
class AdminSectionHeader extends StatelessWidget {
  const AdminSectionHeader({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.tint = AdminTokens.mintSoft,
    this.iconColor = AdminTokens.teal,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color tint;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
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
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: AdminTokens.sectionTitleStyle),
              const SizedBox(height: 1),
              Text(subtitle, style: AdminTokens.sectionSubtitleStyle),
            ],
          ),
        ),
      ],
    );
  }
}

/// Explicit preview metric card: never shows zero when state is unavailable.
class AdminPreviewMetricCard extends StatelessWidget {
  const AdminPreviewMetricCard({
    super.key,
    required this.label,
    required this.state,
    this.description,
    this.icon = Icons.analytics_outlined,
    this.iconTint = AdminTokens.mintSoft,
    this.iconColor = AdminTokens.teal,
  });

  final String label;
  final AdminReadState<int> state;
  final String? description;
  final IconData icon;
  final Color iconTint;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    final value = state.value;
    final available =
        state.phase == AdminReadPhase.ready && value != null && value >= 0;
    final detail = switch (state.phase) {
      AdminReadPhase.loading => 'Memuat',
      AdminReadPhase.denied => 'Akses ditolak',
      AdminReadPhase.error => 'Tidak dapat memuat',
      AdminReadPhase.empty => 'Nilai belum tersedia',
      AdminReadPhase.unavailable =>
        description == null ? 'Kontrak belum tersedia' : 'Data belum tersedia',
      AdminReadPhase.ready =>
        available ? (description ?? 'Nilai preview') : 'Nilai tidak valid',
    };
    return AdminHoverCard(
      padding: EdgeInsets.all(MediaQuery.sizeOf(context).width < 600 ? 12 : 18),
      child: AnimatedSwitcher(
        layoutBuilder: (current, previous) => Stack(
          alignment: Alignment.topLeft,
          children: [...previous, if (current != null) current],
        ),
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 220),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        child: state.phase == AdminReadPhase.loading
            ? const KeyedSubtree(
                key: ValueKey('metric-loading'),
                child: OngkirinShimmer(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SkeletonBox(width: 34, height: 34, radius: 10),
                      SizedBox(height: 12),
                      FractionallySizedBox(
                        widthFactor: 0.6,
                        child: SkeletonBox(height: 13, radius: 6),
                      ),
                      SizedBox(height: 10),
                      SkeletonBox(width: 48, height: 26, radius: 6),
                      SizedBox(height: 8),
                      FractionallySizedBox(
                        widthFactor: 0.85,
                        child: SkeletonBox(height: 11, radius: 6),
                      ),
                    ],
                  ),
                ),
              )
            : Column(
                key: ValueKey('metric-${state.phase.name}-$value'),
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 10,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: iconTint,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        alignment: Alignment.center,
                        child: Icon(icon, size: 18, color: iconColor),
                      ),
                      Text(
                        available ? '$value' : '—',
                        style: const TextStyle(
                          color: AdminTokens.ink,
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                          height: 1.1,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    label,
                    style: const TextStyle(
                      color: AdminTokens.ink,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    detail,
                    style: const TextStyle(
                      color: AdminTokens.muted,
                      fontSize: 12.5,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

/// Shared state view for loading, empty, error, unavailable, and denied phases.
class AdminStatePanel extends StatelessWidget {
  const AdminStatePanel({
    super.key,
    required this.phase,
    required this.title,
    required this.message,
    this.icon,
    this.badgeLabel,
    this.actionLabel,
    this.onAction,
  });

  final AdminReadPhase phase;
  final String title;
  final String message;
  final IconData? icon;
  final String? badgeLabel;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    if (phase == AdminReadPhase.loading) {
      return AdminCard(
        child: Semantics(
          label: 'Memuat data admin',
          child: const OngkirinShimmer(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FractionallySizedBox(
                  widthFactor: 0.35,
                  alignment: Alignment.centerLeft,
                  child: SkeletonBox(height: 16, radius: 6),
                ),
                SizedBox(height: 16),
                SkeletonBox(height: 44, radius: 10),
                SizedBox(height: 10),
                SkeletonBox(height: 44, radius: 10),
                SizedBox(height: 10),
                SkeletonBox(height: 44, radius: 10),
                SizedBox(height: 10),
                SkeletonBox(height: 44, radius: 10),
              ],
            ),
          ),
        ),
      );
    }

    final resolvedIcon =
        icon ??
        switch (phase) {
          AdminReadPhase.denied => Icons.lock_outline_rounded,
          AdminReadPhase.error => Icons.error_outline_rounded,
          AdminReadPhase.empty => Icons.inbox_outlined,
          _ => Icons.receipt_long_outlined,
        };
    final (tint, fg) = switch (phase) {
      AdminReadPhase.error => (AdminTokens.dangerBg, AdminTokens.dangerFg),
      AdminReadPhase.denied => (AdminTokens.mintSoft, AdminTokens.tealDark),
      _ => (AdminTokens.mintSoft, AdminTokens.teal),
    };

    return AdminCard(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 36),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _AnimatedStateBadge(icon: resolvedIcon, tint: tint, fg: fg),
          if (badgeLabel != null) ...[
            const SizedBox(height: 12),
            AdminStatusPill(
              label: badgeLabel!,
              tone: phase == AdminReadPhase.error
                  ? AdminPillTone.danger
                  : AdminPillTone.neutral,
              compact: true,
            ),
          ],
          const SizedBox(height: 14),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AdminTokens.ink,
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AdminTokens.muted,
                fontSize: 13.5,
                height: 1.45,
              ),
            ),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 18),
            ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: AdminTokens.minTouch,
              ),
              child: OutlinedButton.icon(
                onPressed: onAction,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: Text(actionLabel!),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Shared right-side drawer shell (max 600dp, full-width on narrow viewports).
///
/// Supports Escape dismissal, independent scrollable body, sticky header and
/// footer, and optional unsaved-changes confirmation callback.
Future<void> showAdminDrawer({
  required BuildContext context,
  required String eyebrow,
  required String title,
  required Widget body,
  Widget? footer,
  Future<bool> Function()? onConfirmClose,
  FocusNode? returnFocusNode,
}) async {
  await showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Tutup panel',
    barrierColor: const Color(0x660F172A),
    transitionDuration: const Duration(milliseconds: 180),
    pageBuilder: (dialogContext, _, _) {
      return _AdminDrawerOverlay(
        eyebrow: eyebrow,
        title: title,
        body: body,
        footer: footer,
        onConfirmClose: onConfirmClose,
      );
    },
    transitionBuilder: (_, animation, _, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
      );
      return SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(1, 0),
          end: Offset.zero,
        ).animate(curved),
        child: child,
      );
    },
  );
  if (returnFocusNode != null && returnFocusNode.canRequestFocus) {
    returnFocusNode.requestFocus();
  }
}

class _AdminDrawerOverlay extends StatefulWidget {
  const _AdminDrawerOverlay({
    required this.eyebrow,
    required this.title,
    required this.body,
    this.footer,
    this.onConfirmClose,
  });

  final String eyebrow;
  final String title;
  final Widget body;
  final Widget? footer;
  final Future<bool> Function()? onConfirmClose;

  @override
  State<_AdminDrawerOverlay> createState() => _AdminDrawerOverlayState();
}

class _AdminDrawerOverlayState extends State<_AdminDrawerOverlay> {
  final FocusNode _closeFocus = FocusNode();
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _closeFocus.canRequestFocus) {
        _closeFocus.requestFocus();
      }
    });
  }

  @override
  void dispose() {
    _closeFocus.dispose();
    super.dispose();
  }

  Future<void> _attemptClose() async {
    if (_closing) return;
    _closing = true;
    final guard = widget.onConfirmClose;
    if (guard != null) {
      final allow = await guard();
      if (!allow || !mounted) {
        _closing = false;
        return;
      }
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): _attemptClose,
      },
      child: FocusScope(
        autofocus: true,
        child: Align(
          alignment: Alignment.centerRight,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AdminTokens.drawerMaxWidth,
            ),
            child: Material(
              color: Colors.white,
              elevation: 16,
              child: SafeArea(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Sticky header
                    Container(
                      padding: const EdgeInsets.fromLTRB(20, 14, 12, 14),
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        border: Border(
                          bottom: BorderSide(color: AdminTokens.border),
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  widget.eyebrow.toUpperCase(),
                                  style: const TextStyle(
                                    color: AdminTokens.teal,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.6,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  widget.title,
                                  style: const TextStyle(
                                    color: AdminTokens.ink,
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            focusNode: _closeFocus,
                            tooltip: 'Tutup panel (Esc)',
                            onPressed: _attemptClose,
                            icon: const Icon(Icons.close_rounded),
                            constraints: const BoxConstraints(
                              minWidth: AdminTokens.minTouch,
                              minHeight: AdminTokens.minTouch,
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Independently scrollable body
                    Expanded(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(20),
                        child: widget.body,
                      ),
                    ),
                    // Sticky footer
                    if (widget.footer != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 14,
                        ),
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          border: Border(
                            top: BorderSide(color: AdminTokens.border),
                          ),
                        ),
                        child: widget.footer,
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Reusable confirmation dialog for discarding unsaved local drafts.
Future<bool> showAdminDiscardDialog(BuildContext context) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Buang perubahan draft?'),
      content: const Text(
        'Draft preview ini memiliki perubahan lokal yang belum disimpan. Jika ditutup, perubahan tersebut akan hilang.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('Tetap edit'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AdminTokens.dangerFg),
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: const Text('Buang draft'),
        ),
      ],
    ),
  );
  return result == true;
}
