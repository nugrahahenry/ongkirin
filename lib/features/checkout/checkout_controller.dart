import 'package:flutter/foundation.dart';

import '../../data/models/checkout_draft.dart';
import '../../data/models/checkout_result.dart';
import '../../data/models/payment_result.dart';
import '../../data/services/supabase_rest_service.dart';

enum CheckoutStatus {
  idle,
  creatingOrder,
  orderCreated,
  creatingPayment,
  readyForPayment,
  failure,
}

class CheckoutController extends ChangeNotifier {
  final SupabaseRestService service;

  CheckoutController({required this.service});

  CheckoutStatus status = CheckoutStatus.idle;
  CheckoutDraft? draft;
  CheckoutResult? order;
  PaymentResult? payment;
  String? errorMessage;

  bool get isBusy =>
      status == CheckoutStatus.creatingOrder ||
      status == CheckoutStatus.creatingPayment;

  bool get isReadyForPayment => payment?.token.isNotEmpty == true;

  Future<CheckoutResult?> submitOrder(CheckoutDraft value) async {
    if (!value.isValid) {
      _fail(value.validationErrors.first);
      return null;
    }
    draft = value;
    order = null;
    payment = null;
    errorMessage = null;
    status = CheckoutStatus.creatingOrder;
    notifyListeners();
    try {
      final result = await service.createCheckout(value);
      order = result;
      status = CheckoutStatus.orderCreated;
      notifyListeners();
      return result;
    } on SupabaseRestException catch (error) {
      _fail(error.message);
    } catch (_) {
      _fail('Order tidak dapat dibuat. Periksa koneksi lalu coba lagi.');
    }
    return null;
  }

  Future<PaymentResult?> startPayment() async {
    final currentOrder = order;
    if (currentOrder == null || currentOrder.orderId.isEmpty) {
      _fail('Buat order terlebih dahulu sebelum membayar.');
      return null;
    }
    errorMessage = null;
    status = CheckoutStatus.creatingPayment;
    notifyListeners();
    try {
      final result = await service.createPayment(currentOrder.orderId);
      payment = result;
      status = CheckoutStatus.readyForPayment;
      notifyListeners();
      return result;
    } on SupabaseRestException catch (error) {
      _fail(error.message);
    } catch (_) {
      _fail('Sesi pembayaran tidak dapat dibuat. Coba lagi.');
    }
    return null;
  }

  void reset() {
    status = CheckoutStatus.idle;
    draft = null;
    order = null;
    payment = null;
    errorMessage = null;
    notifyListeners();
  }

  void _fail(String message) {
    status = CheckoutStatus.failure;
    errorMessage = message;
    notifyListeners();
  }
}
