import 'money.dart';

final class ModifierLine {
  const ModifierLine(this.priceDelta, {this.qty = 1});
  final Money priceDelta;
  final int qty;
}

final class OrderLine {
  const OrderLine({
    required this.unitPrice,
    this.qtyMilli = 1000,
    this.modifiers = const [],
  });
  final Money unitPrice;
  final int qtyMilli;
  final List<ModifierLine> modifiers;

  /// (سعر الوحدة + الإضافات) × الكمية.
  Money get total {
    var unit = unitPrice;
    for (final m in modifiers) {
      unit += Money(m.priceDelta.minor * m.qty);
    }
    return unit.timesMilli(qtyMilli);
  }
}

final class BillTotals {
  const BillTotals._(this.subtotal, this.discount, this.service, this.tax,
      this.rounding, this.total);

  final Money subtotal, discount, service, tax, rounding, total;

  /// الترتيب: خصم، ثم خدمة، ثم ضريبة على (الصافي + الخدمة)، ثم تقريب نقدي.
  factory BillTotals.calculate(
    Iterable<OrderLine> lines, {
    Money discount = Money.zero,
    int serviceBp = 0,
    int taxBp = 0,
    int roundingStep = 100,
  }) {
    final subtotal = lines.fold(Money.zero, (sum, l) => sum + l.total);
    if (discount.isNegative || discount > subtotal) {
      throw ArgumentError.value(discount, 'discount');
    }
    final net = subtotal - discount;
    final service = net.percent(serviceBp);
    final tax = (net + service).percent(taxBp);
    final exact = net + service + tax;
    final total = exact.roundToStep(roundingStep);
    return BillTotals._(
        subtotal, discount, service, tax, total - exact, total);
  }
}

/// نتيجة استلام دفعة: المطبق على الفاتورة والباقي للزبون بالليرة.
final class Tender {
  const Tender._(this.applied, this.change);
  final Money applied, change;

  factory Tender.settle({required Money due, required Money received}) {
    if (!(due > Money.zero) || !(received > Money.zero)) {
      throw ArgumentError('due and received must be positive');
    }
    return received > due
        ? Tender._(due, received - due)
        : Tender._(received, Money.zero);
  }
}
