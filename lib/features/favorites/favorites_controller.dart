import 'package:flutter/foundation.dart';

import '../../data/models/favorite_item.dart';
import '../../data/services/supabase_rest_service.dart';

/// Shared, account-scoped favorite state. The route remains gated until E2
/// favorite ownership and runtime RLS evidence are verified.
class FavoritesController extends ChangeNotifier {
  final SupabaseRestService service;

  FavoritesController({required this.service});

  List<FavoriteItem> items = const [];
  final pendingProductIds = <String>{};
  bool isLoading = false;
  String? errorMessage;
  int _accountEpoch = 0;
  int _requestEpoch = 0;
  bool _disposed = false;

  Set<String> get productIds => items.map((item) => item.productId).toSet();

  Future<void> load() async {
    if (!service.isSignedIn) {
      clearForAccountChange();
      return;
    }
    final request = ++_requestEpoch;
    final account = _accountEpoch;
    isLoading = true;
    errorMessage = null;
    notifyListeners();
    try {
      final result = await service.fetchFavorites();
      if (!_isCurrent(request, account)) return;
      items = List.unmodifiable(result);
    } on SupabaseRestException catch (error) {
      if (!_isCurrent(request, account)) return;
      errorMessage = error.message;
    } catch (_) {
      if (!_isCurrent(request, account)) return;
      errorMessage = 'Favorit belum dapat dimuat. Coba lagi.';
    } finally {
      if (_isCurrent(request, account)) {
        isLoading = false;
        notifyListeners();
      }
    }
  }

  Future<void> toggle(String productId) async {
    final id = productId.trim();
    if (id.isEmpty || pendingProductIds.contains(id) || !service.isSignedIn) {
      return;
    }
    final alreadyFavorite = productIds.contains(id);
    final request = ++_requestEpoch;
    final account = _accountEpoch;
    pendingProductIds.add(id);
    errorMessage = null;
    notifyListeners();
    try {
      if (alreadyFavorite) {
        await service.removeFavorite(id);
      } else {
        await service.addFavorite(id);
      }
      if (!_isCurrent(request, account)) return;
      await load();
    } on SupabaseRestException catch (error) {
      if (_isCurrent(request, account)) errorMessage = error.message;
    } catch (_) {
      if (_isCurrent(request, account)) {
        errorMessage = 'Favorit belum dapat diperbarui. Coba lagi.';
      }
    } finally {
      pendingProductIds.remove(id);
      if (_isCurrent(request, account)) notifyListeners();
    }
  }

  void clearForAccountChange() {
    _accountEpoch++;
    _requestEpoch++;
    items = const [];
    pendingProductIds.clear();
    isLoading = false;
    errorMessage = null;
    notifyListeners();
  }

  bool _isCurrent(int request, int account) {
    return !_disposed && request == _requestEpoch && account == _accountEpoch;
  }

  @override
  void dispose() {
    _disposed = true;
    _requestEpoch++;
    super.dispose();
  }
}
