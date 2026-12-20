import '../models/address_draft.dart';
import '../models/user_address.dart';
import '../services/supabase_rest_service.dart';

abstract interface class AddressRepository {
  Future<List<UserAddress>> fetchAddresses();

  Future<UserAddress> createAddress(AddressDraft draft);

  Future<UserAddress> updateAddress(String addressId, AddressDraft draft);

  Future<void> setDefaultAddress(String addressId);

  Future<void> deleteAddress(String addressId);
}

class SupabaseAddressRepository implements AddressRepository {
  final SupabaseRestService service;

  const SupabaseAddressRepository({required this.service});

  @override
  Future<List<UserAddress>> fetchAddresses() => service.fetchAddresses();

  @override
  Future<UserAddress> createAddress(AddressDraft draft) {
    return service.createAddress(
      label: draft.label,
      recipientName: draft.recipientName,
      phone: draft.phone,
      addressLine: draft.addressLine,
      city: draft.city,
      province: draft.province,
      district: draft.district,
      postalCode: draft.postalCode,
      rajaOngkirLocationId: draft.rajaOngkirLocationId,
      latitude: draft.latitude,
      longitude: draft.longitude,
      isDefault: draft.isDefault,
    );
  }

  @override
  Future<UserAddress> updateAddress(String addressId, AddressDraft draft) {
    return service.updateAddress(
      addressId: addressId,
      label: draft.label,
      recipientName: draft.recipientName,
      phone: draft.phone,
      addressLine: draft.addressLine,
      city: draft.city,
      province: draft.province,
      district: draft.district,
      postalCode: draft.postalCode,
      rajaOngkirLocationId: draft.rajaOngkirLocationId,
      latitude: draft.latitude,
      longitude: draft.longitude,
      isDefault: draft.isDefault,
    );
  }

  @override
  Future<void> setDefaultAddress(String addressId) =>
      service.setDefaultAddress(addressId);

  @override
  Future<void> deleteAddress(String addressId) =>
      service.deleteAddress(addressId);
}
