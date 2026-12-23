import 'package:appsy_crm/utils/phone.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('10-digit numbers starting with 91 still get the country code', () {
    expect(internationalPhone('9123456789'), '919123456789');
    expect(internationalPhone('+91 98765 43210'), '919876543210');
  });
}
