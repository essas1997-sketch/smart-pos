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

class FakeShifts implements ShiftRepository {
  @override
  UserRole? role;
  OpenShift? shift;

  @override
  bool get needsSetup => false;
  @override
  void setPins({required String manager, required String cashier}) {}
  @override
  bool signIn(UserRole as, String pin) {
    if (pin != '1111') return false;
    role = as;
    return true;
  }

  @override
  void signOut() => role = null;
  @override
  OpenShift? currentShift() => shift;
  @override
  void openShift(Money openingFloat) =>
      shift = OpenShift('s', DateTime(2026, 12, 23, 9), openingFloat);
  @override
  void addCashMovement(Money amount, String reason, {required bool isOut}) {}
  @override
  ZReport closeShift(Money counted) {
    shift = null;
    return ZReport(
      sequence: 3,
      openedAt: DateTime(2026, 12, 23, 9),
      closedAt: DateTime(2026, 12, 23, 17),
      openingFloat: Money.zero,
      orderCount: 1,
      cashSales: const Money.pounds(1800),
      shamCashSales: Money.zero,
      payIn: Money.zero,
      payOut: Money.zero,
      expected: const Money.pounds(1800),
      counted: counted,
    );
  }

  @override
  List<ZReport> reports() => const [];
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

      final shifts = FakeShifts();
      await tester.pumpWidget(PosApp(sales, shifts));
      await tester.pumpAndSettle();

      Future<void> press(Finder finder) async {
        await tester.ensureVisible(finder);
        await tester.pumpAndSettle();
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      await tester.enterText(
          find.widgetWithText(TextField, 'الرقم السري'), '١١١١');
      await press(find.text('دخول'));
      await tester.enterText(
          find.widgetWithText(TextField, 'المبلغ بالصندوق'), '0');
      await press(find.text('فتح الوردية'));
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

      // الكاشير يغلق دون أن يرى المتوقع.
      await press(find.byTooltip('الوردية'));
      await tester.enterText(
          find.widgetWithText(TextField, 'النقد الموجود بالصندوق'), '1800');
      await press(find.widgetWithText(FilledButton, 'إغلاق الوردية'));
      await press(find.text('إغلاق'));
      expect(find.textContaining('محفوظ للمدير'), findsOneWidget);
      expect(find.text('المتوقع بالصندوق'), findsNothing);
      await press(find.text('تم'));
      expect(find.text('فتح الوردية'), findsOneWidget);
    });
  }
}
