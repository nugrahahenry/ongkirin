import 'package:flutter/foundation.dart';

import '../../data/models/bundle_item.dart';
import '../../data/models/product.dart';
import '../../data/models/product_image.dart';
import '../../data/services/supabase_rest_service.dart';

class ProductDetailController extends ChangeNotifier {
  final SupabaseRestService service;
  final String productId;

  Product? product;
  List<ProductImage> images = const [];
  List<BundleItem> bundleItems = const [];
  int selectedImageIndex = 0;
  bool isLoading = false;
  bool isRefreshing = false;
  bool bundleDataUnavailable = false;
  String? errorMessage;
  int _requestEpoch = 0;
  bool _disposed = false;

  ProductDetailController({required this.service, required this.productId});

  List<ProductImage> get gallery {
    final seen = <String>{};
    final result = <ProductImage>[];
    final cover = product?.imageUrl?.trim();
    if (cover != null && cover.isNotEmpty) {
      seen.add(cover);
      result.add(
        ProductImage(
          id: 'cover',
          productId: productId,
          imageUrl: cover,
          altText: product?.name ?? 'Foto produk',
          sortOrder: -1,
        ),
      );
    }
    final orderedImages = [...images]
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    for (final image in orderedImages) {
      if (image.imageUrl.isEmpty || !seen.add(image.imageUrl)) continue;
      result.add(image);
    }
    return result;
  }

  ProductImage? get selectedImage {
    final items = gallery;
    if (items.isEmpty) return null;
    final index = selectedImageIndex.clamp(0, items.length - 1);
    return items[index];
  }

  int? get availableQuantity => product?.availableQuantity;

  bool get canAddToCart {
    final current = product;
    return current != null && current.isAvailableFor(1);
  }

  Future<void> load({bool refresh = false}) async {
    final epoch = ++_requestEpoch;
    if (product == null || !refresh) {
      isLoading = true;
    } else {
      isRefreshing = true;
    }
    errorMessage = null;
    bundleDataUnavailable = false;
    notifyListeners();
    try {
      final loaded = await service.fetchProductById(productId);
      if (_disposed || epoch != _requestEpoch) return;
      product = loaded;
      selectedImageIndex = 0;
      try {
        images = await service.fetchProductImages(productId);
      } on SupabaseRestException {
        images = const [];
      }
      if (loaded.isBundle) {
        try {
          bundleItems = await service.fetchBundleItems(productId);
        } on SupabaseRestException {
          bundleItems = const [];
          bundleDataUnavailable = true;
        }
      } else {
        bundleItems = const [];
      }
    } on SupabaseRestException catch (error) {
      if (_disposed || epoch != _requestEpoch) return;
      errorMessage = error.message;
    } catch (_) {
      if (_disposed || epoch != _requestEpoch) return;
      errorMessage =
          'Produk belum dapat dimuat. Periksa koneksi lalu coba lagi.';
    } finally {
      if (!_disposed && epoch == _requestEpoch) {
        isLoading = false;
        isRefreshing = false;
        _clampSelectedImage();
        notifyListeners();
      }
    }
  }

  void selectImage(int index) {
    if (gallery.isEmpty) return;
    selectedImageIndex = index.clamp(0, gallery.length - 1);
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _requestEpoch++;
    super.dispose();
  }

  void _clampSelectedImage() {
    if (gallery.isEmpty) {
      selectedImageIndex = 0;
      return;
    }
    selectedImageIndex = selectedImageIndex.clamp(0, gallery.length - 1);
  }
}
