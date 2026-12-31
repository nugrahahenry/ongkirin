import 'dart:async';
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart' as supabase;
import 'package:url_launcher/url_launcher.dart';

import '../../core/config/supabase_config.dart';
import '../models/cart_item.dart';
import '../models/bundle_item.dart';
import '../models/catalog_category.dart';
import '../models/catalog_page.dart';
import '../models/checkout_draft.dart';
import '../models/checkout_commit_result.dart';
import '../models/checkout_store.dart';
import '../models/checkout_v2.dart';
import '../models/checkout_result.dart';
import '../models/favorite_item.dart';
import '../models/order_summary.dart';
import '../models/order_detail.dart';
import '../models/payment_result.dart';
import '../models/payment_session.dart';
import '../models/payment_snapshot.dart';
import '../models/product.dart';
import '../models/product_image.dart';
import '../models/supabase_session.dart';
import '../models/user_profile.dart';
import '../models/user_address.dart';

class SupabaseRestException implements Exception {
  final String message;
  final int? statusCode;

  const SupabaseRestException(this.message, {this.statusCode});

  @override
  String toString() => message;
}

class SupabaseRestService {
  static const _allCourierCodes =
      'jne:sicepat:ide:sap:jnt:ninja:tiki:lion:pos:sentral:rex:wahana:spx';
  static const _accessTokenKey = 'supabase_access_token';
  static const _refreshTokenKey = 'supabase_refresh_token';
  static const _userIdKey = 'supabase_user_id';
  static const _emailKey = 'supabase_email';
  static const _expiresAtKey = 'supabase_expires_at';

  final http.Client client;
  final FlutterSecureStorage storage;
  final supabase.SupabaseClient? _authClient;
  SupabaseSession? _session;
  StreamSubscription<supabase.AuthState>? _authSubscription;
  final StreamController<SupabaseSession?> _sessionChanges =
      StreamController<SupabaseSession?>.broadcast();

  SupabaseRestService({
    http.Client? client,
    FlutterSecureStorage? storage,
    supabase.SupabaseClient? authClient,
  }) : client = client ?? http.Client(),
       storage = storage ?? const FlutterSecureStorage(),
       _authClient = authClient {
    if (_authClient != null) {
      _authSubscription = _authClient.auth.onAuthStateChange.listen((data) {
        _setSession(_fromSdkSession(data.session));
      });
    }
  }

  SupabaseSession? get session => _authClient == null
      ? _session
      : _fromSdkSession(_authClient.auth.currentSession);
  bool get isSignedIn => session?.accessToken.isNotEmpty == true;
  bool get usesSdkAuth => _authClient != null;
  Stream<SupabaseSession?> get sessionChanges => _sessionChanges.stream;

  Uri googleAuthUri({required String redirectTo}) {
    return SupabaseConfig.googleAuthUri(redirectTo: redirectTo);
  }

  Future<void> restoreSession() async {
    if (_authClient != null) {
      _setSession(_fromSdkSession(_authClient.auth.currentSession));
      return;
    }
    final callbackSession = _sessionFromBrowserCallback(Uri.base);
    if (callbackSession != null) {
      await _saveSession(callbackSession);
      return;
    }
    final accessToken = await storage.read(key: _accessTokenKey);
    if (accessToken == null || accessToken.isEmpty) return;
    final stored = SupabaseSession.fromStored(
      accessToken: accessToken,
      refreshToken: await storage.read(key: _refreshTokenKey),
      userId: await storage.read(key: _userIdKey),
      email: await storage.read(key: _emailKey),
      expiresAt: _parseStoredExpiry(await storage.read(key: _expiresAtKey)),
    );
    // Home can request the public catalog while Auth refreshes. Never expose
    // an expired bearer to that request or to the order detail controller.
    if (!stored.isExpired) {
      _setSession(stored);
    } else if (stored.refreshToken != null) {
      try {
        await _refreshStoredSession(stored.refreshToken);
      } on SupabaseRestException {
        await _clearSession();
      }
    } else {
      await _clearSession();
    }
  }

  Future<SupabaseSession> register({
    required String email,
    required String password,
    required String fullName,
  }) async {
    if (_authClient != null) {
      try {
        final response = await _authClient.auth.signUp(
          email: email.trim(),
          password: password,
          data: {'full_name': fullName.trim()},
        );
        final session = response.session;
        if (session == null) {
          throw const SupabaseRestException(
            'Registrasi berhasil. Periksa email untuk verifikasi akun.',
          );
        }
        return _storeSdkSession(session);
      } on supabase.AuthException catch (error) {
        throw SupabaseRestException(error.message);
      }
    }
    final response = await client.post(
      SupabaseConfig.authUri('signup'),
      headers: _publicHeaders,
      body: jsonEncode({
        'email': email.trim(),
        'password': password,
        'data': {'full_name': fullName.trim()},
      }),
    );
    final payload = _decode(response);
    final session = SupabaseSession.fromJson(payload);
    if (session.accessToken.isEmpty) {
      throw const SupabaseRestException(
        'Registrasi berhasil. Periksa email untuk verifikasi akun.',
      );
    }
    await _saveSession(session);
    return session;
  }

