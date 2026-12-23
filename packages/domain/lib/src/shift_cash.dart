import 'money.dart';

/// النقد المتوقع بالليرة في الدرج عند الإغلاق.
///
/// [localCashIn]: ليرات استلمت من الزبائن (قبل رد الباقي).
/// [changeGiven]: الباقي المردود بالليرة، ويشمل باقي الدفع بالدولار.
/// العملات الأجنبية تُجرد منفصلة.
Money expectedLocalCash({
  required Money openingFloat,
  Money localCashIn = Money.zero,
  Money changeGiven = Money.zero,
  Money refunds = Money.zero,
  Money payIn = Money.zero,
  Money payOut = Money.zero,
  Money drop = Money.zero,
}) =>
    openingFloat + localCashIn - changeGiven - refunds + payIn - payOut - drop;
