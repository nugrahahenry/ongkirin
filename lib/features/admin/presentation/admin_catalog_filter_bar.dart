import 'package:flutter/material.dart';

import 'admin_preview_state.dart';
import 'admin_tokens.dart';

/// Filter controls for `AdminProductList`. Any change resets pagination cursor
/// (page 1 in offline preview).
class AdminCatalogFilterBar extends StatelessWidget {
  const AdminCatalogFilterBar({
    super.key,
    required this.searchController,
    required this.selectedCategory,
    required this.typeFilter,
    required this.statusFilter,
    required this.onSearchChanged,
    required this.onCategoryChanged,
    required this.onTypeChanged,
    required this.onStatusChanged,
  });

  final TextEditingController searchController;
  final String? selectedCategory;
  final AdminProductTypeFilter typeFilter;
  final AdminProductStatusFilter statusFilter;
  final ValueChanged<String> onSearchChanged;
  final ValueChanged<String?> onCategoryChanged;
  final ValueChanged<AdminProductTypeFilter> onTypeChanged;
  final ValueChanged<AdminProductStatusFilter> onStatusChanged;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
        final w = constraints.maxWidth;
        final searchField = _labeled(
          'Pencarian',
          TextField(
            key: const ValueKey('admin-product-search'),
            controller: searchController,
            onChanged: onSearchChanged,
            decoration: InputDecoration(
              hintText: 'Cari nama atau SKU...',
              prefixIcon: const Icon(
                Icons.search_rounded,
                size: 19,
                color: AdminTokens.teal,
              ),
              suffixIcon: searchController.text.isNotEmpty
                  ? IconButton(
                      tooltip: 'Hapus pencarian',
                      onPressed: () {
                        searchController.clear();
                        onSearchChanged('');
                      },
                      icon: const Icon(Icons.close_rounded, size: 17),
                    )
                  : null,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 13,
              ),
            ),
          ),
        );
        final categoryField = _labeled(
          'Kategori',
          DropdownButtonFormField<String>(
            key: const ValueKey('admin-product-category-filter'),
            initialValue: selectedCategory ?? '',
            isExpanded: true,
            decoration: const InputDecoration(
              prefixIcon: Icon(
                Icons.category_outlined,
                size: 18,
                color: AdminTokens.teal,
              ),
              isDense: true,
              contentPadding: EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 12,
              ),
            ),
            items: [
              const DropdownMenuItem(
                value: '',
                child: Text('Semua kategori', overflow: TextOverflow.ellipsis),
              ),
              for (final cat in kAdminReferenceCategories)
                DropdownMenuItem(
                  value: cat,
                  child: Text(cat, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (v) =>
                onCategoryChanged((v == null || v.isEmpty) ? null : v),
          ),
        );
        final typeField = _labeled(
          'Tipe',
          DropdownButtonFormField<AdminProductTypeFilter>(
            key: const ValueKey('admin-product-type-filter'),
            initialValue: typeFilter,
            isExpanded: true,
            decoration: const InputDecoration(
              prefixIcon: Icon(
                Icons.widgets_outlined,
                size: 18,
                color: AdminTokens.teal,
              ),
              isDense: true,
              contentPadding: EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 12,
              ),
            ),
            items: const [
              DropdownMenuItem(
                value: AdminProductTypeFilter.all,
                child: Text('Semua tipe', overflow: TextOverflow.ellipsis),
              ),
              DropdownMenuItem(
                value: AdminProductTypeFilter.single,
                child: Text('Single SKU', overflow: TextOverflow.ellipsis),
              ),
              DropdownMenuItem(
                value: AdminProductTypeFilter.bundle,
                child: Text('Bundle', overflow: TextOverflow.ellipsis),
              ),
            ],
            onChanged: (v) {
              if (v != null) onTypeChanged(v);
            },
          ),
        );
        final statusField = _labeled(
          'Status',
          DropdownButtonFormField<AdminProductStatusFilter>(
            key: const ValueKey('admin-product-status-filter'),
            initialValue: statusFilter,
            isExpanded: true,
            decoration: const InputDecoration(
              prefixIcon: Icon(
                Icons.tune_rounded,
                size: 18,
                color: AdminTokens.teal,
              ),
              isDense: true,
              contentPadding: EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 12,
              ),
            ),
            items: const [
              DropdownMenuItem(
                value: AdminProductStatusFilter.all,
                child: Text('Semua status', overflow: TextOverflow.ellipsis),
              ),
              DropdownMenuItem(
                value: AdminProductStatusFilter.active,
                child: Text('Aktif', overflow: TextOverflow.ellipsis),
              ),
              DropdownMenuItem(
                value: AdminProductStatusFilter.archived,
                child: Text('Arsip', overflow: TextOverflow.ellipsis),
              ),
              DropdownMenuItem(
                value: AdminProductStatusFilter.unknown,
                child: Text('Belum diketahui', overflow: TextOverflow.ellipsis),
              ),
            ],
            onChanged: (v) {
              if (v != null) onStatusChanged(v);
            },
          ),
        );

        if (w >= 920 && scale < 1.4) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(flex: 3, child: searchField),
              const SizedBox(width: 12),
              Expanded(flex: 2, child: categoryField),
              const SizedBox(width: 12),
              Expanded(flex: 2, child: typeField),
              const SizedBox(width: 12),
              Expanded(flex: 2, child: statusField),
            ],
          );
        }
        if (w >= 520 && scale < 1.6) {
          return Column(
            children: [
              Row(
                children: [
                  Expanded(child: searchField),
                  const SizedBox(width: 12),
                  Expanded(child: categoryField),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: typeField),
                  const SizedBox(width: 12),
                  Expanded(child: statusField),
                ],
              ),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            searchField,
            const SizedBox(height: 12),
            categoryField,
            const SizedBox(height: 12),
            typeField,
            const SizedBox(height: 12),
            statusField,
          ],
        );
      },
    );
  }

  Widget _labeled(String label, Widget field) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: AdminTokens.ink,
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        field,
      ],
    );
  }
}
