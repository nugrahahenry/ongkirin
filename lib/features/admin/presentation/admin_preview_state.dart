import 'package:flutter/foundation.dart';

import '../../../data/models/order_detail.dart';

/// Offline presentation candidates only; never an authorization or transport model.
enum AdminReadPhase { unavailable, loading, ready, empty, error, denied }

@immutable
class AdminReadState<T extends Object> {
  const AdminReadState._(this.phase, this.value);

  const AdminReadState.unavailable() : this._(AdminReadPhase.unavailable, null);
  const AdminReadState.loading() : this._(AdminReadPhase.loading, null);
  const AdminReadState.empty() : this._(AdminReadPhase.empty, null);
  const AdminReadState.error() : this._(AdminReadPhase.error, null);
  const AdminReadState.denied() : this._(AdminReadPhase.denied, null);
  const AdminReadState.ready(T value) : this._(AdminReadPhase.ready, value);

  final AdminReadPhase phase;
  final T? value;
}

/// Interactive preview selector exposed only inside the isolated A0 harness.
enum AdminPreviewMode { reference, loading, empty, error, denied, unavailable }

extension AdminPreviewModeLabel on AdminPreviewMode {
  String get label => switch (this) {
    AdminPreviewMode.reference => 'Referensi katalog',
    AdminPreviewMode.loading => 'Memuat (skeleton)',
    AdminPreviewMode.empty => 'Kosong (authorized)',
    AdminPreviewMode.error => 'Error (503 / jaringan)',
    AdminPreviewMode.denied => 'Akses ditolak (403)',
    AdminPreviewMode.unavailable => 'Kontrak belum tersedia',
  };

  AdminReadPhase get readPhase => switch (this) {
    AdminPreviewMode.reference => AdminReadPhase.ready,
    AdminPreviewMode.loading => AdminReadPhase.loading,
    AdminPreviewMode.empty => AdminReadPhase.empty,
    AdminPreviewMode.error => AdminReadPhase.error,
    AdminPreviewMode.denied => AdminReadPhase.denied,
    AdminPreviewMode.unavailable => AdminReadPhase.unavailable,
  };
}

/// Unlike legacy consumer Product fallback, admin strictly requires both values.
int? adminAvailableQuantity(int? stock, int? reserved) {
  if (stock == null ||
      reserved == null ||
      stock < 0 ||
      reserved < 0 ||
      reserved > stock) {
    return null;
  }
  return stock - reserved;
}

/// Local format/bounds check only. Server authorization, row locking, expected
/// revision, reservation reconciliation, and idempotency remain mandatory.
bool adminTargetWithinReservation({
  required int? stock,
  required int? reserved,
  required int? target,
}) {
  return adminAvailableQuantity(stock, reserved) != null &&
      target != null &&
      target >= reserved! &&
      target <= 2147483647;
}

/// Strictly parses a non-negative base-10 integer string without silently
/// truncating decimals, negative numbers, whitespace padding errors, or text.
int? parseStrictNonNegativeInt(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return null;
  if (!RegExp(r'^[0-9]+$').hasMatch(trimmed)) return null;
  final parsed = int.tryParse(trimmed);
  if (parsed == null || parsed < 0 || parsed > 2147483647) return null;
  return parsed;
}

/// Strictly parses a positive (> 0) base-10 integer string.
int? parseStrictPositiveInt(String raw) {
  final parsed = parseStrictNonNegativeInt(raw);
  if (parsed == null || parsed <= 0) return null;
  return parsed;
}

/// Reference catalog entry carried from AD-03 `catalog-reference.json`.
///
/// Only SKU, name, category, and unit label are populated from design
/// reference. Price, weight, stock, reserved stock, and active status stay
/// `null` (unknown) — never invent inventory or pricing numbers.
@immutable
class AdminReferenceProduct {
  const AdminReferenceProduct({
    this.id,
    required this.sku,
    required this.name,
    required this.category,
    required this.unit,
    this.price,
    this.weightGrams,
    this.stock,
    this.reservedStock,
    this.isActive,
    this.isBundle,
    this.isDemo,
    this.slug,
    this.imageUrl,
  });

