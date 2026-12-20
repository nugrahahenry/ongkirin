import 'package:flutter/foundation.dart';

import '../../data/models/user_profile.dart';
import '../../data/services/supabase_rest_service.dart';

class AccountController extends ChangeNotifier {
  final SupabaseRestService service;

  AccountController({required this.service});

  UserProfile? profile;
  bool isLoading = false;
  bool isSaving = false;
  String? errorMessage;
  int _accountEpoch = 0;
  int _requestEpoch = 0;
  bool _disposed = false;

  Future<void> load() async {
    if (!service.isSignedIn) {
      clearForAccountChange();
      return;
    }
    final request = ++_requestEpoch;
    final account = _accountEpoch;
    isLoading = true;
    errorMessage = null;
    notifyListeners();
    try {
      final result = await service.fetchProfile();
      if (!_isCurrent(request, account)) return;
      profile = result;
    } catch (_) {
      if (!_isCurrent(request, account)) return;
      errorMessage = 'Profil belum dapat dimuat.';
    } finally {
      if (_isCurrent(request, account)) {
        isLoading = false;
        notifyListeners();
      }
    }
  }

  Future<bool> updateProfile({required String fullName, String? phone}) async {
    final name = fullName.trim();
    if (name.isEmpty || name.length > 100) {
      errorMessage = 'Nama lengkap wajib diisi maksimal 100 karakter.';
      notifyListeners();
      return false;
    }
    final request = ++_requestEpoch;
    final account = _accountEpoch;
    isSaving = true;
    errorMessage = null;
    notifyListeners();
    try {
      final result = await service.updateProfile(
        fullName: name,
        phone: phone?.trim(),
      );
      if (!_isCurrent(request, account)) return false;
      profile = result;
      return true;
    } catch (_) {
      if (_isCurrent(request, account)) {
        errorMessage = 'Profil belum dapat diperbarui.';
      }
      return false;
    } finally {
      if (_isCurrent(request, account)) {
        isSaving = false;
        notifyListeners();
      }
    }
  }

  void clearForAccountChange() {
    _accountEpoch++;
    _requestEpoch++;
    profile = null;
    isLoading = false;
    isSaving = false;
    errorMessage = null;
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
