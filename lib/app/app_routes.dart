sealed class AppRouteIntent {
  const AppRouteIntent();
}

final class CalculatorIntent extends AppRouteIntent {
  const CalculatorIntent();
}

final class AccountIntent extends AppRouteIntent {
  const AccountIntent();
}

final class OrdersIntent extends AppRouteIntent {
  const OrdersIntent();
}

final class ProductDetailIntent extends AppRouteIntent {
  final String productId;
  final String? origin;

  const ProductDetailIntent(this.productId, {this.origin});
}

final class CartIntent extends AppRouteIntent {
  const CartIntent();
}

final class FavoritesIntent extends AppRouteIntent {
  const FavoritesIntent();
}
