import 'package:flutter/foundation.dart';

import '../../data/models/address_draft.dart';
import '../../data/models/user_address.dart';
import '../../data/repositories/address_repository.dart';

class AddressController extends ChangeNotifier {
  final AddressRepository repository;

  AddressController({required this.repository});

  List<UserAddress> addresses = const [];
  bool isLoading = false;
  bool isSaving = false;
  String? errorMessage;
  int _accountEpoch = 0;
  int _requestEpoch = 0;
  bool _disposed = false;

  Future<void> load() async {
    final request = ++_requestEpoch;
    final account = _accountEpoch;
    isLoading = true;
    errorMessage = null;
    notifyListeners();
    try {
      final result = await repository.fetchAddresses();
      if (!_isCurrent(request, account)) return;
      addresses = _sort(result);
    } catch (_) {
      if (!_isCurrent(request, account)) return;
      errorMessage = 'Alamat belum dapat dimuat. Coba lagi.';
    } finally {
      if (_isCurrent(request, account)) {
        isLoading = false;
        notifyListeners();
      }
    }
  }

  Future<bool> create(AddressDraft draft) async {
    return _save(() => repository.createAddress(draft), draft);
  }

  Future<bool> update(String id, AddressDraft draft) async {
    return _save(() => repository.updateAddress(id, draft), draft);
  }

  Future<bool> setDefault(String id) async {
    if (id.trim().isEmpty) return false;
    final request = ++_requestEpoch;
    final account = _accountEpoch;
    isSaving = true;
    errorMessage = null;
    notifyListeners();
    try {
      await repository.setDefaultAddress(id);
      if (!_isCurrent(request, account)) return false;
      await _reloadAfterMutation(request, account);
      return true;
    } catch (_) {
      if (_isCurrent(request, account)) {
        errorMessage = 'Alamat utama belum dapat diubah.';
      }
      return false;
    } finally {
      if (_isCurrent(request, account)) {
        isSaving = false;
        notifyListeners();
      }
    }
  }

  Future<bool> delete(String id) async {
    if (id.trim().isEmpty) return false;
    final request = ++_requestEpoch;
    final account = _accountEpoch;
    isSaving = true;
    errorMessage = null;
    notifyListeners();
    try {
      await repository.deleteAddress(id);
      if (!_isCurrent(request, account)) return false;
      await _reloadAfterMutation(request, account);
      return true;
    } catch (_) {
      if (_isCurrent(request, account)) {
        errorMessage = 'Alamat belum dapat dihapus.';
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
    addresses = const [];
    isLoading = false;
    isSaving = false;
    errorMessage = null;
    notifyListeners();
  }

  Future<bool> _save(
    Future<UserAddress> Function() action,
    AddressDraft draft,
  ) async {
    if (!draft.isValid) {
      errorMessage = draft.validationErrors.first;
      notifyListeners();
      return false;
    }
    final request = ++_requestEpoch;
    final account = _accountEpoch;
    isSaving = true;
    errorMessage = null;
    notifyListeners();
    try {
      final saved = await action();
      if (!_isCurrent(request, account)) return false;
      addresses = _sort([
        ...addresses.where((item) => item.id != saved.id),
        saved,
      ]);
      if (draft.isDefault) {
        await _reloadAfterMutation(request, account);
      }
      return true;
    } catch (_) {
      if (_isCurrent(request, account)) {
        errorMessage = 'Alamat belum dapat disimpan.';
      }
      return false;
    } finally {
      if (_isCurrent(request, account)) {
        isSaving = false;
        notifyListeners();
      }
    }
  }

  Future<void> _reloadAfterMutation(int request, int account) async {
    final result = await repository.fetchAddresses();
    if (_isCurrent(request, account)) addresses = _sort(result);
  }

  List<UserAddress> _sort(Iterable<UserAddress> values) {
    final result = values.toList(growable: false);
    return result..sort((a, b) {
      if (a.isDefault != b.isDefault) return a.isDefault ? -1 : 1;
      return a.id.compareTo(b.id);
    });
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
