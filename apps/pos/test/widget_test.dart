import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pos_app/app.dart';
import 'package:pos_app/features/sales/format.dart';
import 'package:pos_app/features/sales/sales_controller.dart';
import 'package:pos_application/pos_application.dart';
import 'package:pos_domain/pos_domain.dart';

class FakeRepository implements OrderRepository {
  final saved = <List<NewOrderItem>>[];
  final payments = <PaymentInput?>[];
  bool fail = false;

  @override
  SavedOrder save(List<NewOrderItem> items, {PaymentInput? payment}) {
    if (fail) throw StateError('disk');
    saved.add(items);
    payments.add(payment);
    return SavedOrder('id', saved.length + 6);
  }
}

void main() {
  late FakeRepository repo;
  late SalesController sales;

  setUp(() {
    repo = FakeRepository();
    sales = SalesController(demoCatalog(), repo);
  });

  test('money format', () {
    expect(formatMoney(const Money.pounds(1800)), '1,800');
    expect(formatMoney(const Money(-105)), '-1.05');
  });

  test('same lines merge, bad text adds nothing', () {
    expect(sales.addText('ش ع'), isNull);
    expect(sales.addText('2 ش ع'), isNull);
    expect(sales.lines.single.quantity, 3);
    expect(sales.addText('ك + بيتزا'), isNotNull);
    expect(sales.lines.length, 1);
  });

  test('a failed save keeps the cart', () {
    sales.addText('ش');
    repo.fail = true;
    expect(
      () => sales.pay(
          const PaymentInput(PayMethod.cash, received: Money.pounds(300))),
      throwsStateError,
    );
    expect(sales.lines.length, 1);
  });

  for (final size in const [Size(1280, 800), Size(360, 740)]) {
    testWidgets('type, send, get a queue number at ${size.width}',
        (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(PosApp(sales));
      expect(find.textContaining('الفاتورة فاضية'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '2 ش ع دبل');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(find.text('1,800 ل.س'), findsOneWidget);

      expect(find.byTooltip('الإضافات'), findsOneWidget);

      await tester.tap(find.text('الدفع'));
      await tester.pumpAndSettle();
      await tester.enterText(
          find.widgetWithText(TextField, 'المبلغ المستلم'), '٢٠٠٠');
      await tester.pumpAndSettle();
      expect(find.text('الباقي: 200 ل.س'), findsOneWidget);
      await tester.tap(find.text('تأكيد الدفع'));
      await tester.pumpAndSettle();
      expect(find.text('دور رقم 7'), findsOneWidget);
      expect(repo.payments.single!.received, const Money.pounds(2000));
      await tester.tap(find.text('طلب جديد'));
      await tester.pumpAndSettle();
      expect(find.text('آخر دور: 7'), findsOneWidget);
      expect(repo.saved.single.single.quantity, 2);

      final drinks = find.widgetWithText(ChoiceChip, 'مشروبات');
      await tester.ensureVisible(drinks);
      await tester.pumpAndSettle();
      await tester.tap(drinks);
      await tester.tap(find.byTooltip('الوضع الليلي'));
      await tester.pumpAndSettle();
      expect(find.text('كولا'), findsOneWidget);
      expect(find.text('بطاطا'), findsNothing);
    });
  }
}
