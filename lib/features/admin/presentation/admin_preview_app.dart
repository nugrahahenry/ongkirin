import 'package:flutter/material.dart';

import 'admin_about_view.dart';
import 'admin_analytics_view.dart';
import 'admin_dashboard_view.dart';
import 'admin_order_list.dart';
import 'admin_own_profile.dart';
import 'admin_preview_shell.dart';
import 'admin_preview_state.dart';
import 'admin_product_list.dart';
import 'admin_store_list.dart';

/// Isolated A0 Admin workspace tying all screens together.
///
/// Strictly uses offline fixtures and injected states. Zero Supabase, zero
/// `admin-audit-v2`, zero RajaOngkir, zero Midtrans, zero production routing.
class AdminPreviewWorkspace extends StatefulWidget {
  const AdminPreviewWorkspace({
    super.key,
    this.initialPage = AdminPreviewPage.dashboard,
    this.initialMode = AdminPreviewMode.reference,
  });

  final AdminPreviewPage initialPage;
  final AdminPreviewMode initialMode;

  @override
  State<AdminPreviewWorkspace> createState() => _AdminPreviewWorkspaceState();
}

class _AdminPreviewWorkspaceState extends State<AdminPreviewWorkspace> {
  late AdminPreviewPage _page;

  @override
  void initState() {
    super.initState();
    _page = widget.initialPage;
  }

  AdminPreviewMode get _mode => widget.initialMode;

  AdminReadState<int> _metricState() => switch (_mode) {
    AdminPreviewMode.loading => const AdminReadState<int>.loading(),
    AdminPreviewMode.denied => const AdminReadState<int>.denied(),
    AdminPreviewMode.error => const AdminReadState<int>.error(),
    AdminPreviewMode.empty => const AdminReadState<int>.empty(),
    AdminPreviewMode.unavailable ||
    AdminPreviewMode.reference => const AdminReadState<int>.unavailable(),
  };

  AdminReadState<List<AdminReferenceProduct>> _productState() =>
      switch (_mode) {
        AdminPreviewMode.reference => const AdminReadState.ready(
          kAdminReferenceCatalog,
        ),
        AdminPreviewMode.loading => const AdminReadState.loading(),
        AdminPreviewMode.empty => const AdminReadState.empty(),
        AdminPreviewMode.error => const AdminReadState.error(),
        AdminPreviewMode.denied => const AdminReadState.denied(),
        AdminPreviewMode.unavailable => const AdminReadState.unavailable(),
      };

  AdminReadPhase _nonCatalogPhase() => switch (_mode) {
    AdminPreviewMode.loading => AdminReadPhase.loading,
    AdminPreviewMode.denied => AdminReadPhase.denied,
    AdminPreviewMode.error => AdminReadPhase.error,
    AdminPreviewMode.empty => AdminReadPhase.empty,
    AdminPreviewMode.unavailable ||
    AdminPreviewMode.reference => AdminReadPhase.unavailable,
  };

  void _refreshPreview() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Muat ulang lokal selesai (tidak ada request jaringan yang dikirim).',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final metric = _metricState();
    final body = switch (_page) {
      AdminPreviewPage.dashboard => AdminDashboardView(
        activeProductsState: metric,
        lowStockState: metric,
        pendingPaymentState: metric,
        reviewFlagState: metric,
        onNavigate: (next) => setState(() => _page = next),
        onRefreshPreview: _refreshPreview,
      ),
      AdminPreviewPage.products => AdminProductList(
        state: _productState(),
        onRetryPreview: _refreshPreview,
      ),
      AdminPreviewPage.orders => AdminOrderList(
        phase: _nonCatalogPhase(),
        onRetryPreview: _refreshPreview,
      ),
      AdminPreviewPage.stores => AdminStoreList(
        phase: _nonCatalogPhase(),
        onRetryPreview: _refreshPreview,
      ),
      AdminPreviewPage.analytics => AdminAnalyticsView(
        phase: _nonCatalogPhase(),
        onRetryPreview: _refreshPreview,
      ),
      AdminPreviewPage.profile => AdminOwnProfile(phase: _nonCatalogPhase()),
      AdminPreviewPage.about => const AdminAboutView(),
    };

    return AdminPreviewShell(
      page: _page,
      mode: _mode,
      onPageChanged: (next) => setState(() => _page = next),
      onRefresh: _page == AdminPreviewPage.about ? null : _refreshPreview,
      body: body,
    );
  }
}
