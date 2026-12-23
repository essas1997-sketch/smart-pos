import 'package:pos_domain/pos_domain.dart';
import 'package:test/test.dart';

void main() {
  test('divRound rounds half away from zero', () {
    expect(divRound(5, 10), 1);
    expect(divRound(-5, 10), -1);
    expect(divRound(4, 10), 0);
  });

  test('quantity and percent', () {
    expect(const Money(333).timesMilli(1500), const Money(500));
    expect(const Money(12345).percent(1000), const Money(1235));
  });

  test('split never loses a unit', () {
    expect(const Money(10000).splitEvenly(3),
        const [Money(3334), Money(3333), Money(3333)]);
    expect(const Money(100).allocate([1, 2]), const [Money(33), Money(67)]);
    expect(const Money(-100).splitEvenly(3),
        const [Money(-34), Money(-33), Money(-33)]);
    for (var total = 0; total < 500; total++) {
      final parts = Money(total).splitEvenly(7);
      expect(parts.fold(Money.zero, (a, b) => a + b), Money(total));
    }
  });

  test('line with modifiers', () {
    // 2 × (250 + 100 دبل) = 700 ليرة
    const line = OrderLine(
      unitPrice: Money.pounds(250),
      qtyMilli: 2000,
      modifiers: [ModifierLine(Money.pounds(100))],
    );
    expect(line.total, const Money.pounds(700));
  });

  test('bill totals: discount, service, tax, rounding', () {
    final t = BillTotals.calculate(
      const [OrderLine(unitPrice: Money(100050))],
      discount: const Money(50),
      serviceBp: 1000,
      taxBp: 500,
    );
    expect(t.service, const Money(10000));
    expect(t.tax, const Money(5500));
    expect(t.total, const Money(115500));
    expect(t.rounding, Money.zero);

    final r = BillTotals.calculate(const [OrderLine(unitPrice: Money(1050))]);
    expect(r.total, const Money(1100));
    expect(r.rounding, const Money(50));
  });

  test('discount above subtotal is rejected', () {
    expect(
      () => BillTotals.calculate(const [OrderLine(unitPrice: Money(100))],
          discount: const Money(101)),
      throwsArgumentError,
    );
  });

  test('paying in USD gives change in pounds', () {
    final rate = ExchangeRate(120000000); // 1 USD = 120 ل.س (مثال)
    final received = rate.toLocal(1000); // 10 دولار
    expect(received, const Money.pounds(1200));
    final t = Tender.settle(due: const Money.pounds(700), received: received);
    expect(t.applied, const Money.pounds(700));
    expect(t.change, const Money.pounds(500));
  });

  test('expected drawer cash', () {
    expect(
      expectedLocalCash(
        openingFloat: const Money.pounds(1000),
        localCashIn: const Money.pounds(2000),
        changeGiven: const Money.pounds(800),
        refunds: const Money.pounds(100),
        payIn: const Money.pounds(50),
        payOut: const Money.pounds(150),
        drop: const Money.pounds(500),
      ),
      const Money.pounds(1500),
    );
  });
}
