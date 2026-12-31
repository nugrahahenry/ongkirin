import 'package:flutter/foundation.dart';

import '../../data/models/order_detail.dart';
import '../../data/models/order_summary.dart';
import '../../data/repositories/orders_repository.dart';

class OrdersController extends ChangeNotifier {
  final OrdersRepository repository;

  OrdersController({required this.repository});

  List<OrderSummary> orders = const [];
  OrderDetail? detail;
  bool isLoading = false;
  bool isRefreshing = false;
  bool isLoadingDetail = false;
  String? errorMessage;
  String? detailErrorMessage;
  int _accountEpoch = 0;
  int _requestEpoch = 0;
  int _detailEpoch = 0;
  bool _disposed = false;

  Future<void> load({bool refresh = false}) async {
    final request = ++_requestEpoch;
    final account = _accountEpoch;
    if (refresh && orders.isNotEmpty) {
      isRefreshing = true;
    } else {
      isLoading = true;
    }
    errorMessage = null;
    notifyListeners();
    try {
      final result = await repository.fetchOrders();
      if (!_isCurrent(request, account)) return;
      orders = List.unmodifiable(result);
    } catch (_) {
      if (!_isCurrent(request, account)) return;
      errorMessage = 'Riwayat pesanan belum dapat dimuat. Coba lagi.';
    } finally {
      if (_isCurrent(request, account)) {
        isLoading = false;
        isRefreshing = false;
        notifyListeners();
      }
    }
  }

  Future<void> loadDetail(String orderId) async {
    final request = ++_detailEpoch;
    final account = _accountEpoch;
    bool current() =>
        !_disposed && request == _detailEpoch && account == _accountEpoch;
    final id = orderId.trim();
    if (id.isEmpty) {
      isLoadingDetail = false;
      detail = null;
      detailErrorMessage = 'Pesanan belum dipilih.';
      notifyListeners();
      return;
    }
    isLoadingDetail = true;
    detailErrorMessage = null;
    detail = null;
    notifyListeners();
    try {
      final result = await repository.fetchOrderDetail(id);
      if (!current()) return;
      detail = result;
    } catch (_) {
      if (!current()) return;
      detailErrorMessage =
          'Pesanan tidak dapat dimuat atau tidak tersedia untuk akun ini.';
    } finally {
      if (current()) {
        isLoadingDetail = false;
        notifyListeners();
      }
    }
  }

  void clearForAccountChange() {
    _accountEpoch++;
    _requestEpoch++;
    _detailEpoch++;
    orders = const [];
    detail = null;
    isLoading = false;
    isRefreshing = false;
    isLoadingDetail = false;
    errorMessage = null;
    detailErrorMessage = null;
    notifyListeners();
  }

  bool _isCurrent(int request, int account) {
    return !_disposed && request == _requestEpoch && account == _accountEpoch;
  }

  @override
  void dispose() {
    _disposed = true;
    _requestEpoch++;
    _detailEpoch++;
    super.dispose();
  }
}
