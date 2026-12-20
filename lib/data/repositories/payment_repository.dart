import '../models/payment_session.dart';
import '../services/supabase_rest_service.dart';

abstract interface class PaymentRepository {
  Future<PaymentSessionResult> createPayment(String orderId);

  Future<PaymentRefreshResult> refreshPaymentStatus(String orderId);
}

class SupabasePaymentRepository implements PaymentRepository {
  final SupabaseRestService service;

  const SupabasePaymentRepository({required this.service});

  @override
  Future<PaymentSessionResult> createPayment(String orderId) =>
      service.createPaymentV2(orderId);

  @override
  Future<PaymentRefreshResult> refreshPaymentStatus(String orderId) =>
      service.refreshPaymentStatusV2(orderId);
}
