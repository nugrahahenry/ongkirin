import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/errors/api_exception.dart';
import '../../data/models/location_reference.dart';
import '../../data/services/rajaongkir_service.dart';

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
        setState(() => _error = error.message);
      }
    } on Exception {
      if (mounted && requestEpoch == _searchEpoch) {
        setState(() => _error = 'Pencarian gagal. Coba lagi.');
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
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 12, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        widget.title,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    IconButton(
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
                              avatar: const Icon(
                                Icons.history_rounded,
                                size: 16,
                              ),
                              label: Text(location.name),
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
                    ? const Center(child: CircularProgressIndicator())
                    : _results.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(32),
                          child: Text(
                            _hasSearched
                                ? 'Lokasi tidak ditemukan. Coba kata kunci lain.'
                                : 'Cari kota atau kecamatan yang sesuai.',
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Color(0xFF64748B)),
                          ),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                        itemCount: _results.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final item = _results[index];
                          return ListTile(
                            tileColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            leading: const CircleAvatar(
                              backgroundColor: Color(0xFFE6FFFB),
                              child: Icon(
                                Icons.location_on_rounded,
                                color: Color(0xFF0F766E),
                              ),
                            ),
                            title: Text(
                              item.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            subtitle: Text(item.hierarchyLabel),
                            onTap: () => Navigator.pop(context, item),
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
}
