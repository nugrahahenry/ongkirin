import 'package:flutter/material.dart';

import '../../../core/formatting/formatters.dart';
import '../../../core/widgets/studio_hero_banner.dart';
import 'admin_catalog_filter_bar.dart';
import 'admin_preview_state.dart';
import 'admin_preview_widgets.dart';
import 'admin_product_editor.dart';
import 'admin_stock_adjustment.dart';
import 'admin_tokens.dart';
import 'admin_visibility_confirm.dart';

/// Product Management page modeled on AD-03 v0.3.
///
/// Desktop renders a clean table; tablet (640–899dp) renders 2-column labeled
/// cards; narrow or 200% text scale collapses to 1-column cards.
class AdminProductList extends StatefulWidget {
  const AdminProductList({
    super.key,
    required this.state,
    this.onRetryPreview,
    this.local = false,
    this.onCreate,
    this.onEdit,
    this.onPhotos,
    this.onVisibility,
    this.onStock,
  });

  final AdminReadState<List<AdminReferenceProduct>> state;
  final VoidCallback? onRetryPreview;
  final bool local;
  final VoidCallback? onCreate;
  final ValueChanged<AdminReferenceProduct>? onEdit;
  final ValueChanged<AdminReferenceProduct>? onPhotos;
  final ValueChanged<AdminReferenceProduct>? onVisibility;
  final ValueChanged<AdminReferenceProduct>? onStock;

  @override
  State<AdminProductList> createState() => _AdminProductListState();
}

class _AdminProductListState extends State<AdminProductList> {
  bool get _showActions =>
      !widget.local ||
      widget.onPhotos != null ||
      widget.onStock != null ||
      widget.onEdit != null ||
      widget.onVisibility != null;

  static const int _pageSize = 10;

  final TextEditingController _searchController = TextEditingController();
  final FocusNode _createFocusNode = FocusNode();
  String _query = '';
  String? _selectedCategory;
  AdminProductTypeFilter _typeFilter = AdminProductTypeFilter.all;
  AdminProductStatusFilter _statusFilter = AdminProductStatusFilter.all;
  int _page = 1;

  @override
  void dispose() {
    _searchController.dispose();
    _createFocusNode.dispose();
    super.dispose();
  }

  List<AdminReferenceProduct> _filtered(List<AdminReferenceProduct> source) {
    final needle = _query.trim().toLowerCase();
    return source
        .where((item) {
          if (needle.isNotEmpty) {
            final matchesName = item.name.toLowerCase().contains(needle);
            final matchesSku = item.sku.toLowerCase().contains(needle);
            if (!matchesName && !matchesSku) return false;
          }
          if (_selectedCategory != null && item.category != _selectedCategory) {
            return false;
          }
          if (_typeFilter == AdminProductTypeFilter.bundle &&
              item.isBundle != true) {
            return false;
          }
          if (_typeFilter == AdminProductTypeFilter.single &&
              item.isBundle == true) {
            return false;
          }
          switch (_statusFilter) {
            case AdminProductStatusFilter.active:
              return item.isActive == true;
            case AdminProductStatusFilter.archived:
              return item.isActive == false;
            case AdminProductStatusFilter.unknown:
              return item.isActive == null;
            case AdminProductStatusFilter.all:
              return true;
          }
        })
        .toList(growable: false);
  }

  void _resetCursor(VoidCallback apply) {
    setState(() {
      apply();
      _page = 1;
    });
  }

