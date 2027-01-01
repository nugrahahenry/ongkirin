import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/config/supabase_config.dart';

import '../../../data/models/admin_read.dart';
import '../../../data/repositories/admin_read_repository.dart';
import '../../../data/repositories/seller_repository.dart';
import 'admin_seller_queue.dart';
import 'admin_about_view.dart';
import 'admin_analytics_view.dart';
import 'admin_dashboard_view.dart';
import 'admin_local_mutation.dart';
import 'admin_order_list.dart';
import 'admin_own_profile.dart';
import 'admin_preview_shell.dart';
import 'admin_preview_state.dart';
import 'admin_preview_widgets.dart';
import 'admin_product_list.dart';
import 'admin_photo_gallery.dart';
import 'admin_store_list.dart';

class AdminLocalWorkspace extends StatefulWidget {
  const AdminLocalWorkspace({
    super.key,
    required this.repository,
    this.sellers,
    required this.onSignOut,
    this.capabilities = const {},
  });

  final AdminReadRepository repository;
  final SellerRepository? sellers;
  final VoidCallback onSignOut;
  final Set<String> capabilities;

  @override
  State<AdminLocalWorkspace> createState() => _AdminLocalWorkspaceState();
}

class _AdminLocalWorkspaceState extends State<AdminLocalWorkspace> {
  AdminPreviewPage _page = AdminPreviewPage.dashboard;
  int _days = 7;
  bool _refreshingCover = false;
  late Future<Widget> _content;

  @override
  void initState() {
    super.initState();
    _content = _load(_page);
  }

  void _navigate(AdminPreviewPage page, {bool refreshCover = false}) {
    setState(() {
      _refreshingCover = refreshCover;
      _page = page;
      _content = _load(page);
    });
  }

  void _reload() => _navigate(_page);

  bool get _canManagePhotos =>
      widget.repository.photosEnabled &&
      widget.capabilities.contains('ADM-EDIT') &&
      widget.capabilities.contains('ADM-CATALOG-L');

