import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/errors/api_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/asset_artwork.dart';
import '../../core/widgets/ongkirin_skeleton.dart';
import '../../data/models/location_reference.dart';
import '../../data/services/rajaongkir_service.dart';
import 'location_permission_dialog.dart';

class LocationSearchSheet extends StatefulWidget {
  final String apiKey;
  final RajaOngkirService service;
  final String title;
  final List<LocationReference> recentLocations;
  final Future<LocationReference> Function()? onUseCurrentLocation;

  const LocationSearchSheet({
    super.key,
    required this.apiKey,
    required this.service,
    required this.title,
    this.recentLocations = const [],
    this.onUseCurrentLocation,
  });

  @override
  State<LocationSearchSheet> createState() => _LocationSearchSheetState();
}

class _LocationSearchSheetState extends State<LocationSearchSheet> {
  final _queryController = TextEditingController();
  List<LocationReference> _results = const [];
  bool _loading = false;
  bool _hasSearched = false;
  String? _error;
  Timer? _debounce;
  int _searchEpoch = 0;

  @override
  void dispose() {
    _debounce?.cancel();
    _queryController.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    _debounce?.cancel();
    final requestEpoch = ++_searchEpoch;
    final query = _queryController.text.trim();
    if (query.length < 2) {
      if (mounted) {
        setState(() {
          _loading = false;
          _results = const [];
          _hasSearched = false;
          _error = 'Masukkan minimal 2 karakter.';
        });
      }
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await widget.service.searchLocations(
        apiKey: widget.apiKey,
        query: query,
      );
      if (mounted && requestEpoch == _searchEpoch) {
        setState(() {
          _results = results;
          _hasSearched = true;
        });
      }
    } on ApiException catch (error) {
      if (mounted && requestEpoch == _searchEpoch) {
        setState(() {
          _results = const [];
          _hasSearched = false;
          _error = error.message;
        });
      }
    } on Exception {
      if (mounted && requestEpoch == _searchEpoch) {
        setState(() {
          _results = const [];
          _hasSearched = false;
          _error = 'Pencarian gagal. Coba lagi.';
        });
      }
    } finally {
      if (mounted && requestEpoch == _searchEpoch) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _useCurrentLocation() async {
    final callback = widget.onUseCurrentLocation;
    if (callback == null) return;
    final allowed = await showLocationPermissionSheet(context);
    if (!allowed || !mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await callback();
      if (mounted) Navigator.pop(context, result);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } on StateError catch (error) {
      if (mounted) {
        setState(() => _error = '$error'.replaceFirst('Bad state: ', ''));
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Lokasi otomatis gagal. Cari secara manual.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.78,
          child: Column(
            children: [
              const SizedBox(height: AppSpacing.sm + 2),
              Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.slate200,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 12, 12),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [AppColors.mint, Color(0xFFCCEBE0)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      alignment: Alignment.center,
                      child: const Icon(
                        Icons.location_on_rounded,
                        color: AppColors.teal700,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm + 2),
                    Expanded(
                      child: Text(
                        widget.title,
                        style: const TextStyle(
                          color: AppColors.navy900,
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -.2,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Tutup',
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: TextField(
                  controller: _queryController,
                  autofocus: true,
                  textInputAction: TextInputAction.search,
                  onChanged: (value) {
                    _searchEpoch++;
                    _debounce?.cancel();
                    if (_error != null || value.trim().length < 2) {
                      setState(() {
                        _error = null;
                        _results = value.trim().length < 2
                            ? const []
                            : _results;
                        _hasSearched = value.trim().length >= 2 && _hasSearched;
                      });
                    }
                    if (value.trim().length >= 2) {
                      _debounce = Timer(
                        const Duration(milliseconds: 350),
                        _search,
                      );
                    } else {
                      _searchEpoch++;
                      _loading = false;
                    }
                  },
                  onSubmitted: (_) => _search(),
                  decoration: InputDecoration(
                    hintText: 'Cari kota atau kecamatan',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: IconButton(
                      onPressed: _search,
                      icon: const Icon(Icons.arrow_forward_rounded),
                    ),
                    errorText: _error,
                    errorMaxLines: 3,
                  ),
                ),
              ),
              if (widget.onUseCurrentLocation != null) ...[
                const SizedBox(height: 10),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _loading ? null : _useCurrentLocation,
                      icon: _loading
                          ? const SizedBox(
                              height: 16,
                              width: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.my_location_rounded),
                      label: Text(
                        _loading
                            ? 'Mendeteksi lokasi...'
                            : 'Gunakan lokasi saya',
                      ),
                    ),
                  ),
                ),
              ],
              if (widget.recentLocations.isNotEmpty) ...[
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Text(
                      'Tujuan terakhir',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Row(
                    children: widget.recentLocations
                        .map(
                          (location) => Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ActionChip(
                              backgroundColor: AppColors.mint,
                              side: const BorderSide(color: Color(0xFFC8E7DC)),
                              avatar: const Icon(
                                Icons.history_rounded,
                                size: 16,
                                color: AppColors.teal700,
                              ),
                              label: Text(
                                location.name,
                                style: const TextStyle(
                                  color: AppColors.navy900,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              onPressed: () => Navigator.pop(context, location),
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Expanded(
                child: _loading
                    ? _buildLoadingSkeleton()
                    : _results.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(32),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (_hasSearched)
                                SizedBox(
                                  width: 112,
                                  height: 112,
                                  child: AssetArtwork(
                                    key: const ValueKey(
                                      'location-search-empty-artwork',
                                    ),
                                    assetPath:
                                        'assets/states/state-location-search-empty-512.webp',
                                    semanticLabel:
                                        'Ilustrasi lokasi tidak ditemukan',
                                    fit: BoxFit.contain,
                                    fallbackBuilder: (_) => Container(
                                      width: 54,
                                      height: 54,
                                      decoration: const BoxDecoration(
                                        color: AppColors.mint,
                                        shape: BoxShape.circle,
                                      ),
                                      alignment: Alignment.center,
                                      child: const Icon(
                                        Icons.location_off_outlined,
                                        color: AppColors.teal700,
                                        size: 26,
                                      ),
                                    ),
                                  ),
                                )
                              else
                                Container(
                                  width: 54,
                                  height: 54,
                                  decoration: const BoxDecoration(
                                    color: AppColors.mint,
                                    shape: BoxShape.circle,
                                  ),
                                  alignment: Alignment.center,
                                  child: const Icon(
                                    Icons.search_rounded,
                                    color: AppColors.teal700,
                                    size: 26,
                                  ),
                                ),
                              const SizedBox(height: AppSpacing.md),
                              Text(
                                _hasSearched
                                    ? 'Lokasi tidak ditemukan. Coba kata kunci lain.'
                                    : 'Cari kota atau kecamatan yang sesuai.',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: AppColors.slate500,
                                  height: 1.4,
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                        itemCount: _results.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final item = _results[index];
                          return Container(
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: const Color(0xFFE2ECE8),
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: AppColors.navy900.withAlpha(8),
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Material(
                              color: Colors.transparent,
                              borderRadius: BorderRadius.circular(14),
                              child: ListTile(
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                leading: Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    color: AppColors.mint,
                                    borderRadius: BorderRadius.circular(11),
                                  ),
                                  alignment: Alignment.center,
                                  child: const Icon(
                                    Icons.location_on_rounded,
                                    color: AppColors.teal700,
                                    size: 20,
                                  ),
                                ),
                                title: Text(
                                  item.name,
                                  style: const TextStyle(
                                    color: AppColors.navy900,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                subtitle: Text(
                                  item.hierarchyLabel,
                                  style: const TextStyle(
                                    color: AppColors.slate500,
                                    fontSize: 12.5,
                                  ),
                                ),
                                trailing: const Icon(
                                  Icons.chevron_right_rounded,
                                  color: AppColors.slate500,
                                ),
                                onTap: () => Navigator.pop(context, item),
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLoadingSkeleton() {
    return Semantics(
      label: 'Mencari lokasi',
      child: OngkirinShimmer(
        child: ListView.separated(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          physics: const NeverScrollableScrollPhysics(),
          itemCount: 4,
          separatorBuilder: (_, _) => const SizedBox(height: 8),
          itemBuilder: (_, _) => Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE2ECE8)),
            ),
            child: const Row(
              children: [
                SkeletonBox(width: 40, height: 40, radius: 11),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FractionallySizedBox(
                        widthFactor: 0.52,
                        child: SkeletonBox(height: 13, radius: 99),
                      ),
                      SizedBox(height: 7),
                      FractionallySizedBox(
                        widthFactor: 0.82,
                        child: SkeletonBox(height: 11, radius: 99),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
