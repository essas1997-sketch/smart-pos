import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pos_app/features/admin/admin.dart';
import 'package:pos_app/features/admin/menu_screen.dart';
import 'package:pos_app/features/printing/slips.dart';
import 'package:pos_app/features/sales/sales_controller.dart';
import 'package:pos_application/pos_application.dart';
import 'package:pos_domain/pos_domain.dart';

class FakeMenu implements MenuRepository {
  final items = <MenuItem>[...menuFrom(demoCatalog())];

  @override
  List<MenuItem> load() => [...items];
  @override
  void save(MenuItem item) {
    final at = items.indexWhere((i) => i.id == item.id);
    at < 0 ? items.add(item) : items[at] = item;
  }

  @override
  void delete(String id) => items.removeWhere((i) => i.id == id);
}

void main() {
  test('menu round trip keeps modifier limits', () {
    final catalog = catalogFrom(menuFrom(demoCatalog()));
    expect(parseOrder('ش ع ب ث ز ث', catalog).isComplete, isFalse);
    expect(parseOrder('2 ش ع دبل', catalog).isComplete, isTrue);
  });

  testWidgets('owner adds an item and a used shortcut is refused',
      (tester) async {
    final menu = FakeMenu();
    await tester.pumpWidget(MaterialApp(home: MenuScreen(menu)));
    await tester.tap(find.text('صنف جديد'));
    await tester.pumpAndSettle();

    Future<void> fill(String label, String text) =>
        tester.enterText(find.widgetWithText(TextField, label), text);
    Future<void> save() async {
      final button = find.widgetWithText(FilledButton, 'حفظ');
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      await tester.tap(button);
      await tester.pumpAndSettle();
    }

    await fill('اسم الصنف', 'فلافل');
    await fill('السعر (ل.س)', '١٠٠');
    await fill('اختصارات الكاشير (افصل بفاصلة)', 'ك');
    await save();
    expect(find.text('الاسم أو الاختصار مستخدم لصنف آخر'), findsOneWidget);

    await fill('اختصارات الكاشير (افصل بفاصلة)', 'ف');
    await save();
    final added = menu.items.last;
    expect(added.name, 'فلافل');
    expect(added.price, const Money.pounds(100));
    expect(parseOrder('3 ف', catalogFrom(menu.load())).isComplete, isTrue);
  });

  testWidgets('two slips render at printer width', (tester) async {
    final product = demoCatalog().products.first;
    final receipt = Receipt(
      5,
      [CartLine(product, 2, [])],
      const Money.pounds(600),
      const PaymentInput(PayMethod.cash, received: Money.pounds(1000)),
    );
    final now = DateTime(2026, 12, 24, 12);
    expect(kitchenSlip(receipt, now).any((r) => r.trailing != null), isFalse);
    await tester.runAsync(() async {
      for (final rows in [
        kitchenSlip(receipt, now),
        customerSlip(receipt, 'مطعم', now),
      ]) {
        final image = await renderSlip(rows, 384);
        expect(image.width, 384);
        expect(image.height, greaterThan(100));
        image.dispose();
      }
    });
  });
}
