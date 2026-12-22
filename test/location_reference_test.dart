import 'package:flutter_test/flutter_test.dart';

import 'package:ongkirin/data/models/location_reference.dart';

void main() {
  test('location reference preserves RajaOngkir hierarchy fields', () {
    final location = LocationReference.fromJson({
      'id': 123,
      'subdistrict_name': 'Gambir',
      'district_name': 'Gambir',
      'city_name': 'Jakarta Pusat',
      'province_name': 'DKI Jakarta',
    });

    expect(location.id, 123);
    expect(location.name, 'Gambir');
    expect(location.districtName, 'Gambir');
    expect(location.cityName, 'Jakarta Pusat');
    expect(location.provinceName, 'DKI Jakarta');
    expect(
      location.hierarchyLabel,
      'Gambir, Jakarta Pusat, DKI Jakarta',
    );
  });
}
