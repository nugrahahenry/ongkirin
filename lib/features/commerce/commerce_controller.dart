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
  bool isLoading = false;
  String? errorMessage;

  CartSummary get cart => CartSummary(cartItems);

  Future<void> loadCatalog({String? search}) async {
    await _run(() async {
      products = await service.fetchProducts(search: search);
    });
  }

  Future<void> loadAccountData() async {
    await _run(() async {
      addresses = await service.fetchAddresses();
      cartItems = await service.fetchCart();
      orders = await service.fetchOrders();
    });
  }

  Future<void> refreshCart() async {
    await _run(() async {
      cartItems = await service.fetchCart();
    });
  }

  Future<void> addProductToCart({
    required String productId,
    int quantity = 1,
  }) async {
    final record = visits?.afterAdd(productId);
    await _run(() async {
      await service.addToCart(productId: productId, quantity: quantity);
      record?.call();
      cartItems = await service.fetchCart();
    });
  }

  Future<void> updateCartQuantity({
    required String cartItemId,
    required int quantity,
  }) async {
    await _run(() async {
      await service.updateCartQuantity(
        cartItemId: cartItemId,
        quantity: quantity,
      );
      cartItems = await service.fetchCart();
    });
  }

  Future<void> removeFromCart(String cartItemId) async {
    await _run(() async {
      await service.removeFromCart(cartItemId);
      cartItems = await service.fetchCart();
    });
  }

  void clearError() {
    errorMessage = null;
    notifyListeners();
  }

  void clearAccountData() {
    visits?.reset();
    addresses = const [];
    cartItems = const [];
    orders = const [];
    errorMessage = null;
    notifyListeners();
  }

  Future<void> _run(Future<void> Function() action) async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();
    try {
      await action();
    } on SupabaseRestException catch (error) {
      errorMessage = error.message;
    } catch (_) {
      errorMessage =
          'Data akun tidak dapat dimuat. Periksa koneksi lalu coba lagi.';
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }
}
