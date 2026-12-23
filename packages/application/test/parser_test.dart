import 'package:pos_application/pos_application.dart';
import 'package:pos_domain/pos_domain.dart';
import 'package:test/test.dart';

void main() {
  final menu = demoCatalog();

  ParsedItem single(String input) {
    final r = parseOrder(input, menu);
    expect(r.isComplete, isTrue, reason: input);
    return r.items.single;
  }

  ParseErrorType errorOf(String input) {
    final r = parseOrder(input, menu);
    expect(r.items, isEmpty, reason: input);
    return r.errors.single.type;
  }

  test('2 ش ع دبل', () {
    final item = single('2 ش ع دبل');
    expect(item.product.id, 'arabi-chicken');
    expect(item.quantity, 2);
    expect(item.line.total, const Money.pounds(1800));
  });

  test('Arabic digits, stuck digits and trailing quantity', () {
    for (final input in ['٢ ش ع دبل', '2ش ع دبل', 'ش ع دبل 2']) {
      expect(single(input).line.total, const Money.pounds(1800));
    }
  });

  test('longest product alias wins', () {
    expect(single('ش ع ل').product.id, 'arabi-meat');
    expect(single('ش').product.id, 'sandwich-chicken');
  });

  test('spelling variants', () {
    expect(single('سندويشه دجاج').product.id, 'sandwich-chicken');
    expect(single('شَاورما عربى').product.id, 'arabi-chicken');
  });

  test('double costs differently per product', () {
    expect(single('ش دبل').line.total, const Money.pounds(450));
    expect(single('ش ع ل دبل').line.total, const Money.pounds(1200));
  });

  test('several modifiers', () {
    final item = single('ش ع دبل ب ث جبنة');
    expect(item.modifiers.map((m) => m.name), ['دبل', 'بدون ثوم', 'جبنة']);
    expect(item.line.total, const Money.pounds(975));
  });

  test('several items', () {
    final r = parseOrder('2 ش ع دبل + 3 ك و بط', menu);
    expect(r.isComplete, isTrue);
    expect(r.items.map((i) => i.quantity), [2, 3, 1]);
    final totals = BillTotals.calculate([for (final i in r.items) i.line]);
    expect(totals.total, const Money.pounds(2240));
  });

  test('never guesses', () {
    expect(errorOf('بيتزا'), ParseErrorType.unknownProduct);
    expect(errorOf('ش ع حار'), ParseErrorType.unknownWord);
    expect(errorOf('كولا دبل'), ParseErrorType.modifierNotAllowed);
    expect(errorOf('ش دبل دبل'), ParseErrorType.duplicateModifier);
    expect(errorOf('ش ب ث ز ث'), ParseErrorType.tooManyInGroup);
    expect(errorOf('0 ش'), ParseErrorType.badQuantity);
    expect(errorOf('1.5 ش'), ParseErrorType.badQuantity);
    expect(errorOf('5000 ش'), ParseErrorType.badQuantity);
  });

  test('a bad segment marks the whole line incomplete', () {
    final r = parseOrder('ك + بيتزا', menu);
    expect(r.items.length, 1);
    expect(r.isComplete, isFalse);
  });

  test('suggestions while typing', () {
    expect(menu.suggest('ش ع').map((p) => p.id),
        containsAll(['arabi-chicken', 'arabi-meat']));
    expect(menu.suggest(''), isEmpty);
  });
}
