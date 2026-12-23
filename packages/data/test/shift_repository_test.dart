import 'dart:io';

import 'package:pos_data/pos_data.dart';
import 'package:pos_domain/pos_domain.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:test/test.dart';

void main() {
  late AppDatabase db;
  late SqliteShiftRepository shifts;
  late SqliteOrderRepository orders;

  const item = NewOrderItem(
      productId: 'a', name: 'x', unitPrice: Money.pounds(600), quantity: 1);

  setUp(() {
    db = AppDatabase.open(
      sqlite3.openInMemory(),
      schemaSql: File('../../db/schema.sql').readAsStringSync(),
      constraintsSql: File('../../db/constraints.sql').readAsStringSync(),
    );
    shifts = SqliteShiftRepository(db);
    orders =
        SqliteOrderRepository(db, currentUser: () => shifts.currentUserId);
    orders.seedDemo(const [SeedProduct('a', 'x', Money.pounds(600), [])]);
    shifts.setPins(manager: '9999', cashier: '1111');
  });
  tearDown(() => db.close());

  test('pins are hashed, checked and set once', () {
    expect(shifts.needsSetup, isFalse);
    final stored = db.raw.select('SELECT "pinHash" FROM "User"');
    expect(stored.every((r) => !(r.values.first as String).contains('1111')),
        isTrue);
    expect(shifts.signIn(UserRole.cashier, '9999'), isFalse);
    expect(shifts.role, isNull);
    expect(shifts.signIn(UserRole.cashier, '1111'), isTrue);
    expect(() => shifts.setPins(manager: '1234', cashier: '4321'),
        throwsStateError);
  });

  test('cannot take payment without an open shift', () {
    shifts.signIn(UserRole.cashier, '1111');
    expect(
      () => orders.save([item],
          payment: const PaymentInput(PayMethod.cash,
              received: Money.pounds(600))),
      throwsStateError,
    );
  });

  test('Z report adds up the drawer and is kept', () {
    shifts.signIn(UserRole.manager, '9999');
    shifts.openShift(const Money.pounds(1000));
    orders.save([item],
        payment: const PaymentInput(PayMethod.cash,
            received: Money.pounds(1000)));
    orders.save([item],
        payment: const PaymentInput(PayMethod.shamCash,
            received: Money.pounds(600)));
    shifts.addCashMovement(const Money.pounds(200), 'خبز', isOut: true);
    shifts.addCashMovement(const Money.pounds(50), 'فكة', isOut: false);

    final report = shifts.closeShift(const Money.pounds(1400));
    expect(report.sequence, 1);
    expect(report.orderCount, 2);
    expect(report.cashSales, const Money.pounds(600));
    expect(report.shamCashSales, const Money.pounds(600));
    expect(report.expected, const Money.pounds(1450));
    expect(report.difference, const Money.pounds(-50));
    expect(shifts.currentShift(), isNull);
    expect(shifts.reports().single.counted, const Money.pounds(1400));

    shifts.openShift(Money.zero);
    expect(shifts.closeShift(Money.zero).sequence, 2);
  });

  test('cashier cannot move cash or read reports', () {
    shifts.signIn(UserRole.cashier, '1111');
    shifts.openShift(Money.zero);
    expect(
      () => shifts.addCashMovement(const Money(100), 'x', isOut: true),
      throwsStateError,
    );
    expect(shifts.reports, throwsStateError);
  });
}