  final String? id;
  final String sku;
  final String name;
  final String category;
  final String unit;
  final int? price;
  final int? weightGrams;
  final int? stock;
  final int? reservedStock;
  final bool? isActive;
  final bool? isBundle;
  final bool? isDemo;
  final String? slug;
  final String? imageUrl;

  int? get availableQuantity => adminAvailableQuantity(stock, reservedStock);
}

/// Exact 30 design-reference SKUs from `reference/AD03/catalog-reference.json`.
const List<AdminReferenceProduct> kAdminReferenceCatalog = [
  AdminReferenceProduct(
    sku: 'PKG-001',
    name: 'Kardus S',
    category: 'Kemasan',
    unit: '1 pcs',
  ),
  AdminReferenceProduct(
    sku: 'PKG-002',
    name: 'Kardus M',
    category: 'Kemasan',
    unit: '1 pcs',
  ),
  AdminReferenceProduct(
    sku: 'PKG-003',
    name: 'Kardus L',
    category: 'Kemasan',
    unit: '1 pcs',
  ),
  AdminReferenceProduct(
    sku: 'PKG-004',
    name: 'Lakban bening',
    category: 'Perekat',
    unit: '1 roll',
  ),
  AdminReferenceProduct(
    sku: 'PKG-005',
    name: 'Lakban cokelat',
    category: 'Perekat',
    unit: '1 roll',
  ),
  AdminReferenceProduct(
    sku: 'PKG-006',
    name: 'Bubble wrap',
    category: 'Pelindung',
    unit: '1 meter',
  ),
  AdminReferenceProduct(
    sku: 'PKG-007',
    name: 'Polymailer hitam',
    category: 'Kemasan',
    unit: '1 pcs',
  ),
  AdminReferenceProduct(
    sku: 'PKG-008',
    name: 'Bubble mailer',
    category: 'Kemasan',
    unit: '1 pcs',
  ),
  AdminReferenceProduct(
    sku: 'PKG-009',
    name: 'Stiker fragile',
    category: 'Label & Branding',
    unit: '1 pack',
  ),
  AdminReferenceProduct(
    sku: 'PKG-010',
    name: 'Cutter packing',
    category: 'Alat Seller',
    unit: '1 pcs',
  ),
  AdminReferenceProduct(
    sku: 'PKG-011',
    name: 'Stretch film',
    category: 'Perekat',
    unit: '1 roll',
  ),
  AdminReferenceProduct(
    sku: 'PKG-012',
    name: 'Honeycomb wrap',
    category: 'Pelindung',
    unit: '1 roll',
  ),
  AdminReferenceProduct(
    sku: 'PKG-013',
    name: 'Pastel Polymailer Set',
    category: 'Kemasan',
    unit: '10 pcs',
  ),
  AdminReferenceProduct(
    sku: 'PKG-014',
    name: 'Protective Foam Sheet',
    category: 'Pelindung',
    unit: '1 pack',
  ),
  AdminReferenceProduct(
    sku: 'PKG-015',
    name: 'Kertas cacah kraft',
    category: 'Pelindung',
    unit: '1 pack',
  ),
  AdminReferenceProduct(
    sku: 'PKG-016',
    name: 'Kraft Paper Tape',
    category: 'Perekat',
    unit: '1 roll',
  ),
  AdminReferenceProduct(
    sku: 'PKG-017',
    name: 'Easy Tape Dispenser',
    category: 'Alat Seller',
    unit: '1 pcs',
  ),
  AdminReferenceProduct(
    sku: 'PKG-018',
    name: 'Timbangan Paket Digital',
    category: 'Alat Seller',
    unit: '1 unit',
  ),
  AdminReferenceProduct(
    sku: 'PKG-019',
    name: 'Printer Thermal Mini',
    category: 'Alat Seller',
    unit: '1 unit',
  ),
  AdminReferenceProduct(
    sku: 'PKG-020',
    name: 'Thank You Card Set',
    category: 'Label & Branding',
    unit: '20 pcs',
  ),
  AdminReferenceProduct(
    sku: 'PKG-021',
    name: 'Thermal Shipping Label',
    category: 'Label & Branding',
    unit: '1 roll',
  ),
  AdminReferenceProduct(
    sku: 'PKG-022',
    name: 'Sealing Sticker Set',
    category: 'Label & Branding',
    unit: '1 pack',
  ),
  AdminReferenceProduct(
    sku: 'PKG-023',
    name: 'Premium Gift Box',
    category: 'Gift & Hampers',
    unit: '1 pcs',
  ),
  AdminReferenceProduct(
    sku: 'PKG-024',
    name: 'Satin Ribbon Set',
    category: 'Gift & Hampers',
    unit: '1 set',
  ),
  AdminReferenceProduct(
    sku: 'PKG-025',
    name: 'Pastel Tissue Paper',
    category: 'Gift & Hampers',
    unit: '1 pack',
  ),
  AdminReferenceProduct(
    sku: 'PKG-026',
    name: 'Premium Paper Bag',
    category: 'Gift & Hampers',
    unit: '1 pcs',
  ),
  AdminReferenceProduct(
    sku: 'PKG-027',
    name: 'Greeting Card Set',
    category: 'Gift & Hampers',
    unit: '1 set',
  ),
  AdminReferenceProduct(
    sku: 'PKG-028',
    name: 'Seller Starter Kit',
    category: 'Paket Bundling',
    unit: '1 kit',
  ),
  AdminReferenceProduct(
    sku: 'PKG-029',
    name: 'Safe Shipping Kit',
    category: 'Paket Bundling',
    unit: '1 kit',
  ),
  AdminReferenceProduct(
    sku: 'PKG-030',
    name: 'Special Gift Kit',
    category: 'Paket Bundling',
    unit: '1 kit',
  ),
];