  Future<SupabaseSession> signIn({
    required String email,
    required String password,
  }) async {
    if (_authClient != null) {
      try {
        final response = await _authClient.auth.signInWithPassword(
          email: email.trim(),
          password: password,
        );
        final session = response.session;
        if (session == null) {
          throw const SupabaseRestException(
            'Login belum menghasilkan sesi. Silakan coba lagi.',
          );
        }
        return _storeSdkSession(session);
      } on supabase.AuthException catch (error) {
        throw SupabaseRestException(error.message);
      }
    }
    final response = await client.post(
      SupabaseConfig.authUri('token', {'grant_type': 'password'}),
      headers: _publicHeaders,
      body: jsonEncode({'email': email.trim(), 'password': password}),
    );
    final session = SupabaseSession.fromJson(_decode(response));
    await _saveSession(session);
    return session;
  }

  Future<void> signOut() async {
    try {
      if (_authClient != null) {
        await _authClient.auth.signOut();
      } else if (isSignedIn) {
        await client.post(
          SupabaseConfig.authUri('logout'),
          headers: _authHeaders,
        );
      }
    } finally {
      await _clearSession();
    }
  }

  Future<SupabaseSession> refreshSession() async {
    if (_authClient != null) {
      try {
        final response = await _authClient.auth.refreshSession();
        final session = response.session;
        if (session == null) {
          throw const SupabaseRestException(
            'Sesi sudah berakhir. Silakan masuk lagi.',
          );
        }
        return _storeSdkSession(session);
      } on supabase.AuthException catch (error) {
        throw SupabaseRestException(error.message);
      }
    }
    final refreshToken =
        _session?.refreshToken ?? await storage.read(key: _refreshTokenKey);
    return _refreshStoredSession(refreshToken);
  }

  Future<SupabaseSession> _refreshStoredSession(String? refreshToken) async {
    if (refreshToken == null || refreshToken.isEmpty) {
      throw const SupabaseRestException(
        'Sesi sudah berakhir. Silakan masuk lagi.',
      );
    }
    final response = await client.post(
      SupabaseConfig.authUri('token', {'grant_type': 'refresh_token'}),
      headers: _publicHeaders,
      body: jsonEncode({'refresh_token': refreshToken}),
    );
    final session = SupabaseSession.fromJson(_decode(response));
    await _saveSession(session);
    return session;
  }

  Future<void> requestPasswordReset({
    required String email,
    String? redirectTo,
  }) async {
    final trimmedEmail = email.trim();
    if (trimmedEmail.isEmpty || !trimmedEmail.contains('@')) {
      throw const SupabaseRestException('Masukkan email yang valid.');
    }
    if (_authClient != null) {
      try {
        await _authClient.auth.resetPasswordForEmail(
          trimmedEmail,
          redirectTo: redirectTo,
        );
        return;
      } on supabase.AuthException catch (error) {
        throw SupabaseRestException(error.message);
      }
    }
    final payload = <String, dynamic>{'email': trimmedEmail};
    if (redirectTo != null && redirectTo.trim().isNotEmpty) {
      payload['redirect_to'] = redirectTo.trim();
    }
    final response = await client.post(
      SupabaseConfig.authUri('recover'),
      headers: _publicHeaders,
      body: jsonEncode(payload),
    );
    _ensureSuccess(
      response,
      fallback: 'Email reset password tidak dapat dikirim.',
    );
  }

  Future<void> updatePassword(String password) async {
    await _ensureSignedIn();
    if (password.length < 6) {
      throw const SupabaseRestException('Password minimal 6 karakter.');
    }
    if (_authClient != null) {
      try {
        await _authClient.auth.updateUser(
          supabase.UserAttributes(password: password),
        );
        return;
      } on supabase.AuthException catch (error) {
        throw SupabaseRestException(error.message);
      }
    }
    final response = await client.put(
      SupabaseConfig.authUri('user'),
      headers: _authHeaders,
      body: jsonEncode({'password': password}),
    );
    _ensureSuccess(response, fallback: 'Password tidak dapat diperbarui.');
  }

  Future<UserProfile> fetchProfile() async {
    await _ensureSignedIn();
    final response = await client.get(
      SupabaseConfig.restUri('profiles', {
        'select': 'id,full_name,phone,role',
        'id': 'eq.$_currentUserId',
        'limit': '1',
      }),
      headers: _authHeaders,
    );
    final rows = _decodeList(response);
    if (rows.isEmpty || rows.first is! Map<String, dynamic>) {
      throw const SupabaseRestException('Profil user tidak ditemukan.');
    }
    return UserProfile.fromJson(rows.first as Map<String, dynamic>);
  }

  Future<UserProfile> updateProfile({
    required String fullName,
    String? phone,
  }) async {
    await _ensureSignedIn();
    final trimmedName = fullName.trim();
    if (trimmedName.isEmpty) {
      throw const SupabaseRestException('Nama lengkap belum diisi.');
    }
    final response = await client.patch(
      SupabaseConfig.restUri('profiles', {'id': 'eq.$_currentUserId'}),
      headers: {..._authHeaders, 'Prefer': 'return=representation'},
      body: jsonEncode({'full_name': trimmedName, 'phone': phone?.trim()}),
    );
    final rows = _decodeList(response);
    if (rows.isEmpty || rows.first is! Map<String, dynamic>) {
      throw const SupabaseRestException('Profil user tidak dapat diperbarui.');
    }
    return UserProfile.fromJson(rows.first as Map<String, dynamic>);
  }

  Future<List<Product>> fetchProducts({String? search}) async {
    final query = <String, String>{
      'select': '*',
      'is_active': 'eq.true',
      'order': 'created_at.desc',
      if (search != null && search.trim().isNotEmpty)
        'name': 'ilike.*${search.trim()}*',
    };
    final response = await client.get(
      SupabaseConfig.restUri('products', query),
      headers: _authHeaders,
    );
    final payload = _decodeList(response);
    return payload
        .whereType<Map<String, dynamic>>()
        .map(Product.fromJson)
        .toList();
  }

