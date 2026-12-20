import '../models/order_detail.dart';
import '../models/order_summary.dart';
import '../services/supabase_rest_service.dart';

abstract interface class OrdersRepository {
  Future<List<OrderSummary>> fetchOrders();

  Future<OrderDetail> fetchOrderDetail(String orderId);
}

class SupabaseOrdersRepository implements OrdersRepository {
  final SupabaseRestService service;

  const SupabaseOrdersRepository({required this.service});

  @override
  Future<List<OrderSummary>> fetchOrders() => service.fetchOrders();

  @override
  Future<OrderDetail> fetchOrderDetail(String orderId) =>
      service.fetchOrderDetail(orderId);
}