  @override
  Widget build(BuildContext context) {
    final phase = widget.state.phase;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildHeading(),
        const SizedBox(height: 18),
        if (phase != AdminReadPhase.ready)
          _buildNonReady(phase)
        else
          _buildCatalogPanel(widget.state.value ?? const []),
        const SizedBox(height: 16),
        const AdminNoticeBanner(
          title: 'Tips pengelolaan cepat',
          message:
              'Gunakan pencarian nama/SKU dan filter status untuk mempercepat pengecekan katalog. Penjelasan lengkap aturan stok tersedia di halaman Tentang.',
          icon: Icons.lightbulb_outline_rounded,
          tone: AdminPillTone.teal,
        ),
      ],
    );
  }

  Widget _buildHeading() {
    final total = widget.state.phase == AdminReadPhase.ready
        ? (widget.state.value?.length ?? 0)
        : null;
    final canAdd = !(widget.local && widget.onCreate == null);
    return StudioHeroBanner(
      key: const ValueKey('admin-products-studio-hero'),
      eyebrow: 'Katalog & Stok',
      eyebrowIcon: Icons.inventory_2_outlined,
      title: 'Produk',
      subtitle: widget.local
          ? 'Kelola harga, persediaan, dan status tayang produk.'
          : 'Pantau katalog kemasan, stok tersedia, dan status tayang SKU.',
      smallBackgroundAsset:
          'assets/hero_studio_preview/bg-admin-products-landscape-768.webp',
      largeBackgroundAsset:
          'assets/hero_studio_preview/bg-admin-products-landscape-1536.webp',
      typography: StudioHeroTypography.frostedPlate,
      contentMinHeightCompact: 148,
      contentMinHeightTablet: 174,
      contentMinHeightDesktop: 192,
      copyWidthFraction: 0.54,
      hugCopyWidth: true,
      metaChips: [
        if (total != null)
          StudioHeroMetaChip(
            icon: Icons.layers_outlined,
            label: '$total produk',
          ),
      ],
      bottomSlot: canAdd
          ? ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: AdminTokens.minTouch,
              ),
              child: FilledButton.icon(
                focusNode: _createFocusNode,
                style: FilledButton.styleFrom(
                  backgroundColor: AdminTokens.teal,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(
                      AdminTokens.controlRadius,
                    ),
                  ),
                ),
                onPressed: widget.local
                    ? widget.onCreate
                    : widget.state.phase == AdminReadPhase.denied
                    ? null
                    : () => showAdminProductEditorDrawer(
                        context: context,
                        returnFocusNode: _createFocusNode,
                      ),
                icon: const Icon(Icons.add_rounded, size: 19),
                label: const Text('Tambah produk'),
              ),
            )
          : null,
    );
  }

  Widget _buildNonReady(AdminReadPhase phase) {
    return switch (phase) {
      AdminReadPhase.loading => const AdminStatePanel(
        phase: AdminReadPhase.loading,
        title: 'Memuat daftar produk',
        message: '',
      ),
      AdminReadPhase.denied => const AdminStatePanel(
        phase: AdminReadPhase.denied,
        badgeLabel: 'Akses dibatasi',
        title: 'Akses tidak diizinkan',
        message: 'Akun ini belum memiliki izin untuk membuka katalog internal.',
      ),
      AdminReadPhase.error => AdminStatePanel(
        phase: AdminReadPhase.error,
        badgeLabel: 'Gangguan layanan',
        title: 'Katalog admin belum dapat dimuat',
        message:
            'Layanan katalog sedang tidak merespons. Coba muat ulang setelah koneksi pulih.',
        actionLabel: 'Coba lagi',
        onAction: widget.onRetryPreview,
      ),
      AdminReadPhase.empty => AdminStatePanel(
        phase: AdminReadPhase.empty,
        title: 'Belum ada produk',
        message: widget.local
            ? 'Belum ada produk pada katalog yang dapat diakses.'
            : 'Katalog masih kosong. Gunakan tombol Tambah produk untuk menyiapkan draft baru.',
      ),
      _ => const AdminStatePanel(
        phase: AdminReadPhase.unavailable,
        title: 'Layanan katalog belum aktif',
        message:
            'Daftar produk akan tampil begitu layanan backend selesai terhubung.',
      ),
    };
  }

  Widget _buildCatalogPanel(List<AdminReferenceProduct> allItems) {
    final items = _filtered(allItems);
    final totalPages = items.isEmpty ? 1 : (items.length / _pageSize).ceil();
    final currentPage = _page.clamp(1, totalPages);
    final start = (currentPage - 1) * _pageSize;
    final pageItems = items.isEmpty
        ? const <AdminReferenceProduct>[]
        : items.sublist(start, (start + _pageSize).clamp(0, items.length));
    final rowRange = items.isEmpty
        ? '0 dari ${allItems.length}'
        : '${start + 1}–${start + pageItems.length} dari ${items.length}';
    const rowLabel = 'produk';

    return AdminCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const AdminSectionHeader(
                  icon: Icons.view_list_rounded,
                  title: 'Daftar produk',
                  subtitle:
                      'Cari cepat berdasarkan nama, SKU, kategori, tipe, maupun status tayang.',
                ),
                const SizedBox(height: 14),
                _buildStatusQuickCards(allItems),
                const SizedBox(height: 14),
                AdminCatalogFilterBar(
                  searchController: _searchController,
                  selectedCategory: _selectedCategory,
                  typeFilter: _typeFilter,
                  statusFilter: _statusFilter,
                  categories: widget.local
                      ? (allItems.map((item) => item.category).toSet().toList()
                          ..sort())
                      : kAdminReferenceCategories,
                  onSearchChanged: (v) => _resetCursor(() => _query = v),
                  onCategoryChanged: (v) =>
                      _resetCursor(() => _selectedCategory = v),
                  inactiveLabel: widget.local ? 'Nonaktif' : 'Arsip',
                  onTypeChanged: (v) => _resetCursor(() => _typeFilter = v),
                  onStatusChanged: (v) => _resetCursor(() => _statusFilter = v),
                ),
              ],
            ),
          ),
          if (items.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
              child: AdminStatePanel(
                phase: AdminReadPhase.empty,
                icon: Icons.search_off_rounded,
                title: 'Tidak ada produk cocok',
                message:
                    'Ubah kata kunci pencarian atau reset filter kategori, tipe, dan status.',
                actionLabel: 'Reset filter',
                onAction: () {
                  _searchController.clear();
                  _resetCursor(() {
                    _query = '';
                    _selectedCategory = null;
                    _typeFilter = AdminProductTypeFilter.all;
                    _statusFilter = AdminProductStatusFilter.all;
                  });
                },
              ),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
                if (constraints.maxWidth >= 900 && scale < 1.5) {
                  return _buildDesktopTable(pageItems);
                }
                final twoCol = constraints.maxWidth >= 600 && scale < 1.5;
                return Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: _buildCardGrid(pageItems, twoCol: twoCol),
                );
              },
            ),
          const Divider(height: 1, color: AdminTokens.border),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 10,
              children: [
                Text(
                  '$rowRange $rowLabel',
                  style: const TextStyle(
                    color: AdminTokens.muted,
                    fontSize: 12.5,
                  ),
                ),
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    IconButton.outlined(
                      tooltip: 'Halaman sebelumnya',
                      onPressed: currentPage > 1
                          ? () => setState(() => _page = currentPage - 1)
                          : null,
                      icon: const Icon(Icons.arrow_back_rounded, size: 18),
                      constraints: const BoxConstraints(
                        minWidth: 44,
                        minHeight: 44,
                      ),
                    ),
                    Text(
                      'Halaman $currentPage/$totalPages',
                      style: const TextStyle(
                        color: AdminTokens.ink,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    IconButton.outlined(
                      tooltip: 'Halaman berikutnya',
                      onPressed: currentPage < totalPages
                          ? () => setState(() => _page = currentPage + 1)
                          : null,
                      icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                      constraints: const BoxConstraints(
                        minWidth: 44,
                        minHeight: 44,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDesktopTable(List<AdminReferenceProduct> pageItems) {
    const headerStyle = TextStyle(
      color: AdminTokens.muted,
      fontSize: 12,
      fontWeight: FontWeight.w700,
    );
    return Column(
      children: [
        Container(
          color: AdminTokens.surfaceMuted,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Row(
            children: [
              const Expanded(
                flex: 4,
                child: Text('Produk / SKU', style: headerStyle),
              ),
              const Expanded(
                flex: 2,
                child: Text('Kategori', style: headerStyle),
              ),
              const Expanded(flex: 1, child: Text('Harga', style: headerStyle)),
              const Expanded(flex: 1, child: Text('Berat', style: headerStyle)),
              const Expanded(
                flex: 2,
                child: Text('Stok / Reservasi / Tersedia', style: headerStyle),
              ),
              const Expanded(
                flex: 2,
                child: Text('Status', style: headerStyle),
              ),
              if (_showActions)
                const SizedBox(
                  width: 112,
                  child: Text('Aksi', style: headerStyle),
                ),
            ],
          ),
        ),
        const Divider(height: 1, color: AdminTokens.border),
        for (var i = 0; i < pageItems.length; i++) ...[
          if (i > 0) const Divider(height: 1, color: AdminTokens.border),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            child: Row(
              children: [
                Expanded(flex: 4, child: _productIdentity(pageItems[i])),
                Expanded(
                  flex: 2,
                  child: Text(
                    pageItems[i].category,
                    style: const TextStyle(
                      color: AdminTokens.inkSecondary,
                      fontSize: 13,
                    ),
                  ),
                ),
                Expanded(
                  flex: 1,
                  child: Text(
                    pageItems[i].price == null
                        ? '—'
                        : OngkirinFormatters.idr(pageItems[i].price!),
                    style: const TextStyle(
                      color: AdminTokens.ink,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                Expanded(
                  flex: 1,
                  child: Text(
                    pageItems[i].weightGrams == null
                        ? '—'
                        : '${pageItems[i].weightGrams} g',
                    style: const TextStyle(
                      color: AdminTokens.ink,
                      fontSize: 13,
                    ),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    _stockTriple(pageItems[i]),
                    style: const TextStyle(
                      color: AdminTokens.ink,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: _statusPill(pageItems[i].isActive),
                  ),
                ),
                if (_showActions)
                  SizedBox(
                    width: 112,
                    child: _rowActions(pageItems[i], compact: true),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildCardGrid(
    List<AdminReferenceProduct> pageItems, {
    required bool twoCol,
  }) {
    if (!twoCol) {
      return Column(
        children: [
          for (var i = 0; i < pageItems.length; i++) ...[
            if (i > 0) const SizedBox(height: 12),
            _productCard(pageItems[i]),
          ],
        ],
      );
    }
    final rows = <Widget>[];
    for (var i = 0; i < pageItems.length; i += 2) {
      if (i > 0) rows.add(const SizedBox(height: 12));
      rows.add(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: _productCard(pageItems[i])),
              const SizedBox(width: 12),
              Expanded(
                child: i + 1 < pageItems.length
                    ? _productCard(pageItems[i + 1])
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      );
    }
    return Column(children: rows);
  }

  Widget _productCard(AdminReferenceProduct item) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AdminTokens.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AdminTokens.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _productIdentity(item),
          const SizedBox(height: 12),
          Wrap(
            spacing: 16,
            runSpacing: 8,
            children: [
              _kv('Kategori', item.category),
              _kv(
                'Harga',
                item.price == null ? '—' : OngkirinFormatters.idr(item.price!),
              ),
              _kv(
                'Berat',
                item.weightGrams == null ? '—' : '${item.weightGrams} g',
              ),
              _kv('Stok / Reservasi / Tersedia', _stockTriple(item)),
            ],
          ),
          const SizedBox(height: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Status',
                style: TextStyle(
                  color: AdminTokens.muted,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              _statusPill(item.isActive),
            ],
          ),
          if (_showActions) ...[
            const SizedBox(height: 12),
            _rowActions(item, compact: false),
          ],
        ],
      ),
    );
  }

  Widget _productIdentity(AdminReferenceProduct item) {
    final (catIcon, catBg, catFg) = AdminTokens.categoryVisual(item.category);
    return Row(
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: catBg,
            borderRadius: BorderRadius.circular(11),
            border: Border.all(color: catFg.withAlpha(38)),
          ),
          alignment: Alignment.center,
          child:
              widget.local && widget.onPhotos != null && item.imageUrl != null
              ? ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.network(
                    item.imageUrl!,
                    width: 42,
                    height: 42,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) =>
                        Icon(catIcon, size: 20, color: catFg),
                  ),
                )
              : Icon(catIcon, size: 20, color: catFg),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(item.name, style: AdminTokens.cardTitleStyle),
              const SizedBox(height: 1),
              Text(
                '${item.sku} · ${item.unit}',
                style: const TextStyle(
                  color: AdminTokens.muted,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _kv(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: AdminTokens.muted,
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: const TextStyle(color: AdminTokens.ink, fontSize: 13),
        ),
      ],
    );
  }

  Widget _statusPill(bool? isActive) {
    if (isActive == true) {
      return const AdminStatusPill(
        label: 'Aktif',
        tone: AdminPillTone.success,
        compact: true,
      );
    }
    if (isActive == false) {
      return AdminStatusPill(
        label: widget.local ? 'Nonaktif' : 'Arsip',
        tone: AdminPillTone.neutral,
        compact: true,
      );
    }
    return const AdminStatusPill(
      label: 'Belum diketahui',
      tone: AdminPillTone.neutral,
      compact: true,
    );
  }

  Widget _rowActions(AdminReferenceProduct item, {required bool compact}) {
    if (widget.local) {
      if (item.id == null) {
        return const SizedBox.shrink();
      }
      final actions = <String, ValueChanged<AdminReferenceProduct>>{
        if (widget.onPhotos != null) 'Kelola foto': widget.onPhotos!,
        if (item.isBundle != true && widget.onStock != null)
          'Atur stok': widget.onStock!,
        if (item.isBundle != true && widget.onEdit != null)
          'Edit produk': widget.onEdit!,
        if (item.isBundle != true &&
            widget.onVisibility != null &&
            item.isActive != null)
          (item.isActive! ? 'Arsipkan' : 'Aktifkan'): widget.onVisibility!,
      };
      if (actions.isEmpty) return const SizedBox.shrink();
      if (actions.length == 1) {
        return OutlinedButton(
          onPressed: () => actions.values.single(item),
          child: Text(actions.keys.single),
        );
      }
      return PopupMenuButton<String>(
        tooltip: 'Aksi ${item.sku}',
        icon: const Icon(Icons.more_horiz_rounded),
        onSelected: (label) => actions[label]!(item),
        itemBuilder: (_) => [
          for (final label in actions.keys)
            PopupMenuItem(value: label, child: Text(label)),
        ],
      );
    }
    final previewBtn = OutlinedButton(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 38),
        foregroundColor: AdminTokens.ink,
        side: const BorderSide(color: AdminTokens.borderStrong),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        padding: const EdgeInsets.symmetric(horizontal: 10),
      ),
      onPressed: () =>
          showAdminProductEditorDrawer(context: context, existingProduct: item),
      child: const Text(
        'Preview',
        style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
      ),
    );
    final moreBtn = PopupMenuButton<String>(
      tooltip: 'Aksi preview ${item.sku}',
      icon: const Icon(Icons.more_horiz_rounded, size: 18),
      onSelected: (value) {
        if (value == 'stock') {
          showAdminStockAdjustmentDrawer(context: context, product: item);
        } else if (value == 'archive') {
          showAdminVisibilityConfirmDialog(context: context, product: item);
        }
      },
      itemBuilder: (_) => const [
        PopupMenuItem(
          value: 'stock',
          child: Row(
            children: [
              Icon(Icons.tune_rounded, size: 18),
              SizedBox(width: 8),
              Text('Sesuaikan stok'),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'archive',
          child: Row(
            children: [
              Icon(Icons.archive_outlined, size: 18),
              SizedBox(width: 8),
              Text('Arsip / aktifkan'),
            ],
          ),
        ),
      ],
    );
    if (compact) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(child: previewBtn),
          moreBtn,
        ],
      );
    }
    return Row(
      children: [
        Expanded(child: previewBtn),
        const SizedBox(width: 6),
        moreBtn,
      ],
    );
  }

  String _stockTriple(AdminReferenceProduct item) {
    final s = item.stock?.toString() ?? '—';
    final r = item.reservedStock?.toString() ?? '—';
    final a = item.availableQuantity?.toString() ?? '—';
    return '$s / $r / $a';
  }

  Widget _buildStatusQuickCards(List<AdminReferenceProduct> allItems) {
    final activeCount = allItems.where((p) => p.isActive == true).length;
    final inactiveCount = allItems.where((p) => p.isActive == false).length;
    final bundleCount = allItems.where((p) => p.isBundle == true).length;
    final cards = <(String, int, IconData, Color, bool, VoidCallback)>[
      (
        'Semua',
        allItems.length,
        Icons.apps_rounded,
        AdminTokens.teal,
        _statusFilter == AdminProductStatusFilter.all &&
            _typeFilter == AdminProductTypeFilter.all,
        () => _resetCursor(() {
          _statusFilter = AdminProductStatusFilter.all;
          _typeFilter = AdminProductTypeFilter.all;
        }),
      ),
      (
        'Aktif',
        activeCount,
        Icons.check_circle_outline_rounded,
        AdminTokens.successDot,
        _statusFilter == AdminProductStatusFilter.active,
        () => _resetCursor(() {
          _statusFilter = AdminProductStatusFilter.active;
          _typeFilter = AdminProductTypeFilter.all;
        }),
      ),
      (
        widget.local ? 'Nonaktif' : 'Arsip',
        inactiveCount,
        Icons.inventory_2_outlined,
        AdminTokens.neutralDot,
        _statusFilter == AdminProductStatusFilter.archived,
        () => _resetCursor(() {
          _statusFilter = AdminProductStatusFilter.archived;
          _typeFilter = AdminProductTypeFilter.all;
        }),
      ),
      (
        'Bundling',
        bundleCount,
        Icons.all_inbox_outlined,
        AdminTokens.infoDot,
        _typeFilter == AdminProductTypeFilter.bundle,
        () => _resetCursor(() {
          _typeFilter = AdminProductTypeFilter.bundle;
          _statusFilter = AdminProductStatusFilter.all;
        }),
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
        final w = constraints.maxWidth;
        final cols = w >= 660 && scale < 1.45 ? 4 : (w >= 280 ? 2 : 1);
        const gap = 10.0;
        final cardWidth = (w - gap * (cols - 1)) / cols;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final c in cards)
              SizedBox(
                width: cardWidth,
                child: _ProductQuickCard(
                  label: c.$1,
                  count: c.$2,
                  icon: c.$3,
                  accent: c.$4,
                  selected: c.$5,
                  onTap: c.$6,
                ),
              ),
          ],
        );
      },
    );
  }
}

class _ProductQuickCard extends StatefulWidget {
  const _ProductQuickCard({
    required this.label,
    required this.count,
    required this.icon,
    required this.accent,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final IconData icon;
  final Color accent;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_ProductQuickCard> createState() => _ProductQuickCardState();
}

class _ProductQuickCardState extends State<_ProductQuickCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final selected = widget.selected;
    final accent = widget.accent;
    return Semantics(
      button: true,
      selected: selected,
      child: MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: AnimatedContainer(
          duration: reduced ? Duration.zero : const Duration(milliseconds: 160),
          curve: Curves.easeOutCubic,
          transform: (!reduced && _hovered && !selected)
              ? Matrix4.translationValues(0, -1.5, 0)
              : Matrix4.identity(),
          decoration: BoxDecoration(
            gradient: selected
                ? LinearGradient(
                    colors: [
                      Color.alphaBlend(accent.withAlpha(30), Colors.white),
                      Colors.white,
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  )
                : null,
            color: selected
                ? null
                : (_hovered ? AdminTokens.surfaceMuted : Colors.white),
            borderRadius: BorderRadius.circular(13),
            border: Border.all(
              color: selected
                  ? accent
                  : (_hovered ? accent.withAlpha(110) : AdminTokens.border),
              width: selected ? 1.5 : 1,
            ),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: accent.withAlpha(28),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ]
                : const [],
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(13),
            child: InkWell(
              onTap: widget.onTap,
              borderRadius: BorderRadius.circular(13),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: selected ? accent : accent.withAlpha(24),
                        borderRadius: BorderRadius.circular(9),
                      ),
                      alignment: Alignment.center,
                      child: Icon(
                        widget.icon,
                        size: 16,
                        color: selected ? Colors.white : accent,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '${widget.count}',
                            style: const TextStyle(
                              color: AdminTokens.ink,
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              height: 1.05,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                          Text(
                            widget.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: selected
                                  ? AdminTokens.ink
                                  : AdminTokens.inkSecondary,
                              fontSize: 11.5,
                              fontWeight: selected
                                  ? FontWeight.w700
                                  : FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (selected)
                      Icon(Icons.check_circle_rounded, size: 16, color: accent),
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