  static const _coverSelect = ',product_images(product_id,image_url)';
  static const _galleryOrigin = SupabaseConfig.localShop
      ? SupabaseConfig.projectUrl
      : null;

  Future<CatalogRemotePage> fetchCatalogProducts({int limit = 1000}) async {
    final extendedSelect =
        'id,name,slug,description,price,stock,reserved_stock,image_url,'
        'is_active,created_at,sku,category_id,weight_grams,unit_label,'
        'is_bundle,is_demo';
    try {
      return await _fetchCatalogProducts(
        select: extendedSelect,
        limit: limit,
        extendedSchema: true,
      );
    } on SupabaseRestException catch (error) {
      if (error.statusCode != 400 &&
          error.statusCode != 404 &&
          error.statusCode != 406) {
        rethrow;
      }
      return _fetchCatalogProducts(
        select:
            'id,name,slug,description,price,stock,image_url,is_active,created_at',
        limit: limit,
        extendedSchema: false,
      );
    }
  }

  Future<List<CatalogCategory>> fetchCatalogCategories() async {
    final response = await client.get(
      SupabaseConfig.restUri('product_categories', {
        'select': 'id,slug,name,sort_order,is_active',
        'is_active': 'eq.true',
        'order': 'sort_order.asc,name.asc',
        'limit': '100',
      }),
      headers: _authHeaders,
    );
    return _decodeList(response)
        .whereType<Map<String, dynamic>>()
        .map(CatalogCategory.fromJson)
        .toList(growable: false);
  }

  Future<Product> fetchProductById(String productId) async {
    final id = _validatedUuid(productId, fallback: 'Produk tidak ditemukan.');
    const extendedSelect =
        'id,name,slug,description,price,stock,reserved_stock,image_url,'
        'is_active,created_at,sku,category_id,weight_grams,unit_label,'
        'is_bundle,is_demo';
    try {
      return await _fetchProductById(id, select: extendedSelect);
    } on SupabaseRestException catch (error) {
      if (error.statusCode != 400 &&
          error.statusCode != 404 &&
          error.statusCode != 406) {
        rethrow;
      }
      return _fetchProductById(
        id,
        select:
            'id,name,slug,description,price,stock,image_url,is_active,created_at',
      );
    }
  }

  Future<List<ProductImage>> fetchProductImages(String productId) async {
    final id = _validatedUuid(productId, fallback: 'Produk tidak ditemukan.');
    final response = await client.get(
      SupabaseConfig.restUri('product_images', {
        'select': 'id,product_id,image_url,alt_text,sort_order',
        'product_id': 'eq.$id',
        'order': 'sort_order.asc,id.asc',
        'limit': '20',
      }),
      headers: _authHeaders,
    );
    return _decodeList(response)
        .whereType<Map<String, dynamic>>()
        .map(ProductImage.fromJson)
        .toList(growable: false);
  }

  Future<List<BundleItem>> fetchBundleItems(String productId) async {
    final id = _validatedUuid(productId, fallback: 'Produk tidak ditemukan.');
    const cover = SupabaseConfig.localShop ? _coverSelect : '';
    const componentSelect =
        'id,name,slug,description,price,stock,reserved_stock,image_url,'
        'is_active,created_at,sku,category_id,weight_grams,unit_label,'
        'is_bundle,is_demo$cover';
    final response = await client.get(
      SupabaseConfig.restUri('bundle_items', {
        'select':
            'bundle_product_id,component_product_id,quantity,component:products!bundle_items_component_product_id_fkey($componentSelect)',
        'bundle_product_id': 'eq.$id',
        if (SupabaseConfig.localShop) ...{
          'component.product_images.order': 'sort_order.asc,id.asc',
          'component.product_images.limit': '1',
        },
        'order': 'component_product_id.asc',
        'limit': '50',
      }),
      headers: _authHeaders,
    );
    return _decodeList(response)
        .whereType<Map<String, dynamic>>()
        .map((row) => BundleItem.fromJson(row, galleryOrigin: _galleryOrigin))
        .toList(growable: false);
  }

  Future<List<FavoriteItem>> fetchFavorites() async {
    await _ensureSignedIn();
    const productSelect =
        'id,name,slug,description,price,stock,reserved_stock,image_url,'
        'is_active,created_at,sku,category_id,weight_grams,unit_label,'
        'is_bundle,is_demo';
    final response = await client.get(
      SupabaseConfig.restUri('favorites', {
        'select': 'product_id,product:products($productSelect)',
        'order': 'created_at.desc,product_id.asc',
        'limit': '200',
      }),
      headers: _authHeaders,
    );
    return _decodeList(response)
        .whereType<Map<String, dynamic>>()
        .map(FavoriteItem.fromJson)
        .toList(growable: false);
  }

  Future<void> addFavorite(String productId) async {
    await _ensureSignedIn();
    final id = _validatedUuid(productId, fallback: 'Produk belum valid.');
    final response = await client.post(
      SupabaseConfig.restUri('favorites'),
      headers: {..._authHeaders, 'Prefer': 'resolution=ignore-duplicates'},
      body: jsonEncode({'product_id': id}),
    );
    _ensureSuccess(response, fallback: 'Favorit tidak dapat disimpan.');
  }

  Future<void> removeFavorite(String productId) async {
    await _ensureSignedIn();
    final id = _validatedUuid(productId, fallback: 'Produk belum valid.');
    final response = await client.delete(
      SupabaseConfig.restUri('favorites', {'product_id': 'eq.$id'}),
      headers: _authHeaders,
    );
    _ensureSuccess(response, fallback: 'Favorit tidak dapat dihapus.');
  }

