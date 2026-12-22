import 'package:flutter/foundation.dart';

import '../../data/models/checkout_v2.dart';
import '../../data/repositories/checkout_v2_repository.dart';
import '../../data/services/supabase_rest_service.dart';

enum CheckoutV2State {
  editing,
  invalid,
  discoveringServices,
  servicesReady,
  quoting,
  reviewReady,
  unavailable,
  error,
}

class CheckoutV2Controller extends ChangeNotifier {
  final CheckoutV2Repository repository;

  CheckoutV2Controller({required this.repository});

  CheckoutV2State state = CheckoutV2State.editing;
  CheckoutV2Draft? draft;
  List<TrustedCourierService> services = const [];
  CheckoutV2Quote? quote;
  String? errorMessage;
  int ownerEpoch = 0;
  int draftRevision = 0;
  int _requestEpoch = 0;
  bool _disposed = false;

  bool get canReview => state == CheckoutV2State.reviewReady && quote != null;

  void setDraft(CheckoutV2Draft value) {
    draftRevision++;
    _requestEpoch++;
    draft = value;
    services = const [];
    quote = null;
    errorMessage = null;
    state = value.isValid ? CheckoutV2State.editing : CheckoutV2State.invalid;
    notifyListeners();
  }

  void setCourierDraft(CheckoutV2Draft value) {
    draftRevision++;
    _requestEpoch++;
    draft = value;
    quote = null;
    errorMessage = null;
    state = value.isValid
        ? CheckoutV2State.servicesReady
        : CheckoutV2State.invalid;
    notifyListeners();
  }

  void markUnavailable(String reason) {
    _requestEpoch++;
    services = const [];
    quote = null;
    errorMessage = reason;
    state = CheckoutV2State.unavailable;
    notifyListeners();
  }

  void clearForAccountChange() {
    ownerEpoch++;
    draftRevision++;
    _requestEpoch++;
    draft = null;
    services = const [];
    quote = null;
    errorMessage = null;
    state = CheckoutV2State.editing;
    notifyListeners();
  }

  Future<void> discoverServices() async {
    final currentDraft = draft;
    if (currentDraft == null || !currentDraft.isContextValid) {
      state = CheckoutV2State.invalid;
      errorMessage =
          currentDraft?.contextValidationErrors.firstOrNull ??
          'Lengkapi konteks checkout terlebih dahulu.';
      notifyListeners();
      return;
    }
    final request = ++_requestEpoch;
    final capturedOwner = ownerEpoch;
    final capturedRevision = draftRevision;
    state = CheckoutV2State.discoveringServices;
    errorMessage = null;
    quote = null;
    notifyListeners();
    try {
      final result = await repository.discoverServices(currentDraft);
      if (!_isCurrent(request, capturedOwner, capturedRevision)) return;
      services = List.unmodifiable(result);
      state = CheckoutV2State.servicesReady;
    } catch (error) {
      if (!_isCurrent(request, capturedOwner, capturedRevision)) return;
      services = const [];
      state = CheckoutV2State.error;
      errorMessage = friendlyCheckoutError(
        error,
        fallback: 'Layanan kurir belum dapat dimuat. Coba lagi.',
      );
    }
    notifyListeners();
  }

  Future<void> createQuote({
    required String courierCode,
    required String courierService,
  }) async {
    final currentDraft = draft;
    if (currentDraft == null || !currentDraft.isValid) {
      state = CheckoutV2State.invalid;
      errorMessage =
          currentDraft?.validationErrors.firstOrNull ??
          'Lengkapi konteks checkout terlebih dahulu.';
      notifyListeners();
      return;
    }
    final service = services.where(
      (candidate) =>
          candidate.code.toLowerCase() == courierCode.toLowerCase() &&
          candidate.service.toLowerCase() == courierService.toLowerCase(),
    );
    if (service.length != 1) {
      state = CheckoutV2State.invalid;
      errorMessage = 'Pilih satu layanan kurir yang masih tersedia.';
      notifyListeners();
      return;
    }
    final request = ++_requestEpoch;
    final capturedOwner = ownerEpoch;
    final capturedRevision = draftRevision;
    state = CheckoutV2State.quoting;
    errorMessage = null;
    quote = null;
    notifyListeners();
    try {
      final result = await repository.createQuote(
        currentDraft,
        courierCode: courierCode,
        courierService: courierService,
      );
      if (!_isCurrent(request, capturedOwner, capturedRevision)) return;
      if (!result.matches(currentDraft) || result.isExpired) {
        state = CheckoutV2State.error;
        errorMessage =
            'Quote berubah atau sudah kedaluwarsa. Muat ulang quote.';
      } else {
        quote = result;
        state = CheckoutV2State.reviewReady;
      }
    } on FormatException catch (error) {
      if (!_isCurrent(request, capturedOwner, capturedRevision)) return;
      state = CheckoutV2State.error;
      errorMessage = error.message;
    } catch (error) {
      if (!_isCurrent(request, capturedOwner, capturedRevision)) return;
      state = CheckoutV2State.error;
      errorMessage = friendlyCheckoutError(
        error,
        fallback: 'Quote checkout belum dapat dibuat. Coba lagi.',
      );
    }
    notifyListeners();
  }

  bool _isCurrent(int request, int owner, int revision) {
    return !_disposed &&
        request == _requestEpoch &&
        owner == ownerEpoch &&
        revision == draftRevision;
  }

  @override
  void dispose() {
    _disposed = true;
    _requestEpoch++;
    super.dispose();
  }
}

/// Maps backend and transport failures into actionable Indonesian UX copy
/// without exposing secrets or raw stack traces.
String friendlyCheckoutError(Object error, {required String fallback}) {
  if (error is FormatException) return error.message;
  if (error is SupabaseRestException) {
    final code = error.statusCode;
    final msg = error.message.trim();
    final lower = msg.toLowerCase();
    if (code == 429 ||
        lower.contains('daily limit') ||
        lower.contains('kuota harian')) {
      return 'Kuota harian layanan ongkir sedang habis. Coba lagi nanti atau periksa API key backend.';
    }
    if (code == 401 || lower.contains('sesi login')) {
      return 'Sesi login sudah berakhir. Silakan masuk kembali.';
    }
    if (code == 409 || lower.contains('cart berubah')) {
      return 'Isi keranjang berubah. Muat ulang keranjang sebelum memuat layanan kurir.';
    }
    if (code == 422 && msg.isNotEmpty) {
      return msg;
    }
    if (code == 502 || code == 503 || code == 504) {
      return 'Layanan ongkir sedang sibuk atau belum merespons. Coba lagi dalam beberapa saat.';
    }
    if (msg.isNotEmpty) return msg;
  }
  return fallback;
}

extension<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
