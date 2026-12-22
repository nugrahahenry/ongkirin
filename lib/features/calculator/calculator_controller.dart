import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../core/config/app_config.dart';
import '../../core/errors/api_exception.dart';
import '../../core/location/current_location_service.dart';
import '../../core/storage/api_key_storage.dart';
import '../../core/storage/location_history_storage.dart';
import '../../data/models/location_reference.dart';
import '../../data/models/calculation_snapshot.dart';
import '../../data/models/shipping_option.dart';
import '../../data/models/shipping_result_tools.dart';
import '../../data/services/rajaongkir_service.dart';
import '../../core/validation/weight_parser.dart';

enum CalculationStatus { idle, loading, success, empty, failure }

class CalculatorController extends ChangeNotifier {
  final RajaOngkirService service;
  final FlutterSecureStorage secureStorage;
  final ApiKeyStorage apiKeyStorage;
  final LocationHistoryStorage locationHistoryStorage;
  final CurrentLocationService currentLocationService;

  CalculatorController({
    RajaOngkirService? service,
    FlutterSecureStorage? secureStorage,
    LocationHistoryStorage? locationHistoryStorage,
    CurrentLocationService? currentLocationService,
  }) : service = service ?? RajaOngkirService(),
       secureStorage = secureStorage ?? const FlutterSecureStorage(),
       apiKeyStorage = createApiKeyStorage(secureStorage),
       locationHistoryStorage =
           locationHistoryStorage ??
           createLocationHistoryStorage(secureStorage),
       currentLocationService =
           currentLocationService ?? CurrentLocationService();

  String? apiKey;
  LocationReference? origin;
  LocationReference? destination;
  String weightText = '1';
  String weightUnit = 'kg';
  CourierChoice selectedCourier = AppConfig.courierOptions.first;
  CalculationStatus status = CalculationStatus.idle;
  String? errorMessage;
  List<ShippingOption> options = const [];
  CalculationSnapshot? snapshot;
  List<LocationReference> recentDestinations = const [];
  Set<String>? availableCourierCodes;
  int _calculationEpoch = 0;

  bool get hasApiKey =>
      AppConfig.usesWebProxy || (apiKey != null && apiKey!.trim().isNotEmpty);
  bool get isLoading => status == CalculationStatus.loading;
  bool get hasAvailabilitySnapshot => availableCourierCodes != null;

  bool isCourierAvailable(CourierChoice courier) {
    if (courier.code == AppConfig.allCouriers || !hasAvailabilitySnapshot) {
      return true;
    }
    return availableCourierCodes!.contains(courier.code);
  }

  Future<void> loadSavedApiKey() async {
    apiKey = await apiKeyStorage.read();
    recentDestinations = await locationHistoryStorage.read();
    notifyListeners();
  }