  Future<Product> _fetchProductById(String id, {required String select}) async {
    final response = await client.get(
      SupabaseConfig.restUri('products', {
        'select': select,
        'id': 'eq.$id',
        'is_active': 'eq.true',
        'limit': '1',
      }),
      headers: _authHeaders,
    );
    final rows = _decodeList(response);
    if (rows.isEmpty || rows.first is! Map<String, dynamic>) {
      throw const SupabaseRestException(
        'Produk tidak ditemukan atau sudah tidak tersedia.',
        statusCode: 404,
      );
    }
    return Product.fromJson(rows.first as Map<String, dynamic>);
  }

  String _validatedUuid(String value, {required String fallback}) {
    final trimmed = value.trim();
    final valid = RegExp(
      r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[1-5][0-9a-fA-F]{3}-[89abAB][0-9a-fA-F]{3}-[0-9a-fA-F]{12}$',
    ).hasMatch(trimmed);
    if (!valid) throw SupabaseRestException(fallback, statusCode: 404);
    return trimmed;
  }

  Future<CatalogRemotePage> _fetchCatalogProducts({
    required String select,
    required int limit,
    required bool extendedSchema,
  }) async {
    final includeCover = SupabaseConfig.localShop && extendedSchema;
    final response = await client.get(
      SupabaseConfig.restUri('products', {
        'select': includeCover ? '$select$_coverSelect' : select,
        if (includeCover) ...{
          'product_images.order': 'sort_order.asc,id.asc',
          'product_images.limit': '1',
        },
        'is_active': 'eq.true',
        'order': 'created_at.desc,id.asc',
        'limit': '${limit.clamp(1, 1000)}',
      }),
      headers: {..._authHeaders, 'Prefer': 'count=exact'},
    );
    final products = _decodeList(response)
        .whereType<Map<String, dynamic>>()
        .map((row) => Product.fromJson(row, galleryOrigin: _galleryOrigin))
        .toList(growable: false);
    final total = _parseContentRangeTotal(response.headers['content-range']);
    final requestedLimit = limit.clamp(1, 1000);
    return CatalogRemotePage(
      products: products,
      total: total,
      isComplete: total != null
          ? products.length >= total
          : products.length < requestedLimit,
      extendedSchema: extendedSchema,
      fetchedAt: DateTime.now().toUtc(),
    );
  }

  int? _parseContentRangeTotal(String? contentRange) {
    if (contentRange == null) return null;
    final separator = contentRange.lastIndexOf('/');
    if (separator == -1 || separator == contentRange.length - 1) return null;
    return int.tryParse(contentRange.substring(separator + 1));
  }

  Future<List<UserAddress>> fetchAddresses() async {
    await _ensureSignedIn();
    final response = await client.get(
      SupabaseConfig.restUri('addresses', {
        'select':
            'id,label,recipient_name,phone,address_line,district,city,province,postal_code,rajaongkir_location_id,latitude,longitude,is_default,created_at,updated_at',
        'order': 'is_default.desc,created_at.desc,id.asc',
      }),
      headers: _authHeaders,
    );
    return _decodeList(
      response,
    ).whereType<Map<String, dynamic>>().map(UserAddress.fromJson).toList();
  }

  Future<UserAddress> createAddress({
    required String label,
    required String recipientName,
    required String phone,
    required String addressLine,
    required String city,
    required String province,
    String? district,
    String? postalCode,
    int? rajaOngkirLocationId,
    double? latitude,
    double? longitude,
    bool isDefault = false,
  }) async {
    await _ensureSignedIn();
    final response = await client.post(
      SupabaseConfig.restUri('addresses'),
      headers: {..._authHeaders, 'Prefer': 'return=representation'},
      body: jsonEncode({
        'user_id': _currentUserId,
        'label': label.trim(),
        'recipient_name': recipientName.trim(),
        'phone': phone.trim(),
        'address_line': addressLine.trim(),
        'district': district?.trim(),
        'city': city.trim(),
        'province': province.trim(),
        'postal_code': postalCode?.trim(),
        'rajaongkir_location_id': rajaOngkirLocationId,
        'latitude': latitude,
        'longitude': longitude,
        // Let the RPC switch the default atomically after the row exists.
        'is_default': false,
      }),
    );
    final rows = _decodeList(response);
    if (rows.isEmpty || rows.first is! Map<String, dynamic>) {
      throw const SupabaseRestException('Alamat tidak dapat disimpan.');
    }
    final address = UserAddress.fromJson(rows.first as Map<String, dynamic>);
    if (isDefault) {
      await setDefaultAddress(address.id);
      return address.copyWith(isDefault: true);
    }
    return address;
  }

