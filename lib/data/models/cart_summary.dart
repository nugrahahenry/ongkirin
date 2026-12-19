import 'cart_item.dart';

class CartSummary {
  final List<CartItem> items;

  const CartSummary(this.items);

  int get itemCount => items.fold(0, (total, item) => total + item.quantity);

  int get subtotal => items.fold(0, (total, item) => total + item.lineTotal);

  bool get hasUnavailableItems => items.any((item) => !item.isAvailable);

  bool get isEmpty => items.isEmpty;
}
