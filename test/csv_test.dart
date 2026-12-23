import 'package:appsy_crm/utils/csv.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('CSV parser handles quoted commas and escaped quotes', () {
    final rows = parseCsv(
      'name,phone,note\r\n'
      '"Rahul, Kumar",9876543210,"Interested in ""A"" tower"\r\n',
    );
    expect(rows, [
      ['name', 'phone', 'note'],
      ['Rahul, Kumar', '9876543210', 'Interested in "A" tower'],
    ]);
  });

  test('CSV parser ignores blank rows', () {
    expect(parseCsv('name,phone\n\nMeena,9123456789\n'), [
      ['name', 'phone'],
      ['Meena', '9123456789'],
    ]);
  });
}