  Future<UserAddress> updateAddress({
    required String addressId,
    required String label,
    required String recipientName,
    required String phone,
    required String addressLine,
    required String city,
    required String province,
    String? district,
    String? postalCode,
    int? rajaOngkirLocationId,
    double? latitude,
    double? longitude,
    bool? isDefault,
  }) async {
    await _ensureSignedIn();
    final trimmedId = addressId.trim();
    if (trimmedId.isEmpty) {
      throw const SupabaseRestException('Alamat belum dipilih.');
    }
    final payload = <String, dynamic>{
      'label': label.trim(),
      'recipient_name': recipientName.trim(),
      'phone': phone.trim(),
      'address_line': addressLine.trim(),
      'district': district?.trim(),
      'city': city.trim(),
      'province': province.trim(),
      'postal_code': postalCode?.trim(),
      'rajaongkir_location_id': rajaOngkirLocationId,
      'latitude': latitude,
      'longitude': longitude,
      if (isDefault == false) 'is_default': false,
    };
    final response = await client.patch(
      SupabaseConfig.restUri('addresses', {'id': 'eq.$trimmedId'}),
      headers: {..._authHeaders, 'Prefer': 'return=representation'},
      body: jsonEncode(payload),
    );
    final rows = _decodeList(response);
    if (rows.isEmpty || rows.first is! Map<String, dynamic>) {
      throw const SupabaseRestException('Alamat tidak ditemukan.');
    }
    final address = UserAddress.fromJson(rows.first as Map<String, dynamic>);
    if (isDefault == true) {
      await setDefaultAddress(address.id);
      return address.copyWith(isDefault: true);
    }
    return address;
  }

  Future<void> setDefaultAddress(String addressId) async {
    await _ensureSignedIn();
    final trimmedId = addressId.trim();
    if (trimmedId.isEmpty) {
      throw const SupabaseRestException('Alamat belum dipilih.');
    }
    final response = await client.post(
      SupabaseConfig.rpcUri('set_default_address'),
      headers: _authHeaders,
      body: jsonEncode({'p_address_id': trimmedId}),
    );
    _ensureSuccess(response, fallback: 'Alamat utama tidak dapat diubah.');
  }

  Future<void> deleteAddress(String addressId) async {
    await _ensureSignedIn();
    final trimmedId = addressId.trim();
    if (trimmedId.isEmpty) {
      throw const SupabaseRestException('Alamat belum dipilih.');
    }
    final response = await client.delete(
      SupabaseConfig.restUri('addresses', {'id': 'eq.$trimmedId'}),
      headers: _authHeaders,
    );
    _ensureSuccess(response, fallback: 'Alamat tidak dapat dihapus.');
  }

  Future<List<CartItem>> fetchCart() async {
    await _ensureSignedIn();
    final response = await client.get(
      SupabaseConfig.restUri('cart_items', {
        if (SupabaseConfig.localShop) ...{
          'select': '*,product:products(*$_coverSelect)',
          'product.product_images.order': 'sort_order.asc,id.asc',
          'product.product_images.limit': '1',
        } else
          'select': '*,product:products(*)',
        'order': 'created_at.asc',
      }),
      headers: _authHeaders,
    );
    return _decodeList(response)
        .whereType<Map<String, dynamic>>()
        .map((row) => CartItem.fromJson(row, galleryOrigin: _galleryOrigin))
        .toList();
  }

  Future<List<OrderSummary>> fetchOrders() async {
    await _ensureSignedIn();
    const extendedSelect =
        'id,invoice_number,status,payment_status,subtotal,shipping_cost,total,'
        'courier_name,courier_service,courier_etd,recipient_name,shipping_address,'
        'created_at,checkout_version,fulfillment_review,payment_expires_at';
    try {
      final response = await client.get(
        SupabaseConfig.restUri('orders', {
          'select': SupabaseConfig.orderFields(extendedSelect),
          'order': 'created_at.desc,id.desc',
          'limit': '100',
        }),
        headers: _authHeaders,
      );
      return _decodeList(response)
          .whereType<Map<String, dynamic>>()
          .map(OrderSummary.fromJson)
          .toList(growable: false);
    } on SupabaseRestException catch (error) {
      if (error.statusCode != 400 &&
          error.statusCode != 404 &&
          error.statusCode != 406) {
        rethrow;
      }
      final response = await client.get(
        SupabaseConfig.restUri('orders', {
          'select':
              'id,invoice_number,status,payment_status,subtotal,shipping_cost,total,courier_name,courier_service,courier_etd,recipient_name,shipping_address,created_at',
          'order': 'created_at.desc,id.desc',
          'limit': '100',
        }),
        headers: _authHeaders,
      );
      return _decodeList(response)
          .whereType<Map<String, dynamic>>()
          .map(OrderSummary.fromJson)
          .toList(growable: false);
    }
  }

  Future<OrderDetail> fetchOrderDetail(String orderId) async {
    await _ensureSignedIn();
    final id = _validatedUuid(orderId, fallback: 'Pesanan tidak ditemukan.');
    const orderSelect =
        'id,invoice_number,status,payment_status,subtotal,shipping_cost,total,'
        'weight_grams,courier_name,courier_service,courier_etd,recipient_name,'
        'recipient_phone,shipping_address,created_at,checkout_version,'
        'fulfillment_review,payment_expires_at,store_name_snapshot,'
        'product_weight_grams,packing_weight_grams';
    final orderResponse = await client.get(
      SupabaseConfig.restUri('orders', {
        'select': SupabaseConfig.orderFields(orderSelect),
        'id': 'eq.$id',
        'limit': '1',
      }),
      headers: _authHeaders,
    );
    final orderRows = _decodeList(orderResponse);
    if (orderRows.isEmpty || orderRows.first is! Map<String, dynamic>) {
      throw const SupabaseRestException(
        'Pesanan tidak ditemukan atau tidak dapat diakses.',
        statusCode: 404,
      );
    }
    final lineResponse = await client.get(
      SupabaseConfig.restUri('order_items', {
        'select':
            'id,product_id,product_name,sku_snapshot,unit_price,quantity,subtotal,unit_weight_grams,unit_label_snapshot',
        'order_id': 'eq.$id',
        'order': 'id.asc',
        'limit': '200',
      }),
      headers: _authHeaders,
    );
    final lines = _decodeList(lineResponse)
        .whereType<Map<String, dynamic>>()
        .map(OrderLineSnapshot.fromJson)
        .toList(growable: false);
    final paymentResponse = await client.get(
      SupabaseConfig.restUri('payments', {
        'select':
            'id,order_id,provider,payment_type,status,paid_at,created_at,updated_at',
        'order_id': 'eq.$id',
        'order': 'updated_at.desc,id.desc',
        'limit': '1',
      }),
      headers: _authHeaders,
    );
    final paymentRows = _decodeList(paymentResponse);
    final payment =
        paymentRows.isNotEmpty && paymentRows.first is Map<String, dynamic>
        ? PaymentSnapshot.fromJson(paymentRows.first as Map<String, dynamic>)
        : null;
    return OrderDetail.fromJson(
      orderRows.first as Map<String, dynamic>,
      lines: lines,
      payment: payment,
    );
  }

