import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/brand_logo.dart';
import '../../../core/widgets/ongkirin_refresh.dart';
import 'admin_preview_state.dart';
import 'admin_tokens.dart';

enum AdminPreviewPage {
  dashboard,
  products,
  orders,
  stores,
  analytics,
  profile,
  about,
}

extension AdminPreviewPageLabel on AdminPreviewPage {
  String get label => switch (this) {
    AdminPreviewPage.dashboard => 'Ringkasan',
    AdminPreviewPage.products => 'Produk',
    AdminPreviewPage.orders => 'Pesanan',
    AdminPreviewPage.stores => 'Toko pengiriman',
    AdminPreviewPage.analytics => 'Analitik',
    AdminPreviewPage.profile => 'Profil',
    AdminPreviewPage.about => 'Tentang',
  };

  String get shortLabel => switch (this) {
    AdminPreviewPage.dashboard => 'Beranda',
    AdminPreviewPage.products => 'Produk',
    AdminPreviewPage.orders => 'Pesanan',
    AdminPreviewPage.stores => 'Toko',
    AdminPreviewPage.analytics => 'Analitik',
    AdminPreviewPage.profile => 'Profil',
    AdminPreviewPage.about => 'Tentang',
  };

  IconData get icon => switch (this) {
    AdminPreviewPage.dashboard => Icons.dashboard_outlined,
    AdminPreviewPage.products => Icons.inventory_2_outlined,
    AdminPreviewPage.orders => Icons.receipt_long_outlined,
    AdminPreviewPage.stores => Icons.storefront_outlined,
    AdminPreviewPage.analytics => Icons.insights_outlined,
    AdminPreviewPage.profile => Icons.person_outline_rounded,
    AdminPreviewPage.about => Icons.info_outline_rounded,
  };

  IconData get selectedIcon => switch (this) {
    AdminPreviewPage.dashboard => Icons.dashboard_rounded,
    AdminPreviewPage.products => Icons.inventory_2_rounded,
    AdminPreviewPage.orders => Icons.receipt_long_rounded,
    AdminPreviewPage.stores => Icons.storefront_rounded,
    AdminPreviewPage.analytics => Icons.insights_rounded,
    AdminPreviewPage.profile => Icons.person_rounded,
    AdminPreviewPage.about => Icons.info_rounded,
  };
}

const List<AdminPreviewPage> _primaryNavPages = [
  AdminPreviewPage.dashboard,
  AdminPreviewPage.products,
  AdminPreviewPage.orders,
  AdminPreviewPage.stores,
  AdminPreviewPage.analytics,
  AdminPreviewPage.about,
];

const List<AdminPreviewPage> _mobileNavPages = [
  AdminPreviewPage.dashboard,
  AdminPreviewPage.products,
  AdminPreviewPage.orders,
  AdminPreviewPage.stores,
  AdminPreviewPage.analytics,
];

/// Mobile-first Modern Operational Workspace shell for AD-05 / A0.
///
/// - Desktop (`>= 1024dp`): expanded `220dp` left sidebar + `Tentang` footer.
/// - Tablet (`640–1023dp`): compact `76dp` icon rail + `Tentang` icon footer.
/// - Mobile (`< 640dp`): full-width content + top app bar + bottom nav bar.
///
/// Preview toolbar is intentionally omitted from the production-style layout;
/// tests and QA can still inject [mode] directly or pass `?state=...`.
class AdminPreviewShell extends StatefulWidget {
  const AdminPreviewShell({
    super.key,
    required this.page,
    required this.onPageChanged,
    required this.body,
    this.mode = AdminPreviewMode.reference,
    this.onSignOut,
    this.onRefresh,
  });

  final AdminPreviewPage page;
  final ValueChanged<AdminPreviewPage> onPageChanged;
  final Widget body;
  final AdminPreviewMode mode;
  final VoidCallback? onSignOut;
  final VoidCallback? onRefresh;

