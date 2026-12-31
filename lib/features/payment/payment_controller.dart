import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/models/payment_session.dart';
import '../../data/repositories/payment_repository.dart';
import '../../data/services/supabase_rest_service.dart';

enum PaymentControllerState {
  idle,
  creating,
  ready,
  verifying,
  unavailable,
  error,
}

class PaymentController extends ChangeNotifier {
  final PaymentRepository repository;
  final bool enabled;

  PaymentController({required this.repository, required this.enabled});

  PaymentControllerState state = PaymentControllerState.idle;
  String? orderId;
  PaymentSessionResult? session;
  PaymentRefreshResult? lastRefresh;
  String? errorMessage;
  DateTime? lastManualRefreshAt;
  int _accountEpoch = 0;
  int _requestEpoch = 0;
  bool _disposed = false;

  bool get canLaunch =>
      enabled &&
      !isConfirmed &&
      session?.orderId == orderId &&
      session?.canLaunch == true;

  bool get isConfirmed {
    return lastRefresh?.orderId == orderId && lastRefresh?.isConfirmed == true;
  }

  Future<void> createPayment(String value) async {
    final id = value.trim();
    if (id.isEmpty) {
      _setError('Pesanan belum dipilih.');
      return;
    }
    if (!enabled) {
      state = PaymentControllerState.unavailable;
      errorMessage = 'Pembayaran Midtrans Sandbox belum diaktifkan.';
      notifyListeners();
      return;
    }
    final request = ++_requestEpoch;
    final account = _accountEpoch;
    orderId = id;
    session = null;
    lastRefresh = null;
    lastManualRefreshAt = null;
    errorMessage = null;
    state = PaymentControllerState.creating;
    notifyListeners();
    try {
      final result = await repository.createPayment(id);
      if (!_isCurrent(request, account)) return;
      if (result.orderId != id) {
        _setError('Sesi pembayaran tidak sesuai dengan pesanan.');
        return;
      }
      session = result;
      state = result.state == PaymentSessionState.ready
          ? PaymentControllerState.ready
          : PaymentControllerState.verifying;
      if (result.state == PaymentSessionState.unavailable) {
        state = PaymentControllerState.error;
        errorMessage = 'Redirect pembayaran tidak aman atau belum tersedia.';
      }
    } catch (_) {
      if (!_isCurrent(request, account)) return;
      state = PaymentControllerState.error;
      errorMessage = 'Sesi pembayaran belum dapat dibuat. Coba lagi.';
    }
    notifyListeners();
  }

  Future<void> refreshStatus({bool manual = true}) async {
    final id = orderId;
    if (!enabled || id == null || id.isEmpty) {
      state = PaymentControllerState.unavailable;
      errorMessage = 'Status pembayaran belum dapat diperiksa.';
      notifyListeners();
      return;
    }
    if (isConfirmed || state == PaymentControllerState.creating) return;
    final now = DateTime.now().toUtc();
    if (manual &&
        lastManualRefreshAt != null &&
        now.difference(lastManualRefreshAt!) < const Duration(seconds: 5)) {
      errorMessage = 'Tunggu beberapa detik sebelum memeriksa lagi.';
      notifyListeners();
      return;
    }
    final request = ++_requestEpoch;
    final account = _accountEpoch;
    if (manual) lastManualRefreshAt = now;
    state = PaymentControllerState.verifying;
    errorMessage = null;
    notifyListeners();
    try {
      final result = await repository.refreshPaymentStatus(id);
      if (!_isCurrent(request, account)) return;
      if (result.orderId != id) {
        _setError('Status pembayaran tidak sesuai dengan pesanan.');
        return;
      }
      lastRefresh = result;
      state = canLaunch && result.retryable
          ? PaymentControllerState.ready
          : PaymentControllerState.verifying;
    } on SupabaseRestException catch (error) {
      if (!_isCurrent(request, account)) return;
      state = canLaunch
          ? PaymentControllerState.ready
          : PaymentControllerState.verifying;
      errorMessage = error.statusCode == 502
          ? 'Status Midtrans masih menunggu provider. Sesi Sandbox tetap dapat dibuka dan bisa dicek lagi.'
          : error.message;
    } catch (_) {
      if (!_isCurrent(request, account)) return;
      state = canLaunch
          ? PaymentControllerState.ready
          : PaymentControllerState.verifying;
      errorMessage = 'Belum dapat memeriksa status pembayaran.';
    }
    notifyListeners();
  }

  Future<bool> launchSandboxRedirect() async {
    final redirect = session?.redirectUri;
    if (!canLaunch || redirect == null) {
      _setError('Pembayaran belum siap untuk dibuka.');
      return false;
    }
    final launched = await launchUrl(
      redirect,
      mode: LaunchMode.externalApplication,
    );
    if (!launched) {
      errorMessage = 'Halaman pembayaran tidak dapat dibuka.';
      notifyListeners();
    }
    return launched;
  }

  void clearForAccountChange() {
    _accountEpoch++;
    _requestEpoch++;
    orderId = null;
    session = null;
    lastRefresh = null;
    lastManualRefreshAt = null;
    errorMessage = null;
    state = PaymentControllerState.idle;
    notifyListeners();
  }

  void _setError(String message) {
    state = PaymentControllerState.error;
    errorMessage = message;
    notifyListeners();
  }

  bool _isCurrent(int request, int account) {
    return !_disposed && request == _requestEpoch && account == _accountEpoch;
  }

  @override
  void dispose() {
    _disposed = true;
    _requestEpoch++;
    super.dispose();
  }
}