  Future<CheckoutResult> createCheckout(CheckoutDraft draft) async {
    await _ensureSignedIn();
    if (!draft.isValid) {
      throw SupabaseRestException(draft.validationErrors.first);
    }
    final response = await client.post(
      SupabaseConfig.functionsUri('create-checkout'),
      headers: _authHeaders,
      body: jsonEncode(draft.toJson()),
    );
    return CheckoutResult.fromJson(_decode(response));
  }

  Future<List<CheckoutStore>> fetchActiveCheckoutStores() async {
    await _ensureSignedIn();
    final response = await client.get(
      SupabaseConfig.restUri('stores', {
        'select':
            'id,name,district,city,province,address_line,rajaongkir_location_id,packing_weight_grams',
        'is_active': 'eq.true',
        'order': 'name.asc,id.asc',
        'limit': '20',
      }),
      headers: _authHeaders,
    );
    return _decodeList(response)
        .whereType<Map<String, dynamic>>()
        .map(CheckoutStore.fromJson)
        .where((store) => store.isUsable)
        .toList(growable: false);
  }

  Future<List<TrustedCourierService>> discoverCheckoutServicesV2(
    CheckoutV2Draft draft,
  ) async {
    await _ensureSignedIn();
    if (!draft.isContextValid) {
      throw SupabaseRestException(draft.contextValidationErrors.first);
    }
    final payload = <String, dynamic>{
      ...draft.toJson(),
      'courier_code': _allCourierCodes,
      'courier_service': '',
      'discover_only': true,
    };
    final response = await client.post(
      SupabaseConfig.functionsUri('create-checkout-quote-v2'),
      headers: _authHeaders,
      body: jsonEncode(payload),
    );
    final decoded = _decode(response);
    final rawServices = decoded['services'];
    if (rawServices is! List) {
      throw const SupabaseRestException('Layanan kurir belum tersedia.');
    }
    final services = rawServices
        .whereType<Map<String, dynamic>>()
        .map(_trustedCourierFromJson)
        .where((service) => service.hasIdentity && (service.cost ?? 0) > 0)
        .toList(growable: false);
    if (services.isEmpty) {
      throw const SupabaseRestException(
        'Tidak ada layanan kurir untuk rute ini.',
      );
    }
    return services;
  }

  Future<CheckoutV2Quote> createCheckoutQuoteV2(CheckoutV2Draft draft) async {
    await _ensureSignedIn();
    if (!draft.isValid) {
      throw SupabaseRestException(draft.validationErrors.first);
    }
    final response = await client.post(
      SupabaseConfig.functionsUri('create-checkout-quote-v2'),
      headers: _authHeaders,
      body: jsonEncode(draft.toJson()),
    );
    return CheckoutV2Quote.fromJson(_decode(response));
  }

  Future<CheckoutCommitResult> commitCheckoutV2({
    required String quoteId,
    required String idempotencyKey,
  }) async {
    await _ensureSignedIn();
    final quote = _validatedUuid(
      quoteId,
      fallback: 'Quote checkout belum dipilih.',
    );
    final key = _validatedUuid(
      idempotencyKey,
      fallback: 'Kunci checkout belum valid.',
    );
    final response = await client.post(
      SupabaseConfig.functionsUri('commit-checkout-v2'),
      headers: _authHeaders,
      body: jsonEncode({'quote_id': quote, 'idempotency_key': key}),
    );
    return CheckoutCommitResult.fromJson(_decode(response));
  }

  Future<PaymentResult> createPayment(String orderId) async {
    await _ensureSignedIn();
    final trimmedOrderId = orderId.trim();
    if (trimmedOrderId.isEmpty) {
      throw const SupabaseRestException('Order belum dipilih.');
    }
    final response = await client.post(
      SupabaseConfig.functionsUri('create-payment'),
      headers: _authHeaders,
      body: jsonEncode({'order_id': trimmedOrderId}),
    );
    return PaymentResult.fromJson(_decode(response));
  }

  Future<PaymentSessionResult> createPaymentV2(String orderId) async {
    await _ensureSignedIn();
    if (!SupabaseConfig.e7PaymentSandboxEnabled) {
      throw const SupabaseRestException(
        'Pembayaran Midtrans Sandbox belum diaktifkan.',
      );
    }
    final id = _validatedUuid(orderId, fallback: 'Pesanan belum dipilih.');
    final response = await client.post(
      SupabaseConfig.functionsUri('create-payment-v2'),
      headers: _authHeaders,
      body: jsonEncode({'order_id': id}),
    );
    final payload = _decode(response);
    return PaymentSessionResult.fromJson(payload);
  }

