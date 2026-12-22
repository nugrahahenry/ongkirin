import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../data/models/catalog_category.dart';
import '../../data/models/catalog_query.dart';

class CatalogFilterSheet extends StatefulWidget {
  final CatalogQuery initialQuery;
  final List<CatalogCategory> categories;
  final String? pinnedCategorySlug;

  const CatalogFilterSheet({
    super.key,
    required this.initialQuery,
    required this.categories,
    this.pinnedCategorySlug,
  });

  @override
  State<CatalogFilterSheet> createState() => _CatalogFilterSheetState();
}

class _CatalogFilterSheetState extends State<CatalogFilterSheet> {
  late final TextEditingController _minController;
  late final TextEditingController _maxController;
  late Set<String> _categorySlugs;
  late bool _inStockOnly;
  late CatalogSort _sort;
  String? _validationMessage;

  @override
  void initState() {
    super.initState();
    _minController = TextEditingController(
      text: widget.initialQuery.minPrice?.toString() ?? '',
    );
    _maxController = TextEditingController(
      text: widget.initialQuery.maxPrice?.toString() ?? '',
    );
    _categorySlugs = {...widget.initialQuery.categorySlugs};
    _inStockOnly = widget.initialQuery.inStockOnly;
    _sort = widget.initialQuery.sort;
  }

  @override
  void dispose() {
    _minController.dispose();
    _maxController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.md,
          AppSpacing.lg,
          AppSpacing.xxl,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.slate200,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Filter dan urutkan',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                  ),
                ),
                TextButton(onPressed: _reset, child: const Text('Reset')),
              ],
            ),
            if (widget.categories.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.lg),
              const Text(
                'Kategori',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: widget.categories.map(_categoryChip).toList(),
              ),
            ],
            const SizedBox(height: AppSpacing.lg),
            const Text(
              'Rentang harga',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _minController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Minimum'),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: TextField(
                    controller: _maxController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Maksimum'),
                  ),
                ),
              ],
            ),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text('Tampilkan stok tersedia saja'),
              value: _inStockOnly,
              onChanged: (value) => setState(() => _inStockOnly = value),
            ),
            const SizedBox(height: AppSpacing.sm),
            const Text(
              'Urutkan',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            RadioGroup<CatalogSort>(
              groupValue: _sort,
              onChanged: (value) {
                if (value != null) setState(() => _sort = value);
              },
              child: Column(
                children:
                    [
                          const (CatalogSort.relevance, 'Relevan'),
                          const (CatalogSort.priceAscending, 'Harga terendah'),
                          const (
                            CatalogSort.priceDescending,
                            'Harga tertinggi',
                          ),
                        ]
                        .map(
                          (option) => RadioListTile<CatalogSort>(
                            contentPadding: EdgeInsets.zero,
                            title: Text(option.$2),
                            value: option.$1,
                          ),
                        )
                        .toList(),
              ),
            ),
            if (_validationMessage != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                _validationMessage!,
                style: const TextStyle(color: AppColors.error),
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            ConstrainedBox(
              constraints: const BoxConstraints(
                minWidth: double.infinity,
                minHeight: AppSizes.primaryActionMinHeight,
              ),
              child: FilledButton(
                onPressed: _apply,
                child: const Text('Terapkan filter'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _categoryChip(CatalogCategory category) {
    final pinned = category.slug == widget.pinnedCategorySlug;
    return FilterChip(
      label: Text(category.name),
      selected: pinned || _categorySlugs.contains(category.slug),
      onSelected: pinned
          ? null
          : (selected) {
              setState(() {
                if (selected) {
                  _categorySlugs.add(category.slug);
                } else {
                  _categorySlugs.remove(category.slug);
                }
              });
            },
    );
  }

  void _reset() {
    setState(() {
      _minController.clear();
      _maxController.clear();
      _categorySlugs = {
        if (widget.pinnedCategorySlug != null) widget.pinnedCategorySlug!,
      };
      _inStockOnly = false;
      _sort = CatalogSort.relevance;
      _validationMessage = null;
    });
  }

  void _apply() {
    final min = _parsePrice(_minController.text);
    final max = _parsePrice(_maxController.text);
    if (min == _invalid ||
        max == _invalid ||
        min != null && min < 0 ||
        max != null && max < 0) {
      setState(
        () => _validationMessage =
            'Masukkan harga dalam angka bulat nol atau lebih.',
      );
      return;
    }
    if (min != null && max != null && min > max) {
      setState(
        () => _validationMessage =
            'Harga minimum tidak boleh lebih besar dari maksimum.',
      );
      return;
    }
    final result = widget.initialQuery.copyWith(
      categorySlugs: _categorySlugs,
      minPrice: min,
      maxPrice: max,
      inStockOnly: _inStockOnly,
      sort: _sort,
    );
    Navigator.of(context).pop(result);
  }

  static const _invalid = -1;

  int? _parsePrice(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return null;
    final parsed = int.tryParse(trimmed);
    return parsed ?? _invalid;
  }
}