  Future<void> _openPhotos(AdminReferenceProduct product) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) =>
            AdminPhotoGallery(product: product, repository: widget.repository),
      ),
    );
    if (mounted && changed == true && _page == AdminPreviewPage.products) {
      _navigate(_page, refreshCover: true);
    }
  }

  Future<void> _mutate(
    AdminAction action, [
    AdminReferenceProduct? product,
  ]) async {
    final changed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => AdminLocalMutation(
        action: action,
        repository: widget.repository,
        product: product,
      ),
    );
    if (!mounted || changed != true) return;
    _reload();
    final message = switch (action) {
      AdminAction.stock => 'Stok produk diperbarui.',
      AdminAction.create => 'Draf disimpan. Atur stok lalu aktifkan produk.',
      AdminAction.edit => 'Perubahan produk disimpan.',
      AdminAction.visibility =>
        product!.isActive == true ? 'Produk diarsipkan.' : 'Produk diaktifkan.',
    };
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<T?> _metrics<T>(Future<AdminSnapshot<T>> Function() read) async {
    try {
      return (await read()).data;
    } on AdminReadFailure catch (error) {
      if (error == AdminReadFailure.authRequired) rethrow;
      // Independent capabilities: one unavailable metric must not hide the other pair.
      return null;
    }
  }

  AdminReadState<int> _countState(int? value) => value == null
      ? const AdminReadState.unavailable()
      : AdminReadState.ready(value);

  Future<String?> _pendingSellers() async {
    final sellers = widget.sellers;
    if (sellers == null) return null;
    try {
      final page = await sellers.queue();
      return '${page.items.length}${page.hasMore ? '+' : ''}';
    } on SellerFailure catch (error) {
      if (error == SellerFailure.session) throw AdminReadFailure.authRequired;
      return null;
    }
  }

  Future<void> _openShop() async {
    final opened = await launchUrl(
      Uri.parse('http://127.0.0.1:5194/?shop=1'),
      webOnlyWindowName: '_blank',
    );
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Toko belum bisa dibuka. Izinkan tab baru di browser.'),
        ),
      );
    }
  }

  Future<Widget> _load(AdminPreviewPage page) async {
    switch (page) {
      case AdminPreviewPage.dashboard:
        final caps = widget.capabilities;
        final products = caps.contains('ADM-METRICS-P')
            ? await _metrics(widget.repository.fetchProductMetrics)
            : null;
        final orders = caps.contains('ADM-METRICS-O')
            ? await _metrics(widget.repository.fetchOrderMetrics)
            : null;
        return AdminDashboardView(
          localReview: true,
          onShop:
              SupabaseConfig.localShop &&
                  Uri.base.scheme == 'http' &&
                  Uri.base.origin == 'http://127.0.0.1:5194'
              ? _openShop
              : null,
          sellerCount: await _pendingSellers(),
          onSellerReview: widget.sellers == null
              ? null
              : () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          AdminSellerQueue(repository: widget.sellers!),
                    ),
                  );
                  if (mounted) _reload();
                },
          canManage: const {
            'ADM-STOCK',
            'ADM-CREATE',
            'ADM-EDIT',
            'ADM-ACTIVE',
          }.any(widget.capabilities.contains),
          activeProductsState: _countState(products?.activeProducts),
          lowStockState: _countState(products?.lowStock),
          lowStockThreshold: products?.lowStockThreshold,
          pendingPaymentState: _countState(orders?.pending),
          reviewFlagState: _countState(orders?.flagged),
          onNavigate: _navigate,
          onRefreshPreview: _reload,
        );
      case AdminPreviewPage.products:
        final products = await _loadCatalog();
        return AdminProductList(
          local: true,
          onPhotos: _canManagePhotos ? _openPhotos : null,
          onCreate: widget.capabilities.contains('ADM-CREATE')
              ? () => _mutate(AdminAction.create)
              : null,
          onEdit: widget.capabilities.contains('ADM-EDIT')
              ? (item) => _mutate(AdminAction.edit, item)
              : null,
          onVisibility: widget.capabilities.contains('ADM-ACTIVE')
              ? (item) => _mutate(AdminAction.visibility, item)
              : null,
          onStock: widget.capabilities.contains('ADM-STOCK')
              ? (item) => _mutate(AdminAction.stock, item)
              : null,
          state: products.isEmpty
              ? const AdminReadState.empty()
              : AdminReadState.ready(products),
          onRetryPreview: _reload,
        );
      case AdminPreviewPage.stores:
        final stores = (await widget.repository.fetchStores()).data;
        return AdminStoreList(
          phase: stores.isEmpty ? AdminReadPhase.empty : AdminReadPhase.ready,
          stores: stores,
          onRetryPreview: _reload,
        );
      case AdminPreviewPage.profile:
        final profile = (await widget.repository.fetchOwnProfile()).data;
        return AdminOwnProfile(phase: AdminReadPhase.ready, profile: profile);
      case AdminPreviewPage.orders:
        if (!widget.capabilities.contains('ADM-ORDER-L')) {
          return const AdminStatePanel(
            phase: AdminReadPhase.denied,
            title: 'Akses daftar pesanan belum diberikan',
            message:
                'Izin ringkasan dan detail pesanan diberikan secara terpisah.',
          );
        }
        final metrics = widget.capabilities.contains('ADM-METRICS-O')
            ? await _metrics(widget.repository.fetchOrderMetrics)
            : null;
        return AdminOrderList(
          phase: AdminReadPhase.ready,
          repository: widget.repository,
          canReadDetail: widget.capabilities.contains('ADM-ORDER-D'),
          pendingMetric: metrics?.pending,
          reviewMetric: metrics?.flagged,
          onSignOut: widget.onSignOut,
        );
      case AdminPreviewPage.analytics:
        final system = widget.capabilities.contains('ADM-ANALYTICS-SYSTEM');
        final marketing = widget.capabilities.contains(
          'ADM-ANALYTICS-MARKETING',
        );
        final days = _days;
        final (
          health,
          sales,
        ) = await (
          system
              ? _metrics(() => widget.repository.fetchSystemAnalytics(days))
              : Future<AdminSystemMetrics?>.value(),
          marketing
              ? _metrics(() => widget.repository.fetchMarketingAnalytics(days))
              : Future<AdminMarketingMetrics?>.value(),
        ).wait.onError<ParallelWaitError>((error, stack) {
          final failures = error.errors as (AsyncError?, AsyncError?);
          if (failures.$1?.error == AdminReadFailure.authRequired ||
              failures.$2?.error == AdminReadFailure.authRequired) {
            throw AdminReadFailure.authRequired;
          }
          throw AdminReadFailure.unavailable;
        });
        return AdminAnalyticsView(
          phase: system || marketing
              ? AdminReadPhase.ready
              : AdminReadPhase.denied,
          system: health,
          marketing: sales,
          canReadSystem: system,
          canReadMarketing: marketing,
          days: days,
          onRetryPreview: _reload,
          onDaysChanged: (value) {
            _days = value;
            _reload();
          },
        );
      case AdminPreviewPage.about:
        return const AdminAboutView();
    }
  }

  Future<List<AdminReferenceProduct>> _loadCatalog() async {
    final editor = widget.capabilities.contains('ADM-CREATE')
        ? await _metrics(
            () => widget.repository.fetchEditor(AdminAction.create, null),
          )
        : null;
    final products = <AdminReferenceProduct>[];
    final seenIds = <String>{};
    String? cursor;

    // The existing search and filters only run after all demo pages are loaded.
    final seenCursors = <String>{};
    do {
      final page = (await widget.repository.fetchCatalog(
        limit: 50,
        cursor: cursor,
      )).data;
      if (!mounted) throw AdminReadFailure.unavailable;
      final covers = _canManagePhotos && page.items.isNotEmpty
          ? await _metrics(
              () => widget.repository.fetchPhotoCovers(
                page.items.map((item) => item.id).toList(),
              ),
            )
          : null;
      if (!mounted) throw AdminReadFailure.unavailable;
      for (final item in page.items) {
        if (!seenIds.add(item.id)) throw AdminReadFailure.invalidResponse;
        products.add(
          AdminReferenceProduct(
            id: item.id,
            imageUrl: covers?[item.id],
            sku: item.sku ?? '—',
            name: item.name,
            category: editor?.categories[item.categoryId] ?? '—',
            unit: item.unitLabel ?? '—',
            price: item.price,
            weightGrams: item.weightGrams,
            stock: item.stock,
            reservedStock: item.reservedStock,
            isActive: item.isActive,
            isBundle: item.isBundle,
            isDemo: true,
            slug: item.slug,
          ),
        );
      }
      cursor = page.nextCursor;
      if (cursor != null && !seenCursors.add(cursor)) {
        throw AdminReadFailure.invalidResponse;
      }
    } while (cursor != null);
    return List.unmodifiable(products);
  }

  @override
  Widget build(BuildContext context) {
    return AdminPreviewShell(
      page: _page,
      onPageChanged: _navigate,
      onSignOut: widget.onSignOut,
      onRefresh: _page == AdminPreviewPage.about ? null : _reload,
      body: FutureBuilder<Widget>(
        future: _content,
        builder: (context, snapshot) {
          final waiting = snapshot.connectionState == ConnectionState.waiting;
          // Keep the product list mounted while refreshing the thumbnail.
          // The operator retains their SKU search, filters and page.
          if (_page == AdminPreviewPage.products &&
              snapshot.data is AdminProductList &&
              (!waiting || _refreshingCover)) {
            return IgnorePointer(
              ignoring: waiting,
              child: snapshot.requireData,
            );
          }
          if (waiting) {
            return const AdminStatePanel(
              phase: AdminReadPhase.loading,
              title: 'Memuat data',
              message: '',
            );
          }
          if (!snapshot.hasError) return snapshot.requireData;
          final error = snapshot.error;
          final denied = error == AdminReadFailure.forbidden;
          final signedOut = error == AdminReadFailure.authRequired;
          return AdminStatePanel(
            phase: denied || signedOut
                ? AdminReadPhase.denied
                : AdminReadPhase.error,
            title: signedOut
                ? 'Sesi Admin berakhir'
                : denied
                ? 'Akses ditolak'
                : 'Data belum dapat dimuat',
            message: denied
                ? 'Server belum memberikan akses ke halaman ini.'
                : '',
            actionLabel: signedOut ? 'Kembali masuk' : 'Coba lagi',
            onAction: signedOut ? widget.onSignOut : _reload,
          );
        },
      ),
    );
  }
}