  Future<PaymentRefreshResult> refreshPaymentStatusV2(String orderId) async {
    await _ensureSignedIn();
    if (!SupabaseConfig.e7PaymentSandboxEnabled) {
      throw const SupabaseRestException(
        'Reconciliation pembayaran Sandbox belum diaktifkan.',
      );
    }
    final id = _validatedUuid(orderId, fallback: 'Pesanan belum dipilih.');
    final response = await client.post(
      SupabaseConfig.functionsUri('refresh-payment-status-v2'),
      headers: _authHeaders,
      body: jsonEncode({'order_id': id}),
    );
    return PaymentRefreshResult.fromJson(_decode(response));
  }

  Future<void> addToCart({
    required String productId,
    required int quantity,
  }) async {
    await _ensureSignedIn();
    if (quantity <= 0) {
      throw const SupabaseRestException('Jumlah produk harus lebih dari nol.');
    }
    if (SupabaseConfig.useCartRpc) {
      await _invokeCartRpc(
        'increment_cart_item',
        {'p_product_id': productId, 'p_quantity': quantity},
        fallback: 'Produk tidak dapat dimasukkan ke keranjang.',
      );
      return;
    }
    final matchingItems = (await fetchCart())
        .where((item) => item.productId == productId)
        .toList();
    final existing = matchingItems.isEmpty ? null : matchingItems.first;
    if (existing != null) {
      await updateCartQuantity(
        cartItemId: existing.id,
        quantity: existing.quantity + quantity,
      );
      return;
    }
    final response = await client.post(
      SupabaseConfig.restUri('cart_items'),
      headers: {..._authHeaders, 'Prefer': 'return=representation'},
      body: jsonEncode({
        'user_id': _currentUserId,
        'product_id': productId,
        'quantity': quantity,
      }),
    );
    _ensureSuccess(
      response,
      fallback: 'Produk tidak dapat dimasukkan ke keranjang.',
    );
  }

  Future<void> updateCartQuantity({
    required String cartItemId,
    required int quantity,
  }) async {
    await _ensureSignedIn();
    if (quantity <= 0) {
      if (SupabaseConfig.useCartRpc) {
        await _invokeCartRpc(
          'set_cart_item_quantity',
          {'p_cart_item_id': cartItemId, 'p_quantity': 0},
          fallback: 'Jumlah keranjang tidak dapat diperbarui.',
        );
        return;
      }
      await removeFromCart(cartItemId);
      return;
    }
    if (SupabaseConfig.useCartRpc) {
      await _invokeCartRpc(
        'set_cart_item_quantity',
        {'p_cart_item_id': cartItemId, 'p_quantity': quantity},
        fallback: 'Jumlah keranjang tidak dapat diperbarui.',
      );
      return;
    }
    final response = await client.patch(
      SupabaseConfig.restUri('cart_items', {'id': 'eq.$cartItemId'}),
      headers: {..._authHeaders, 'Prefer': 'return=representation'},
      body: jsonEncode({'quantity': quantity}),
    );
    _ensureSuccess(
      response,
      fallback: 'Jumlah keranjang tidak dapat diperbarui.',
    );
  }

  Future<void> removeFromCart(String cartItemId) async {
    await _ensureSignedIn();
    final response = await client.delete(
      SupabaseConfig.restUri('cart_items', {'id': 'eq.$cartItemId'}),
      headers: _authHeaders,
    );
    _ensureSuccess(
      response,
      fallback: 'Produk tidak dapat dihapus dari keranjang.',
    );
  }

  Future<void> _invokeCartRpc(
    String functionName,
    Map<String, dynamic> body, {
    required String fallback,
  }) async {
    final response = await client.post(
      SupabaseConfig.rpcUri(functionName),
      headers: _authHeaders,
      body: jsonEncode(body),
    );
    _ensureSuccess(response, fallback: fallback);
  }

  TrustedCourierService _trustedCourierFromJson(Map<String, dynamic> json) {
    return TrustedCourierService(
      code: '${json['code'] ?? ''}'.trim(),
      name: '${json['name'] ?? ''}'.trim(),
      service: '${json['service'] ?? ''}'.trim(),
      description: '${json['description'] ?? ''}'.trim(),
      cost: _optionalNonNegativeInt(json['cost']),
      etd: _optionalText(json['etd']),
    );
  }

  int? _optionalNonNegativeInt(dynamic value) {
    if (value is num &&
        value.isFinite &&
        value >= 0 &&
        value == value.toInt()) {
      return value.toInt();
    }
    final parsed = int.tryParse('$value');
    return parsed != null && parsed >= 0 ? parsed : null;
  }

  String? _optionalText(dynamic value) {
    if (value == null) return null;
    final text = '$value'.trim();
    return text.isEmpty ? null : text;
  }

  Future<bool> signInWithGoogle({required String redirectTo}) async {
    if (_authClient == null) return false;
    try {
      return await _authClient.auth.signInWithOAuth(
        supabase.OAuthProvider.google,
        redirectTo: redirectTo,
        authScreenLaunchMode: LaunchMode.externalApplication,
      );
    } on supabase.AuthException catch (error) {
      throw SupabaseRestException(error.message);
    }
  }

  Map<String, String> get _publicHeaders {
    _ensureConfigured();
    return {
      'apikey': SupabaseConfig.publishableKey,
      'Content-Type': 'application/json',
    };
  }

  Map<String, String> get _authHeaders {
    final currentSession = session;
    return {
      ..._publicHeaders,
      if (currentSession?.accessToken.isNotEmpty == true)
        'Authorization': 'Bearer ${currentSession!.accessToken}',
    };
  }

