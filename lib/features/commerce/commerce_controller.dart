import 'package:flutter/foundation.dart';

import '../../data/models/cart_item.dart';
import '../../data/models/cart_summary.dart';
import '../../data/models/order_summary.dart';
import '../../data/models/product.dart';
import '../../data/models/user_address.dart';
import '../../data/services/supabase_rest_service.dart';
import '../../data/services/marketing_visits.dart';

class CommerceController extends ChangeNotifier {
  final SupabaseRestService service;

  final MarketingVisits? visits;

  CommerceController({required this.service, this.visits});

  List<Product> products = const [];
  List<UserAddress> addresses = const [];
  List<CartItem> cartItems = const [];
  List<OrderSummary> orders = const [];
  int _generation = 0;
  int _pending = 0;
  int _cartRead = 0;
  bool get isLoading => _pending > 0;
  String? errorMessage;

  CartSummary get cart => CartSummary(cartItems);

  Future<void> loadCatalog({String? search}) async {
    await _run((current) async {
      final result = await service.fetchProducts(search: search);
      if (current()) products = result;
    });
  }

  Future<void> loadAccountData() async {
    await _run((current) async {
      final destinations = await service.fetchAddresses();
      if (!current()) return;
      addresses = destinations;
      if (current()) await _readCart(current);
      if (!current()) return;
      final history = await service.fetchOrders();
      if (current()) orders = history;
    });
  }

  Future<void> refreshCart() async {
    await _run((current) async {
      if (current()) await _readCart(current);
    });
  }

  Future<void> addProductToCart({
    required String productId,
    int quantity = 1,
  }) async {
    final record = visits?.afterAdd(productId);
    await _run((current) async {
      await service.addToCart(productId: productId, quantity: quantity);
      if (current()) record?.call();
      if (current()) await _readCart(current);
    });
  }

  Future<void> updateCartQuantity({
    required String cartItemId,
    required int quantity,
  }) async {
    await _run((current) async {
      await service.updateCartQuantity(
        cartItemId: cartItemId,
        quantity: quantity,
      );
      if (current()) await _readCart(current);
    });
  }

  Future<void> removeFromCart(String cartItemId) async {
    await _run((current) async {
      await service.removeFromCart(cartItemId);
      if (current()) await _readCart(current);
    });
  }

  void clearError() {
    errorMessage = null;
    notifyListeners();
  }

  void clearAccountData() {
    _generation++;
    _pending = 0;
    visits?.reset();
    addresses = const [];
    cartItems = const [];
    orders = const [];
    errorMessage = null;
    notifyListeners();
  }

  // Discard late responses after an account switch or a newer cart read.
  Future<void> _readCart(bool Function() current) async {
    final serial = ++_cartRead;
    final items = await service.fetchCart();
    if (current() && serial == _cartRead) cartItems = items;
  }

  Future<void> _run(
    Future<void> Function(bool Function() current) action,
  ) async {
    final generation = _generation;
    bool current() => generation == _generation;
    _pending++;
    errorMessage = null;
    notifyListeners();
    try {
      await action(current);
    } on SupabaseRestException catch (error) {
      if (current()) errorMessage = error.message;
    } catch (_) {
      if (current()) {
        errorMessage =
            'Data akun tidak dapat dimuat. Periksa koneksi lalu coba lagi.';
      }
    } finally {
      if (current()) {
        _pending--;
        notifyListeners();
      }
    }
  }
}
