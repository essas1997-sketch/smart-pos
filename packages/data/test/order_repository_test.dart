import 'dart:io';

import 'package:pos_data/pos_data.dart';
import 'package:pos_domain/pos_domain.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:test/test.dart';

void main() {
  late AppDatabase db;
  late SqliteOrderRepository repo;

  const products = [
    SeedProduct('a', 'عربي', Money.pounds(600), [
      SeedModifier('double', 'دبل', Money.pounds(300), 'size', 1),
    ]),
  ];
  const item = NewOrderItem(
    productId: 'a',
    name: 'عربي',
    unitPrice: Money.pounds(600),
    quantity: 2,
    modifiers: [NewModifier('double', 'دبل', Money.pounds(300))],
  );

  int count(String table) => db.raw
      .select('SELECT COUNT(*) FROM "$table"')
      .first
      .values
      .first as int;

  setUp(() {
    db = AppDatabase.open(
      sqlite3.openInMemory(),
      schemaSql: File('../../db/schema.sql').readAsStringSync(),
      constraintsSql: File('../../db/constraints.sql').readAsStringSync(),
    );
    repo = SqliteOrderRepository(db, clock: () => DateTime(2026, 12, 23, 12));
    repo.seedDemo(products);
    repo.seedDemo(products); // إعادة التشغيل لا تكرر شيئاً
  });
  tearDown(() => db.close());

  test('saves order, lines and sync entry with a queue number', () {
    expect(repo.save([item]).queueNumber, 1);
    expect(repo.save([item]).queueNumber, 2);
    expect(count('Product'), 1);
    expect(count('Order'), 2);
    expect(count('OrderItem'), 2);
    expect(count('OrderItemModifier'), 2);
    expect(count('SyncQueue'), 2);
  });

  test('a failed save leaves nothing and keeps the number', () {
    const bad = NewOrderItem(
        productId: 'missing', name: 'x', unitPrice: Money(100), quantity: 1);
    expect(() => repo.save([item, bad]), throwsA(isA<SqliteException>()));
    expect(count('Order'), 0);
    expect(count('SyncQueue'), 0);
    expect(repo.save([item]).queueNumber, 1);
  });
}