  void _ensureConfigured() {
    if (!SupabaseConfig.isConfigured) {
      throw const SupabaseRestException(
        'Layanan akun sedang dalam persiapan. Silakan coba lagi beberapa saat lagi.',
      );
    }
  }

  void _requireSignedIn() {
    final currentSession = session;
    if (currentSession?.accessToken.isNotEmpty != true ||
        currentSession?.userId == null) {
      throw const SupabaseRestException(
        'Silakan masuk sebelum mengakses data akun.',
      );
    }
  }

  String get _currentUserId {
    final userId = session?.userId;
    if (userId == null || userId.isEmpty) {
      throw const SupabaseRestException(
        'Silakan masuk sebelum mengakses data akun.',
      );
    }
    return userId;
  }

  Future<void> _ensureSignedIn() async {
    final currentSession = session;
    if (currentSession?.isExpired == true) {
      if (currentSession?.refreshToken == null) {
        await _clearSession();
        throw const SupabaseRestException(
          'Sesi sudah berakhir. Silakan masuk lagi.',
        );
      }
      await refreshSession();
    }
    _requireSignedIn();
  }

  void _ensureSuccess(http.Response response, {required String fallback}) {
    if (response.statusCode >= 200 && response.statusCode < 300) return;
    final payload = _decodeJson(response);
    final message = payload is Map<String, dynamic>
        ? payload['message'] ?? payload['msg'] ?? payload['hint']
        : null;
    throw SupabaseRestException(
      '${message ?? fallback}',
      statusCode: response.statusCode,
    );
  }

  Future<void> _saveSession(SupabaseSession session) async {
    _session = session;
    _sessionChanges.add(session);
    if (_authClient != null) return;
    await storage.write(key: _accessTokenKey, value: session.accessToken);
    if (session.refreshToken != null) {
      await storage.write(key: _refreshTokenKey, value: session.refreshToken);
    }
    if (session.userId != null) {
      await storage.write(key: _userIdKey, value: session.userId);
    }
    if (session.email != null) {
      await storage.write(key: _emailKey, value: session.email);
    }
    if (session.expiresAt != null) {
      await storage.write(
        key: _expiresAtKey,
        value: session.expiresAt!.toIso8601String(),
      );
    }
  }

  Future<void> _clearSession() async {
    if (_authClient != null) {
      if (_authClient.auth.currentSession != null) {
        try {
          await _authClient.auth.signOut(scope: supabase.SignOutScope.local);
        } on supabase.AuthException {
          // Local state is still cleared when server revocation is unavailable.
        }
      }
      _setSession(null);
      return;
    }
    _session = null;
    _sessionChanges.add(null);
    await storage.delete(key: _accessTokenKey);
    await storage.delete(key: _refreshTokenKey);
    await storage.delete(key: _userIdKey);
    await storage.delete(key: _emailKey);
    await storage.delete(key: _expiresAtKey);
  }

  DateTime? _parseStoredExpiry(String? value) {
    if (value == null || value.isEmpty) return null;
    return DateTime.tryParse(value);
  }

  SupabaseSession? _sessionFromBrowserCallback(Uri uri) {
    if (uri.fragment.isEmpty) return null;
    final values = Uri.splitQueryString(uri.fragment);
    final accessToken = values['access_token'];
    if (accessToken == null || accessToken.isEmpty) return null;
    return SupabaseSession.fromStored(
      accessToken: accessToken,
      refreshToken: values['refresh_token'],
      expiresAt: _parseStoredExpiry(values['expires_at']),
    );
  }

  Map<String, dynamic> _decode(http.Response response) {
    final payload = _decodeJson(response);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final message = payload is Map<String, dynamic>
          ? payload['msg'] ?? payload['message'] ?? payload['reason']
          : null;
      throw SupabaseRestException(
        '${message ?? 'Layanan belum merespons. Silakan coba lagi sebentar lagi.'}',
        statusCode: response.statusCode,
      );
    }
    if (payload is! Map<String, dynamic>) {
      throw const SupabaseRestException('Respons layanan tidak valid.');
    }
    return payload;
  }

  List<dynamic> _decodeList(http.Response response) {
    final payload = _decodeJson(response);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final message = payload is Map<String, dynamic>
          ? payload['message'] ?? payload['hint']
          : null;
      throw SupabaseRestException('$message', statusCode: response.statusCode);
    }
    if (payload is! List<dynamic>) {
      throw const SupabaseRestException('Response daftar produk tidak valid.');
    }
    return payload;
  }

  dynamic _decodeJson(http.Response response) {
    try {
      return jsonDecode(response.body);
    } catch (_) {
      throw SupabaseRestException(
        'Respons layanan tidak dapat dibaca (${response.statusCode}).',
        statusCode: response.statusCode,
      );
    }
  }

  SupabaseSession? _fromSdkSession(supabase.Session? session) {
    if (session == null) return null;
    return SupabaseSession.fromStored(
      accessToken: session.accessToken,
      refreshToken: session.refreshToken,
      userId: session.user.id,
      email: session.user.email,
    );
  }

  SupabaseSession _storeSdkSession(supabase.Session session) {
    final value = _fromSdkSession(session)!;
    _setSession(value);
    return value;
  }

  void _setSession(SupabaseSession? value) {
    _session = value;
    _sessionChanges.add(value);
  }

  void close() {
    _authSubscription?.cancel();
    _sessionChanges.close();
    client.close();
  }
}