  Future<void> saveApiKey(String value) async {
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      throw const ApiException('API key belum diisi.');
    }
    await apiKeyStorage.write(trimmed);
    apiKey = trimmed;
    errorMessage = null;
    notifyListeners();
  }

  void setOrigin(LocationReference value) {
    origin = value;
    _invalidateCalculation();
    _clearError();
    notifyListeners();
  }

  void setDestination(LocationReference value) {
    destination = value;
    _invalidateCalculation();
    recentDestinations = [
      value,
      ...recentDestinations.where((item) => item.id != value.id),
    ].take(5).toList();
    unawaited(locationHistoryStorage.write(recentDestinations));
    _clearError();
    notifyListeners();
  }

  Future<LocationReference> resolveCurrentOrigin() {
    return currentLocationService.resolveOrigin(
      apiKey: apiKey ?? '',
      service: service,
    );
  }

  void swapLocations() {
    final currentOrigin = origin;
    origin = destination;
    destination = currentOrigin;
    _invalidateCalculation();
    _clearError();
    notifyListeners();
  }

  void setWeight(String value) {
    weightText = value;
    _invalidateCalculation();
    _clearError();
    notifyListeners();
  }

  void setWeightUnit(String value) {
    final grams = weightInGrams;
    weightUnit = value;
    if (grams != null) {
      weightText = WeightParser.formatGrams(grams, unit: value);
    }
    _invalidateCalculation();
    notifyListeners();
  }

  void setWeightPreset(int grams) {
    _setWeightFromGrams(grams);
    _invalidateCalculation();
    _clearError();
    notifyListeners();
  }

  void addWeight(int grams) {
    final currentGrams = weightInGrams ?? 0;
    final nextGrams = currentGrams + grams;
    if (nextGrams > 0) _setWeightFromGrams(nextGrams);
    _invalidateCalculation();
    _clearError();
    notifyListeners();
  }

  void _setWeightFromGrams(int grams) {
    if (grams >= 1000) {
      weightUnit = 'kg';
      weightText = WeightParser.formatGrams(grams, unit: 'kg');
    } else {
      weightUnit = 'gram';
      weightText = '$grams';
    }
  }

  void setCourier(CourierChoice value) {
    selectedCourier = value;
    _invalidateCalculation();
    _clearError();
    notifyListeners();
  }

  int? get weightInGrams {
    return WeightParser.parse(weightText, weightUnit).grams;
  }

  String? get validationMessage {
    if (!AppConfig.usesWebProxy && !hasApiKey) {
      return 'Tambahkan API key RajaOngkir terlebih dahulu.';
    }
    if (origin == null) return 'Pilih kota asal pengiriman.';
    if (destination == null) return 'Pilih kota tujuan pengiriman.';
    final weight = WeightParser.parse(weightText, weightUnit);
    if (!weight.isValid) return weight.errorMessage;
    return null;
  }

  Future<void> calculate() async {
    final validation = validationMessage;
    if (validation != null) {
      errorMessage = validation;
      status = CalculationStatus.failure;
      notifyListeners();
      return;
    }

    final requestEpoch = ++_calculationEpoch;
    final requestOrigin = origin!;
    final requestDestination = destination!;
    final requestWeight = weightInGrams!;
    final requestCourier = selectedCourier.code;
    status = CalculationStatus.loading;
    errorMessage = null;
    options = const [];
    snapshot = null;
    notifyListeners();

    try {
      final result = await service.calculateCost(
        apiKey: apiKey ?? '',
        originId: requestOrigin.id,
        destinationId: requestDestination.id,
        weightGrams: requestWeight,
        courier: requestCourier,
      );
      if (requestEpoch != _calculationEpoch) return;
      final marked = ShippingResultTools.markCheapest(result);
      if (requestCourier == AppConfig.allCouriers) {
        availableCourierCodes = null;
      }
      options = marked;
      snapshot = CalculationSnapshot(
        origin: requestOrigin,
        destination: requestDestination,
        weightGrams: requestWeight,
        courierCode: requestCourier,
        options: marked,
      );
      status = options.isEmpty
          ? CalculationStatus.empty
          : CalculationStatus.success;
    } on ApiException catch (error) {
      if (requestEpoch != _calculationEpoch) return;
      errorMessage = error.message;
      status = CalculationStatus.failure;
    } on Exception {
      if (requestEpoch != _calculationEpoch) return;
      status = CalculationStatus.failure;
      errorMessage = 'Koneksi gagal. Periksa internet lalu coba lagi.';
    }
    notifyListeners();
  }

  void resetResult() {
    _calculationEpoch++;
    status = CalculationStatus.idle;
    errorMessage = null;
    options = const [];
    snapshot = null;
    availableCourierCodes = null;
    notifyListeners();
  }

  void _invalidateCalculation() {
    _calculationEpoch++;
    availableCourierCodes = null;
    options = const [];
    snapshot = null;
    errorMessage = null;
    if (status != CalculationStatus.idle) status = CalculationStatus.idle;
  }

  void _clearError() {
    if (status == CalculationStatus.failure) {
      status = CalculationStatus.idle;
      errorMessage = null;
    }
  }

  @override
  void dispose() {
    service.close();
    super.dispose();
  }
}
