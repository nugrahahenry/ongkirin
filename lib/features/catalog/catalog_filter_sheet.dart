import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/ongkirin_components.dart';
import '../../data/models/catalog_category.dart';
import '../../data/models/catalog_query.dart';

/// Filter & sort bottom sheet modeled on `ui-filter-sort.png`.
/// Keeps only verified [CatalogSort] and [CatalogQuery] fields.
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

  static const _pricePresets = <({String label, int? min, int? max})>[
    (label: '< Rp20rb', min: null, max: 20000),
    (label: 'Rp20rb–100rb', min: 20000, max: 100000),
    (label: '> Rp100rb', min: 100000, max: null),
  ];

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
    final maxHeight = MediaQuery.sizeOf(context).height * 0.88;
    return Material(
      color: Colors.white,
      borderRadius: const BorderRadius.vertical(
        top: Radius.circular(AppRadii.sheet),
      ),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.sm + 2,
                  AppSpacing.sm,
                  AppSpacing.sm,
                ),
                child: Column(
                  children: [
                    Container(
                      width: 42,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.slate200,
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm + 2),
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Filter & Urutkan',
                            style: TextStyle(
                              color: AppColors.navy900,
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -.3,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Tutup',
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(
                            Icons.close_rounded,
                            color: AppColors.navy900,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const Divider(height: 1, color: Color(0xFFE6EFEC)),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.md,
                    AppSpacing.lg,
                    AppSpacing.md,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (widget.categories.isNotEmpty) ...[
                        const Text(
                          'Kategori',
                          style: TextStyle(
                            color: AppColors.navy900,
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm + 2),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              for (
                                var i = 0;
                                i < widget.categories.length;
                                i++
                              ) ...[
                                if (i > 0) const SizedBox(width: AppSpacing.sm),
                                _categoryTile(widget.categories[i]),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                      ],
                      const Text(
                        'Rentang Harga',
                        style: TextStyle(
                          color: AppColors.navy900,
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.xs,
                        children: _pricePresets.map(_presetChip).toList(),
                      ),
                      const SizedBox(height: AppSpacing.sm + 2),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _minController,
                              keyboardType: TextInputType.number,
                              onChanged: (_) =>
                                  setState(() => _validationMessage = null),
                              decoration: const InputDecoration(
                                labelText: 'Minimum',
                                prefixText: 'Rp ',
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: TextField(
                              controller: _maxController,
                              keyboardType: TextInputType.number,
                              onChanged: (_) =>
                                  setState(() => _validationMessage = null),
                              decoration: const InputDecoration(
                                labelText: 'Maksimum',
                                prefixText: 'Rp ',
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      const Text(
                        'Ketersediaan Stok',
                        style: TextStyle(
                          color: AppColors.navy900,
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Container(
                        decoration: BoxDecoration(
                          color: _inStockOnly
                              ? AppColors.mint
                              : AppColors.slate50,
                          borderRadius: BorderRadius.circular(AppRadii.input),
                          border: Border.all(
                            color: _inStockOnly
                                ? const Color(0xFF9CD4C1)
                                : const Color(0xFFE2ECE8),
                          ),
                        ),
                        child: SwitchListTile.adaptive(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.md,
                          ),
                          title: const Text(
                            'Hanya tampilkan produk tersedia',
                            style: TextStyle(
                              color: AppColors.navy900,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          value: _inStockOnly,
                          onChanged: (value) =>
                              setState(() => _inStockOnly = value),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      const Text(
                        'Urutkan Produk',
                        style: TextStyle(
                          color: AppColors.navy900,
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      RadioGroup<CatalogSort>(
                        groupValue: _sort,
                        onChanged: (value) {
                          if (value != null) setState(() => _sort = value);
                        },
                        child: Column(
                          children: const [
                            (CatalogSort.relevance, 'Paling relevan'),
                            (CatalogSort.priceAscending, 'Harga terendah'),
                            (CatalogSort.priceDescending, 'Harga tertinggi'),
                          ].map(_sortOptionCard).toList(),
                        ),
                      ),
                      if (_validationMessage != null) ...[
                        const SizedBox(height: AppSpacing.sm),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(AppSpacing.sm + 2),
                          decoration: BoxDecoration(
                            color: AppColors.error.withAlpha(18),
                            borderRadius: BorderRadius.circular(AppRadii.input),
                          ),
                          child: Text(
                            _validationMessage!,
                            style: const TextStyle(
                              color: AppColors.error,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.sm + 4,
                  AppSpacing.lg,
                  AppSpacing.md,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  border: const Border(
                    top: BorderSide(color: Color(0xFFE6EFEC)),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.navy900.withAlpha(10),
                      blurRadius: 12,
                      offset: const Offset(0, -3),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          minHeight: AppSizes.primaryActionMinHeight,
                        ),
                        child: OutlinedButton(
                          onPressed: _reset,
                          child: const Text('Reset'),
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm + 2),
                    Expanded(
                      flex: 2,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          minHeight: AppSizes.primaryActionMinHeight,
                        ),
                        child: FilledButton(
                          onPressed: _apply,
                          child: const Text('Terapkan'),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _categoryTile(CatalogCategory category) {
    final pinned = category.slug == widget.pinnedCategorySlug;
    final selected = pinned || _categorySlugs.contains(category.slug);
    final asset = ongkirinCategoryAsset(category.slug);
    final accent = ongkirinCategoryAccent(category.slug);
    return Semantics(
      button: true,
      selected: selected,
      label: category.name,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: pinned
            ? null
            : () {
                setState(() {
                  if (selected) {
                    _categorySlugs.remove(category.slug);
                  } else {
                    _categorySlugs.add(category.slug);
                  }
                });
              },
        child: SizedBox(
          width: 78,
          child: Column(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    width: 68,
                    height: 68,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      gradient: ongkirinCategoryGradient(category.slug),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: selected
                            ? AppColors.teal700
                            : const Color(0xFFE2ECE8),
                        width: selected ? 2 : 1,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: asset != null
                        ? Image.asset(
                            asset,
                            fit: BoxFit.contain,
                            excludeFromSemantics: true,
                            errorBuilder: (_, _, _) => Icon(
                              ongkirinCategoryIcon(category.slug),
                              color: accent,
                              size: 28,
                            ),
                          )
                        : Icon(
                            ongkirinCategoryIcon(category.slug),
                            color: accent,
                            size: 28,
                          ),
                  ),
                  if (selected)
                    Positioned(
                      right: -4,
                      top: -4,
                      child: Container(
                        width: 20,
                        height: 20,
                        decoration: BoxDecoration(
                          color: AppColors.teal700,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 1.5),
                        ),
                        child: const Icon(
                          Icons.check_rounded,
                          size: 12,
                          color: Colors.white,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                category.name,
                maxLines: 2,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: selected ? AppColors.teal700 : AppColors.navy900,
                  fontSize: 11,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  height: 1.15,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _presetChip(({String label, int? min, int? max}) preset) {
    final active =
        _minController.text.trim() == (preset.min?.toString() ?? '') &&
        _maxController.text.trim() == (preset.max?.toString() ?? '');
    return ChoiceChip(
      label: Text(preset.label),
      selected: active,
      onSelected: (_) {
        setState(() {
          _minController.text = active ? '' : (preset.min?.toString() ?? '');
          _maxController.text = active ? '' : (preset.max?.toString() ?? '');
          _validationMessage = null;
        });
      },
    );
  }

  Widget _sortOptionCard((CatalogSort, String) option) {
    final selected = _sort == option.$1;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Container(
        decoration: BoxDecoration(
          color: selected ? AppColors.mint : Colors.white,
          borderRadius: BorderRadius.circular(AppRadii.input),
          border: Border.all(
            color: selected ? const Color(0xFF9CD4C1) : const Color(0xFFE2ECE8),
          ),
        ),
        child: RadioListTile<CatalogSort>(
          controlAffinity: ListTileControlAffinity.trailing,
          contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          title: Text(
            option.$2,
            style: TextStyle(
              color: selected ? AppColors.teal700 : AppColors.navy900,
              fontSize: 13.5,
              fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
            ),
          ),
          value: option.$1,
        ),
      ),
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