const List<String> kAdminReferenceCategories = [
  'Kemasan',
  'Pelindung',
  'Perekat',
  'Alat Seller',
  'Label & Branding',
  'Gift & Hampers',
  'Paket Bundling',
];

/// Local draft validation result for `AdminProductEditor`.
@immutable
class AdminProductDraftValidation {
  const AdminProductDraftValidation({
    required this.fieldErrors,
    required this.summaryErrors,
  });

  final Map<String, String> fieldErrors;
  final List<String> summaryErrors;

  bool get isValid => summaryErrors.isEmpty;
}

/// Validates local draft format only (never uniqueness, category_id, BOM,
/// storage origin, or authorization).
AdminProductDraftValidation validateAdminProductDraft({
  required String name,
  required String sku,
  required String slug,
  required String category,
  required String priceRaw,
  required String weightRaw,
  required String imageUrl,
  required bool isCreateMode,
}) {
  final fieldErrors = <String, String>{};
  final summary = <String>[];

  void fail(String key, String message) {
    fieldErrors[key] = message;
    summary.add(message);
  }

  if (name.trim().isEmpty) {
    fail('name', 'Nama wajib diisi untuk draft.');
  }
  if (isCreateMode && sku.trim().isEmpty) {
    fail('sku', 'SKU wajib diisi untuk draft.');
  } else if (isCreateMode &&
      !RegExp(r'^[A-Za-z0-9_-]{3,40}$').hasMatch(sku.trim())) {
    fail('sku', 'SKU hanya boleh huruf, angka, "-" atau "_" (3–40 karakter).');
  }
  if (isCreateMode && slug.trim().isEmpty) {
    fail('slug', 'Slug wajib diisi untuk draft.');
  } else if (isCreateMode &&
      !RegExp(r'^[a-z0-9]+(?:-[a-z0-9]+)*$').hasMatch(slug.trim())) {
    fail('slug', 'Slug harus huruf kecil dipisah tanda hubung.');
  }
  if (category.trim().isEmpty) {
    fail('category', 'Pilih kategori referensi terlebih dahulu.');
  }
  if (parseStrictNonNegativeInt(priceRaw) == null) {
    fail('price', 'Harga harus bilangan bulat nonnegatif.');
  }
  if (parseStrictPositiveInt(weightRaw) == null) {
    fail('weight', 'Berat harus bilangan bulat positif.');
  }
  final url = imageUrl.trim();
  if (url.isNotEmpty) {
    final uri = Uri.tryParse(url);
    final isHttps = uri != null && uri.scheme == 'https' && uri.host.isNotEmpty;
    if (!isHttps) {
      fail(
        'imageUrl',
        'Image URL harus diawali https:// (origin tetap wajib disetujui server).',
      );
    }
  }

  return AdminProductDraftValidation(
    fieldErrors: fieldErrors,
    summaryErrors: summary,
  );
}

