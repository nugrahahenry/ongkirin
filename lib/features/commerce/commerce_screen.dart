import 'package:flutter/material.dart';

import '../../data/models/product.dart';
import '../catalog/catalog_controller.dart';
import '../catalog/catalog_screen.dart';
import 'commerce_controller.dart';

/// Compatibility entry point for callers that still use the commerce feature
/// name. Catalog state is intentionally injected separately from cart state.
class CommerceScreen extends StatelessWidget {
  final CommerceController controller;
  final CatalogController catalogController;
  final VoidCallback onOpenAccount;
  final ValueChanged<Product> onOpenProduct;
  final VoidCallback? onOpenCart;

  const CommerceScreen({
    super.key,
    required this.controller,
    required this.catalogController,
    required this.onOpenAccount,
    required this.onOpenProduct,
    this.onOpenCart,
  });

  @override
  Widget build(BuildContext context) {
    return CatalogScreen(
      catalogController: catalogController,
      commerceController: controller,
      onOpenAccount: onOpenAccount,
      onOpenProduct: onOpenProduct,
      onOpenCart: onOpenCart,
    );
  }
}
