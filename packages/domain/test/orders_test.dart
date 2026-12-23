import 'package:pos_domain/pos_domain.dart';
import 'package:test/test.dart';

void main() {
  test('business date keeps the night shift on the previous day', () {
    expect(businessDate(DateTime(2027, 1, 1, 3, 59)), '2026-12-31');
    expect(businessDate(DateTime(2027, 1, 1, 4)), '2027-01-01');
  });

  test('uuid v7 shape and uniqueness', () {
    final ids = {for (var i = 0; i < 1000; i++) uuidV7()};
    expect(ids.length, 1000);
    expect(
      ids.first,
      matches(r'^[0-9a-f]{8}-[0-9a-f]{4}-7[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$'),
    );
  });
}
