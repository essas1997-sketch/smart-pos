import 'money.dart';

enum UserRole { manager, cashier }

final class OpenShift {
  const OpenShift(this.id, this.openedAt, this.openingFloat);
  final String id;
  final DateTime openedAt;
  final Money openingFloat;
}

/// لقطة الإغلاق. تحفظ مرة واحدة ولا تعدل.
final class ZReport {
  const ZReport({
    required this.sequence,
    required this.openedAt,
    required this.closedAt,
    required this.openingFloat,
    required this.orderCount,
    required this.cashSales,
    required this.shamCashSales,
    required this.payIn,
    required this.payOut,
    required this.expected,
    required this.counted,
  });

  final int sequence, orderCount;
  final DateTime openedAt, closedAt;
  final Money openingFloat, cashSales, shamCashSales, payIn, payOut;
  final Money expected, counted;

  Money get totalSales => cashSales + shamCashSales;

  /// موجب: زيادة في الصندوق. سالب: نقص.
  Money get difference => counted - expected;

  Map<String, int> toMap() => {
        'sequence': sequence,
        'openedAt': openedAt.millisecondsSinceEpoch,
        'closedAt': closedAt.millisecondsSinceEpoch,
        'openingFloat': openingFloat.minor,
        'orderCount': orderCount,
        'cashSales': cashSales.minor,
        'shamCashSales': shamCashSales.minor,
        'payIn': payIn.minor,
        'payOut': payOut.minor,
        'expected': expected.minor,
        'counted': counted.minor,
      };

  factory ZReport.fromMap(Map<String, dynamic> m) {
    Money money(String key) => Money(m[key] as int);
    DateTime time(String key) =>
        DateTime.fromMillisecondsSinceEpoch(m[key] as int);
    return ZReport(
      sequence: m['sequence'] as int,
      openedAt: time('openedAt'),
      closedAt: time('closedAt'),
      openingFloat: money('openingFloat'),
      orderCount: m['orderCount'] as int,
      cashSales: money('cashSales'),
      shamCashSales: money('shamCashSales'),
      payIn: money('payIn'),
      payOut: money('payOut'),
      expected: money('expected'),
      counted: money('counted'),
    );
  }
}

abstract interface class ShiftRepository {
  /// لم تحدد الأرقام السرية بعد.
  bool get needsSetup;
  void setPins({required String manager, required String cashier});
  bool signIn(UserRole role, String pin);
  void signOut();
  UserRole? get role;

  OpenShift? currentShift();
  void openShift(Money openingFloat);

  /// للمدير فقط.
  void addCashMovement(Money amount, String reason, {required bool isOut});
  ZReport closeShift(Money counted);

  /// للمدير فقط. الأحدث أولاً.
  List<ZReport> reports();
}