  @override
  State<AdminPreviewShell> createState() => _AdminPreviewShellState();
}

class _AdminPreviewShellState extends State<AdminPreviewShell>
    with SingleTickerProviderStateMixin {
  bool _sidebarCollapsed = false;
  late AdminPreviewPage _displayedPage = widget.page;
  late AdminPreviewMode _displayedMode = widget.mode;
  late Widget _displayedBody = widget.body;
  bool _isForward = true;

  late final AnimationController _pageController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 340),
    value: 1,
  );

  late final Animation<double> _pageOpacity = TweenSequence<double>([
    TweenSequenceItem(
      tween: Tween(
        begin: 1.0,
        end: 0.0,
      ).chain(CurveTween(curve: Curves.easeInCubic)),
      weight: 36,
    ),
    TweenSequenceItem(
      tween: Tween(
        begin: 0.0,
        end: 1.0,
      ).chain(CurveTween(curve: Curves.easeOutQuart)),
      weight: 64,
    ),
  ]).animate(_pageController);

  late final Animation<double> _pageScale = TweenSequence<double>([
    TweenSequenceItem(
      tween: Tween(
        begin: 1.0,
        end: 0.98,
      ).chain(CurveTween(curve: Curves.easeInCubic)),
      weight: 36,
    ),
    TweenSequenceItem(
      tween: Tween(
        begin: 0.984,
        end: 1.0,
      ).chain(CurveTween(curve: Curves.easeOutQuart)),
      weight: 64,
    ),
  ]).animate(_pageController);

  AdminPreviewPage get page => widget.page;
  ValueChanged<AdminPreviewPage> get onPageChanged => widget.onPageChanged;
  VoidCallback? get onSignOut => widget.onSignOut;

  @override
  void initState() {
    super.initState();
    _pageController.addListener(_swapAtMidpoint);
  }

  void _swapAtMidpoint() {
    if (_pageController.value >= 0.36 &&
        (_displayedPage != widget.page || _displayedMode != widget.mode)) {
      setState(() {
        _displayedPage = widget.page;
        _displayedMode = widget.mode;
        _displayedBody = widget.body;
      });
    }
  }

  @override
  void didUpdateWidget(covariant AdminPreviewShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    final pageChanged =
        oldWidget.page != widget.page || oldWidget.mode != widget.mode;
    if (pageChanged) {
      _isForward = widget.page.index >= oldWidget.page.index;
      if (MediaQuery.disableAnimationsOf(context)) {
        _displayedPage = widget.page;
        _displayedMode = widget.mode;
        _displayedBody = widget.body;
        _pageController.value = 1;
      } else {
        _pageController.forward(from: 0);
      }
    } else {
      _displayedBody = widget.body;
    }
  }

  @override
  void dispose() {
    _pageController.removeListener(_swapAtMidpoint);
    _pageController.dispose();
    super.dispose();
  }

  double _currentOffsetY(double t) {
    if (t >= 1.0) return 0.0;
    if (t < 0.36) {
      final outT = Curves.easeInCubic.transform(t / 0.36);
      return (_isForward ? -0.046 : 0.046) * outT;
    }
    final inT = Curves.easeOutQuart.transform((t - 0.36) / 0.64);
    return (_isForward ? -0.042 : 0.042) * (1 - inT);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, bounds) {
        final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
        final isMobile = bounds.maxWidth < 640;
        final canExpand = bounds.maxWidth >= 1024 && scale < 1.7;
        final expanded = canExpand && !_sidebarCollapsed;
        final railWidth = expanded ? 240.0 : AdminTokens.compactRailWidth + 8;
        final horizontalPadding = bounds.maxWidth >= 900
            ? 28.0
            : bounds.maxWidth >= 640
            ? 20.0
            : 14.0;

        final reduced = MediaQuery.disableAnimationsOf(context);
        final activeChild = KeyedSubtree(
          key: ValueKey(
            'admin-page-${_displayedPage.name}-${_displayedMode.name}',
          ),
          child: reduced ? widget.body : _displayedBody,
        );
        final animatedBody = reduced
            ? activeChild
            : AnimatedBuilder(
                animation: _pageController,
                child: activeChild,
                builder: (context, child) {
                  final offsetY = _currentOffsetY(_pageController.value);
                  return Transform.translate(
                    offset: Offset(
                      0,
                      offsetY * MediaQuery.sizeOf(context).height,
                    ),
                    child: Transform.scale(
                      scale: _pageScale.value,
                      child: Opacity(opacity: _pageOpacity.value, child: child),
                    ),
                  );
                },
              );

        if (isMobile) {
          return Scaffold(
            backgroundColor: AdminTokens.canvas,
            body: SafeArea(
              bottom: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildMobileHeader(horizontalPadding: horizontalPadding),
                  const Divider(height: 1, color: AdminTokens.border),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: EdgeInsets.symmetric(
                        horizontal: horizontalPadding,
                        vertical: 14,
                      ),
                      child: animatedBody,
                    ),
                  ),
                ],
              ),
            ),
            bottomNavigationBar: _buildMobileBottomNav(scale: scale),
          );
        }

        return Scaffold(
          backgroundColor: AdminTokens.canvas,
          body: SafeArea(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildSidebar(
                  context: context,
                  railWidth: railWidth,
                  expanded: expanded,
                  canExpand: canExpand,
                ),
                const VerticalDivider(
                  width: 1,
                  thickness: 1,
                  color: AdminTokens.border,
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildDesktopHeader(horizontalPadding: horizontalPadding),
                      const Divider(
                        height: 1,
                        thickness: 1,
                        color: AdminTokens.border,
                      ),
                      Expanded(
                        child: Align(
                          alignment: Alignment.topCenter,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(
                              maxWidth: AdminTokens.contentMaxWidth,
                            ),
                            child: SingleChildScrollView(
                              padding: EdgeInsets.symmetric(
                                horizontal: horizontalPadding,
                                vertical: 22,
                              ),
                              child: animatedBody,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildSidebar({
    required BuildContext context,
    required double railWidth,
    required bool expanded,
    required bool canExpand,
  }) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    return AnimatedContainer(
      duration: reduced ? Duration.zero : const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      width: railWidth,
      decoration: BoxDecoration(
        gradient: AppGradients.sidebarVertical,
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withAlpha(10),
            blurRadius: 18,
            offset: const Offset(2, 0),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ListView(
              padding: EdgeInsets.symmetric(
                vertical: 16,
                horizontal: expanded ? 14 : 10,
              ),
              children: [
                if (expanded)
                  Row(
                    children: [
                      const Expanded(
                        child: Padding(
                          padding: EdgeInsets.only(left: 4),
                          child: BrandLogo(
                            variant: BrandLogoVariant.horizontal,
                            width: 144,
                          ),
                        ),
                      ),
                      if (canExpand)
                        IconButton(
                          tooltip: 'Ciutkan sidebar',
                          visualDensity: VisualDensity.compact,
                          onPressed: () =>
                              setState(() => _sidebarCollapsed = true),
                          icon: const Icon(
                            Icons.menu_open_rounded,
                            color: AdminTokens.muted,
                            size: 20,
                          ),
                        ),
                    ],
                  )
                else
                  Column(
                    children: [
                      const BrandLogo(
                        variant: BrandLogoVariant.mark,
                        width: 38,
                      ),
                      if (canExpand) ...[
                        const SizedBox(height: 6),
                        IconButton(
                          tooltip: 'Luaskan sidebar',
                          visualDensity: VisualDensity.compact,
                          onPressed: () =>
                              setState(() => _sidebarCollapsed = false),
                          icon: const Icon(
                            Icons.menu_rounded,
                            color: AdminTokens.muted,
                            size: 20,
                          ),
                        ),
                      ],
                    ],
                  ),
                const SizedBox(height: 18),
                if (expanded)
                  Container(
                    margin: const EdgeInsets.only(bottom: 18),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      gradient: AppGradients.premiumTeal,
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: [
                        BoxShadow(
                          color: AdminTokens.teal.withAlpha(54),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: const Row(
                      children: [
                        Icon(
                          Icons.admin_panel_settings_rounded,
                          color: Colors.white,
                          size: 20,
                        ),
                        SizedBox(width: 9),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Ongkirin Admin',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                'Panel operasional',
                                style: TextStyle(
                                  color: Color(0xFFD9F5EC),
                                  fontSize: 10.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                if (expanded)
                  const Padding(
                    padding: EdgeInsets.fromLTRB(10, 0, 10, 8),
                    child: Text(
                      'NAVIGASI',
                      style: TextStyle(
                        color: AdminTokens.subtle,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.7,
                      ),
                    ),
                  ),
                for (final item in _primaryNavPages)
                  _buildNavItem(item: item, expanded: expanded),
              ],
            ),
          ),
          const Divider(height: 1, color: AdminTokens.border),
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: expanded ? 14 : 10,
              vertical: 12,
            ),
            child: _buildProfileFooterMenu(
              context: context,
              expanded: expanded,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNavItem({
    required AdminPreviewPage item,
    required bool expanded,
  }) {
    return _AdminSidebarNavItem(
      item: item,
      selected: page == item,
      expanded: expanded,
      onTap: () => onPageChanged(item),
    );
  }

  Widget _buildDesktopHeader({required double horizontalPadding}) {
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: AdminTokens.headerMinHeight),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFFD5F1E7), Color(0xFFEAF7F2), Color(0xFFF6FCFA)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        image: DecorationImage(
          image: AssetImage(
            'assets/brand/motifs/brand-bg-header-wave-mint.png',
          ),
          fit: BoxFit.cover,
          alignment: Alignment.topRight,
          opacity: 0.34,
        ),
      ),
      padding: EdgeInsets.symmetric(
        horizontal: horizontalPadding,
        vertical: 11,
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        runSpacing: 8,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: Colors.white.withAlpha(235),
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(color: const Color(0xFFC8E7DC)),
                    boxShadow: [
                      BoxShadow(
                        color: AdminTokens.teal.withAlpha(20),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    page.selectedIcon,
                    color: AdminTokens.tealDark,
                    size: 19,
                  ),
                ),
                const SizedBox(width: 11),
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        page.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AdminTokens.ink,
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800,
                          height: 1.12,
                        ),
                      ),
                      const Text(
                        'Ongkirin Admin · Panel Operasional',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: AdminTokens.muted,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.onRefresh != null) ...[
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: Colors.white.withAlpha(235),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFC8E7DC)),
                  ),
                  child: AnimatedRefreshIconButton(
                    tooltip: 'Segarkan data halaman',
                    size: 19,
                    color: AdminTokens.tealDark,
                    onPressed: widget.onRefresh,
                  ),
                ),
                const SizedBox(width: 8),
              ],
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withAlpha(225),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: const Color(0xFFC8E7DC)),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    BrandLogo(variant: BrandLogoVariant.mark, width: 18),
                    SizedBox(width: 6),
                    Text(
                      'Ongkirin Admin',
                      style: TextStyle(
                        color: AdminTokens.tealDark,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildProfileFooterMenu({
    required BuildContext context,
    required bool expanded,
  }) {
    final selected = page == AdminPreviewPage.profile;
    return PopupMenuButton<String>(
      tooltip: 'Menu profil',
      position: PopupMenuPosition.over,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: AdminTokens.border),
      ),
      onSelected: (action) {
        if (action == 'account') {
          onPageChanged(AdminPreviewPage.profile);
        } else if (action == 'logout') {
          _showLogoutPreviewDialog(context);
        }
      },
      itemBuilder: (_) => const [
        PopupMenuItem<String>(
          value: 'account',
          child: Row(
            children: [
              Icon(
                Icons.person_outline_rounded,
                size: 19,
                color: AdminTokens.ink,
              ),
              SizedBox(width: 10),
              Text(
                'Ke akun',
                style: TextStyle(
                  color: AdminTokens.ink,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        PopupMenuDivider(height: 8),
        PopupMenuItem<String>(
          value: 'logout',
          child: Row(
            children: [
              Icon(Icons.logout_rounded, size: 19, color: AdminTokens.dangerFg),
              SizedBox(width: 10),
              Text(
                'Keluar',
                style: TextStyle(
                  color: AdminTokens.dangerFg,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
      child: Container(
        constraints: const BoxConstraints(minHeight: AdminTokens.minTouch),
        padding: EdgeInsets.symmetric(
          horizontal: expanded ? 10 : 0,
          vertical: 8,
        ),
        decoration: BoxDecoration(
          color: selected ? AdminTokens.mint : AdminTokens.surfaceMuted,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? AdminTokens.mintBorder : AdminTokens.border,
          ),
        ),
        child: expanded
            ? Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: AdminTokens.mintSoft,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    alignment: Alignment.center,
                    child: const Icon(
                      Icons.person_outline_rounded,
                      size: 18,
                      color: AdminTokens.tealDark,
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Profil',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AdminTokens.ink,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const Icon(
                    Icons.unfold_more_rounded,
                    size: 18,
                    color: AdminTokens.muted,
                  ),
                ],
              )
            : const Center(
                child: Icon(
                  Icons.person_outline_rounded,
                  size: 22,
                  color: AdminTokens.tealDark,
                ),
              ),
      ),
    );
  }

  Future<void> _showLogoutPreviewDialog(BuildContext context) {
    return showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Keluar dari Ongkirin Admin?'),
        content: Text(
          onSignOut == null
              ? 'Anda sedang tidak terhubung ke sesi admin aktif.'
              : 'Sesi Anda di perangkat ini akan berakhir.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AdminTokens.dangerFg,
            ),
            onPressed: onSignOut == null
                ? null
                : () {
                    Navigator.of(dialogContext).pop();
                    onSignOut!();
                  },
            child: Text(onSignOut == null ? 'Keluar · menunggu A1' : 'Keluar'),
          ),
        ],
      ),
    );
  }

  Widget _buildMobileHeader({required double horizontalPadding}) {
    return Builder(
      builder: (headerContext) {
        final profileSelected = page == AdminPreviewPage.profile;
        return Container(
          constraints: const BoxConstraints(minHeight: 62),
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFFD5F1E7), Color(0xFFEAF7F2), Color(0xFFF6FCFA)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            image: DecorationImage(
              image: AssetImage(
                'assets/brand/motifs/brand-bg-header-wave-mint.png',
              ),
              fit: BoxFit.cover,
              alignment: Alignment.topRight,
              opacity: 0.34,
            ),
          ),
          padding: EdgeInsets.symmetric(
            horizontal: horizontalPadding,
            vertical: 8,
          ),
          child: Row(
            children: [
              const BrandLogo(variant: BrandLogoVariant.mark, width: 32),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      page.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AdminTokens.ink,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        height: 1.1,
                      ),
                    ),
                    const Text(
                      'Ongkirin Admin',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AdminTokens.tealDark,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              if (widget.onRefresh != null) ...[
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: Colors.white.withAlpha(235),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFC8E7DC)),
                  ),
                  child: AnimatedRefreshIconButton(
                    tooltip: 'Segarkan data halaman',
                    size: 19,
                    color: AdminTokens.tealDark,
                    onPressed: widget.onRefresh,
                  ),
                ),
                const SizedBox(width: 4),
              ],
              PopupMenuButton<String>(
                tooltip: 'Menu profil',
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: const BorderSide(color: AdminTokens.border),
                ),
                onSelected: (action) {
                  if (action == 'account') {
                    onPageChanged(AdminPreviewPage.profile);
                  } else if (action == 'about') {
                    onPageChanged(AdminPreviewPage.about);
                  } else if (action == 'logout') {
                    _showLogoutPreviewDialog(headerContext);
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem<String>(
                    value: 'account',
                    child: Row(
                      children: [
                        Icon(
                          Icons.person_outline_rounded,
                          size: 19,
                          color: AdminTokens.ink,
                        ),
                        SizedBox(width: 10),
                        Text('Ke akun'),
                      ],
                    ),
                  ),
                  PopupMenuItem<String>(
                    value: 'about',
                    child: Row(
                      children: [
                        Icon(
                          Icons.info_outline_rounded,
                          size: 19,
                          color: AdminTokens.ink,
                        ),
                        SizedBox(width: 10),
                        Text('Tentang'),
                      ],
                    ),
                  ),
                  PopupMenuDivider(height: 8),
                  PopupMenuItem<String>(
                    value: 'logout',
                    child: Row(
                      children: [
                        Icon(
                          Icons.logout_rounded,
                          size: 19,
                          color: AdminTokens.dangerFg,
                        ),
                        SizedBox(width: 10),
                        Text(
                          'Keluar',
                          style: TextStyle(color: AdminTokens.dangerFg),
                        ),
                      ],
                    ),
                  ),
                ],
                child: Container(
                  width: AdminTokens.minTouch,
                  height: AdminTokens.minTouch,
                  decoration: BoxDecoration(
                    color: profileSelected
                        ? AdminTokens.mint
                        : AdminTokens.surfaceMuted,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: profileSelected
                          ? AdminTokens.mintBorder
                          : AdminTokens.border,
                    ),
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    profileSelected
                        ? AdminPreviewPage.profile.selectedIcon
                        : AdminPreviewPage.profile.icon,
                    color: profileSelected
                        ? AdminTokens.tealDark
                        : AdminTokens.muted,
                    size: 22,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildMobileBottomNav({required double scale}) {
    final showLabels = scale < 1.5;
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AdminTokens.surface,
        border: Border(top: BorderSide(color: AdminTokens.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          child: Row(
            children: [
              for (final item in _mobileNavPages)
                Expanded(
                  child: _buildBottomNavItem(item: item, showLabel: showLabels),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBottomNavItem({
    required AdminPreviewPage item,
    required bool showLabel,
  }) {
    final selected = page == item;
    final fg = selected ? AdminTokens.tealDark : AdminTokens.muted;
    return Semantics(
      button: true,
      selected: selected,
      label: item.label,
      onTap: () {
        if (page != item) HapticFeedback.selectionClick();
        onPageChanged(item);
      },
      excludeSemantics: true,
      child: Tooltip(
        message: item.label,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () {
            if (page != item) HapticFeedback.selectionClick();
            onPageChanged(item);
          },
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AdminTokens.minTouch),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 210),
                    curve: Curves.easeOutCubic,
                    padding: EdgeInsets.symmetric(
                      horizontal: selected ? 14 : 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      gradient: selected ? AppGradients.activeNavPill : null,
                      borderRadius: BorderRadius.circular(999),
                      border: selected
                          ? Border.all(color: const Color(0xFF9DD5C3))
                          : Border.all(color: Colors.transparent),
                      boxShadow: selected
                          ? [
                              BoxShadow(
                                color: AdminTokens.teal.withAlpha(32),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ]
                          : const [],
                    ),
                    child: AnimatedScale(
                      scale: selected ? 1.12 : 1.0,
                      duration: const Duration(milliseconds: 190),
                      curve: Curves.easeOutBack,
                      child: Icon(
                        selected ? item.selectedIcon : item.icon,
                        size: 20,
                        color: fg,
                      ),
                    ),
                  ),
                  if (showLabel) ...[
                    const SizedBox(height: 2),
                    Text(
                      item.shortLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: fg,
                        fontSize: 10.5,
                        fontWeight: selected
                            ? FontWeight.w800
                            : FontWeight.w600,
                      ),
                    ),
                  ],
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 210),
                    curve: Curves.easeOutCubic,
                    width: selected ? 4 : 0,
                    height: selected ? 4 : 0,
                    margin: const EdgeInsets.only(top: 2),
                    decoration: const BoxDecoration(
                      color: AdminTokens.teal,
                      shape: BoxShape.circle,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AdminSidebarNavItem extends StatefulWidget {
  const _AdminSidebarNavItem({
    required this.item,
    required this.selected,
    required this.expanded,
    required this.onTap,
  });

  final AdminPreviewPage item;
  final bool selected;
  final bool expanded;
  final VoidCallback onTap;

  @override
  State<_AdminSidebarNavItem> createState() => _AdminSidebarNavItemState();
}

class _AdminSidebarNavItemState extends State<_AdminSidebarNavItem> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final selected = widget.selected;
    final expanded = widget.expanded;
    final item = widget.item;
    final fg = selected || _hovered ? AdminTokens.tealDark : AdminTokens.muted;
    final reduced = MediaQuery.disableAnimationsOf(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Semantics(
        button: true,
        selected: selected,
        label: item.label,
        onTap: widget.onTap,
        excludeSemantics: true,
        child: Tooltip(
          message: item.label,
          child: MouseRegion(
            onEnter: (_) => setState(() => _hovered = true),
            onExit: (_) => setState(() => _hovered = false),
            child: Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(12),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: widget.onTap,
                child: AnimatedContainer(
                  duration: reduced
                      ? Duration.zero
                      : const Duration(milliseconds: 200),
                  curve: Curves.easeOutCubic,
                  constraints: const BoxConstraints(
                    minHeight: AdminTokens.minTouch,
                  ),
                  padding: EdgeInsets.symmetric(
                    horizontal: expanded ? 12 : 0,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    gradient: selected ? AppGradients.activeNavPill : null,
                    color: !selected && _hovered
                        ? AdminTokens.teal.withAlpha(14)
                        : null,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: selected
                          ? AdminTokens.mintBorder
                          : Colors.transparent,
                    ),
                  ),
                  child: expanded
                      ? Row(
                          children: [
                            AnimatedContainer(
                              duration: reduced
                                  ? Duration.zero
                                  : const Duration(milliseconds: 220),
                              curve: Curves.easeOutCubic,
                              width: 3.5,
                              height: selected ? 22 : (_hovered ? 12 : 0),
                              decoration: BoxDecoration(
                                color: selected
                                    ? AdminTokens.teal
                                    : AdminTokens.teal.withAlpha(100),
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                            const SizedBox(width: 9),
                            AnimatedScale(
                              scale: reduced
                                  ? 1.0
                                  : (selected ? 1.1 : (_hovered ? 1.06 : 1.0)),
                              duration: const Duration(milliseconds: 180),
                              curve: Curves.easeOutBack,
                              child: Icon(
                                selected ? item.selectedIcon : item.icon,
                                size: 20,
                                color: fg,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                item.label,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: fg,
                                  fontSize: 13.5,
                                  fontWeight: selected
                                      ? FontWeight.w700
                                      : FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        )
                      : Center(
                          child: AnimatedScale(
                            scale: reduced
                                ? 1.0
                                : (selected ? 1.1 : (_hovered ? 1.06 : 1.0)),
                            duration: const Duration(milliseconds: 180),
                            curve: Curves.easeOutBack,
                            child: Icon(
                              selected ? item.selectedIcon : item.icon,
                              size: 22,
                              color: fg,
                            ),
                          ),
                        ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