/// Test-only classifier scenario used on the Orders page (`AdminOrderList`).
///
/// Explicitly carries zero customer PII and zero monetary values. Delegates
/// classification to the existing shared [classifyOrderStatus] helper.
@immutable
class AdminOrderScenario {
  const AdminOrderScenario({
    required this.id,
    required this.title,
    required this.orderStatus,
    required this.paymentStatus,
    this.fulfillmentReview = false,
    this.verified = true,
    this.canResumePayment = false,
    this.cancellationConfirmed = false,
  });

  final String id;
  final String title;
  final String orderStatus;
  final String paymentStatus;
  final bool fulfillmentReview;
  final bool verified;
  final bool canResumePayment;
  final bool cancellationConfirmed;

  OrderStatusKind get statusKind => classifyOrderStatus(
    orderStatus: orderStatus,
    paymentStatus: paymentStatus,
    fulfillmentReview: fulfillmentReview,
    verified: verified,
    canResumePayment: canResumePayment,
    cancellationConfirmed: cancellationConfirmed,
  );

  OrderStatusGroup get statusGroup {
    return switch (statusKind) {
      OrderStatusKind.pending ||
      OrderStatusKind.attemptFailed => OrderStatusGroup.pending,
      OrderStatusKind.paid ||
      OrderStatusKind.shipped => OrderStatusGroup.processing,
      OrderStatusKind.completed => OrderStatusGroup.completed,
      OrderStatusKind.cancelled ||
      OrderStatusKind.expired => OrderStatusGroup.cancelled,
      OrderStatusKind.review => OrderStatusGroup.review,
    };
  }

  String get displayLabel => orderStatusLabel(statusKind);
}

const List<AdminOrderScenario> kAdminOrderScenarios = [
  AdminOrderScenario(
    id: 'review_flag',
    title: 'review · Perlu diperiksa (flag aktif)',
    orderStatus: 'processing',
    paymentStatus: 'paid',
    fulfillmentReview: true,
    verified: true,
  ),
  AdminOrderScenario(
    id: 'pending_payment',
    title: 'pending · Menunggu pembayaran',
    orderStatus: 'pending',
    paymentStatus: 'pending',
  ),
  AdminOrderScenario(
    id: 'attempt_failed_resumable',
    title: 'pending · Gagal namun bisa dilanjutkan',
    orderStatus: 'pending',
    paymentStatus: 'failed',
    canResumePayment: true,
  ),
  AdminOrderScenario(
    id: 'attempt_failed_unknown',
    title: 'review · Gagal tanpa resumability server',
    orderStatus: 'pending',
    paymentStatus: 'failed',
    canResumePayment: false,
  ),
  AdminOrderScenario(
    id: 'paid_processing',
    title: 'processing · Pembayaran terverifikasi',
    orderStatus: 'processing',
    paymentStatus: 'paid',
  ),
  AdminOrderScenario(
    id: 'shipped',
    title: 'processing · Dikirim',
    orderStatus: 'shipped',
    paymentStatus: 'paid',
  ),
  AdminOrderScenario(
    id: 'completed',
    title: 'completed · Selesai',
    orderStatus: 'completed',
    paymentStatus: 'paid',
  ),
  AdminOrderScenario(
    id: 'cancelled_confirmed',
    title: 'cancelled · Dibatalkan terkonfirmasi',
    orderStatus: 'cancelled',
    paymentStatus: 'failed',
    cancellationConfirmed: true,
  ),
  AdminOrderScenario(
    id: 'expired_confirmed',
    title: 'cancelled · Kedaluwarsa terkonfirmasi',
    orderStatus: 'cancelled',
    paymentStatus: 'expired',
    cancellationConfirmed: true,
  ),
  AdminOrderScenario(
    id: 'contradictory_unverified',
    title: 'review · Kontradiksi / belum terverifikasi',
    orderStatus: 'completed',
    paymentStatus: 'pending',
    verified: false,
  ),
];

/// Product type filter options for `AdminCatalogFilterBar`.
enum AdminProductTypeFilter { all, single, bundle }

/// Product visibility filter options for `AdminCatalogFilterBar`.
enum AdminProductStatusFilter { all, active, archived, unknown }
