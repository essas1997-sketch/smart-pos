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
    db.raw.execute(
        'INSERT INTO "Shift" ("id","branchId","deviceId","openedById",'
        '"openingFloat","openedAt") '
        "VALUES ('s','demo-branch','demo-device','demo-user',0,1)");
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

  test('cash payment stores bill, payment and change', () {
    repo.save([item],
        payment: const PaymentInput(PayMethod.cash,
            received: Money.pounds(2000)));
    final row = db.raw.select('SELECT * FROM "Payment"').single;
    expect(row['method'], 'CASH');
    expect(row['amount'], 180000);
    expect(row['changeGiven'], 20000);
    expect(count('Bill'), 1);
    expect(count('Shift'), 1);
  });

  test('sham cash keeps the reference and reuses the shift', () {
    const pay = PaymentInput(PayMethod.shamCash,
        received: Money.pounds(1800), reference: '123');
    repo.save([item], payment: pay);
    repo.save([item], payment: pay);
    final rows = db.raw.select('SELECT * FROM "Payment"');
    expect(rows.map((r) => r['method']).toSet(), {'MOBILE_WALLET'});
    expect(rows.first['reference'], '123');
    expect(count('Shift'), 1);
  });

  test('short cash saves nothing', () {
    expect(
      () => repo.save([item],
          payment:
              const PaymentInput(PayMethod.cash, received: Money.pounds(100))),
      throwsArgumentError,
    );
    expect(count('Order'), 0);
    expect(count('Payment'), 0);
  });

  test('a version 1 database gains the reference column', () {
    final raw = sqlite3.openInMemory();
    final schema = File('../../db/schema.sql').readAsStringSync();
    final extra = File('../../db/constraints.sql').readAsStringSync();
    AppDatabase.open(raw, schemaSql: schema, constraintsSql: extra);
    raw.execute('ALTER TABLE "Payment" DROP COLUMN "reference"');
    raw.execute('PRAGMA user_version = 1');
    AppDatabase.open(raw, schemaSql: schema, constraintsSql: extra);
    final columns = raw.select('PRAGMA table_info("Payment")');
    expect(columns.map((c) => c['name']), contains('reference'));
    raw.close();
  });
}
