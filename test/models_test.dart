import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:ongkirin/data/models/cart_item.dart';
import 'package:ongkirin/data/models/cart_summary.dart';
import 'package:ongkirin/data/models/checkout_result.dart';
import 'package:ongkirin/data/models/checkout_draft.dart';
import 'package:ongkirin/data/models/location_reference.dart';
import 'package:ongkirin/data/models/order_summary.dart';
import 'package:ongkirin/data/models/payment_result.dart';
import 'package:ongkirin/data/models/product.dart';
import 'package:ongkirin/data/models/shipping_option.dart';
import 'package:ongkirin/data/models/supabase_session.dart';
import 'package:ongkirin/data/models/user_address.dart';
import 'package:ongkirin/data/models/user_profile.dart';

void main() {
  group('LocationReference', () {
    test('maps current destination response fields', () {
      final location = LocationReference.fromJson({
        'id': 501,
        'label': 'Kebayoran Baru',
        'district_name': 'Kebayoran Baru',
        'city_name': 'Jakarta Selatan',
        'province_name': 'DKI Jakarta',
      });

      expect(location.id, 501);
      expect(location.name, 'Kebayoran Baru');
      expect(
        location.hierarchyLabel,
        'Kebayoran Baru, Jakarta Selatan, DKI Jakarta',
      );
    });

    test('accepts legacy city id and name fields', () {
      final location = LocationReference.fromJson({
        'city_id': '39',
        'city_name': 'Bandung',
        'province_name': 'Jawa Barat',
      });

      expect(location.id, 39);
      expect(location.name, 'Bandung');
      expect(location.hierarchyLabel, 'Bandung, Jawa Barat');
    });

    test('ignores placeholder label when parsing a location', () {
      final location = LocationReference.fromJson({
        'id': 99,
        'label': '-',
        'subdistrict_name': 'Coblong',
        'city_name': 'Bandung',
        'province_name': 'Jawa Barat',
      });

      expect(location.name, 'Coblong');
      expect(location.hierarchyLabel, 'Coblong, Bandung, Jawa Barat');
    });
  });

  test('ShippingOption parses current cost response', () {
    final option = ShippingOption.fromCurrentJson({
      'name': 'JNE',
      'code': 'jne',
      'service': 'REG',
      'description': 'Layanan reguler',
      'cost': 18000,
      'etd': '2-3',
    });

    expect(option.courierName, 'JNE');
    expect(option.courierCode, 'jne');
    expect(option.service, 'REG');
    expect(option.cost, 18000);
    expect(option.etd, '2-3');
  });

  test('ShippingOption parses legacy cost response', () {
    final option = ShippingOption.fromLegacyJson(
      {'name': 'JNE', 'code': 'jne'},
      {
        'service': 'REG',
        'description': 'Layanan reguler',
        'cost': [
          {'value': 18000, 'etd': '2-3'},
        ],
      },
    );

    expect(option.courierName, 'JNE');
    expect(option.service, 'REG');
    expect(option.cost, 18000);
    expect(option.etd, '2-3');
  });

  test('Supabase product, address, and cart models parse REST payloads', () {
    final product = Product.fromJson({
      'id': 'product-1',
      'name': 'Box Pengiriman',
      'slug': 'box-pengiriman',
      'description': 'Kardus aman',
      'price': 12500,
      'stock': 8,
      'is_active': true,
    });
    final address = UserAddress.fromJson({
      'id': 'address-1',
      'label': 'Kantor',
      'recipient_name': 'Henry',
      'phone': '08123456789',
      'address_line': 'Jl. Contoh 1',
      'city': 'Jakarta',
      'province': 'DKI Jakarta',
      'postal_code': '11450',
      'is_default': true,
    });
    final item = CartItem.fromJson({
      'id': 'cart-1',
      'product_id': 'product-1',
      'quantity': 2,
      'product': {
        'id': product.id,
        'name': product.name,
        'slug': product.slug,
        'description': product.description,
        'price': product.price,
        'stock': product.stock,
      },
    });

    expect(product.price, 12500);
    expect(product.isAvailableFor(2), isTrue);
    expect(address.isDefault, isTrue);
    expect(address.copyWith(isDefault: false).isDefault, isFalse);
    expect(item.quantity, 2);
    expect(item.product?.slug, 'box-pengiriman');
    expect(item.lineTotal, 25000);
    expect(item.isAvailable, isTrue);
    expect(CartSummary([item]).subtotal, 25000);
  });

  test('Supabase session reads nested user and expiry fields', () {
    final session = SupabaseSession.fromJson({
      'access_token': 'access-token',
      'refresh_token': 'refresh-token',
      'expires_at': 4102444800,
      'user': {
        'id': 'user-1',
        'email': 'henry@example.com',
      },
    });

    expect(session.accessToken, 'access-token');
    expect(session.refreshToken, 'refresh-token');
    expect(session.userId, 'user-1');
    expect(session.email, 'henry@example.com');
    expect(session.expiresAt, isNotNull);
    expect(session.isExpired, isFalse);
  });

  test('UserProfile maps role and exposes admin authorization state', () {
    final profile = UserProfile.fromJson({
      'id': 'user-1',
      'full_name': 'Henry Nugraha',
      'phone': '08123456789',
      'role': 'admin',
    });

    expect(profile.fullName, 'Henry Nugraha');
    expect(profile.phone, '08123456789');
    expect(profile.isAdmin, isTrue);
  });

  test('Supabase stored session derives expiry from JWT when missing', () {
    final header = base64Url.encode(utf8.encode('{"alg":"none"}'));
    final payload = base64Url.encode(
      utf8.encode('{"exp":4102444800,"sub":"user-1"}'),
    );
    final session = SupabaseSession.fromStored(
      accessToken: '$header.$payload.signature',
      refreshToken: 'refresh-token',
    );

    expect(session.expiresAt, isNotNull);
    expect(session.isExpired, isFalse);
    expect(session.userId, 'user-1');
  });

  test('OrderSummary parses totals and shipping metadata', () {
    final order = OrderSummary.fromJson({
      'id': 'order-1',
      'invoice_number': 'ONG-0001',
      'status': 'paid',
      'payment_status': 'paid',
      'subtotal': 75000,
      'shipping_cost': 18000,
      'total': 93000,
      'courier_name': 'JNE',
      'courier_service': 'REG',
      'courier_etd': '2-3',
      'recipient_name': 'Henry',
      'shipping_address': 'Jakarta',
      'created_at': '2026-12-19T01:00:00Z',
    });

    expect(order.invoiceNumber, 'ONG-0001');
    expect(order.total, 93000);
    expect(order.courierService, 'REG');
    expect(order.createdAt, isNotNull);
  });

  test('CheckoutDraft validates user input and excludes trusted totals', () {
    const draft = CheckoutDraft(
      addressId: 'address-1',
      originId: 501,
      destinationId: 202,
      weightGrams: 1000,
      courierCode: 'jne',
      courierService: 'REG',
      lines: [CheckoutLine(productId: 'product-1', quantity: 2)],
    );

    expect(draft.isValid, isTrue);
    expect(draft.toJson()['items'], hasLength(1));
    expect(draft.toJson().containsKey('total'), isFalse);
    expect(draft.toJson().containsKey('subtotal'), isFalse);
  });

  test('CheckoutDraft reports invalid checkout fields', () {
    const draft = CheckoutDraft(
      addressId: '',
      originId: 0,
      destinationId: 0,
      weightGrams: 0,
      courierCode: '',
      courierService: '',
      lines: [CheckoutLine(productId: '', quantity: 0)],
    );

    expect(draft.isValid, isFalse);
    expect(
      draft.validationErrors,
      contains('Ada item keranjang yang tidak valid.'),
    );
    expect(draft.validationErrors, contains('Alamat pengiriman belum dipilih.'));
  });

  test('CheckoutResult parses secure function response', () {
    final result = CheckoutResult.fromJson({
      'order_id': 'order-1',
      'invoice_number': 'ONG-0001',
      'status': 'pending',
      'subtotal': 75000,
      'shipping_cost': 18000,
      'total': 93000,
    });

    expect(result.orderId, 'order-1');
    expect(result.invoiceNumber, 'ONG-0001');
    expect(result.total, 93000);
  });

  test('PaymentResult parses Snap token response', () {
    final result = PaymentResult.fromJson({
      'order_id': 'order-1',
      'transaction_id': 'ONG-0001',
      'token': 'snap-token',
      'redirect_url': 'https://app.sandbox.midtrans.com/snap/v2/vtweb/token',
    });

    expect(result.orderId, 'order-1');
    expect(result.transactionId, 'ONG-0001');
    expect(result.token, 'snap-token');
    expect(result.redirectUrl, contains('sandbox.midtrans.com'));
  });
}
