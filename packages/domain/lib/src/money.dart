/// قسمة صحيحة بتقريب النصف بعيداً عن الصفر. المقام موجب.
int divRound(int numerator, int denominator) {
  if (denominator <= 0) {
    throw ArgumentError.value(denominator, 'denominator', 'must be positive');
  }
  final q = (numerator.abs() * 2 + denominator) ~/ (denominator * 2);
  return numerator < 0 ? -q : q;
}

/// مبلغ بالوحدة الصغرى. 1 ليرة سورية جديدة = 100.
final class Money implements Comparable<Money> {
  const Money(this.minor);
  const Money.pounds(int pounds) : minor = pounds * 100;
  static const zero = Money(0);

  final int minor;

  Money operator +(Money other) => Money(minor + other.minor);
  Money operator -(Money other) => Money(minor - other.minor);
  Money operator -() => Money(-minor);
  bool operator <(Money other) => minor < other.minor;
  bool operator >(Money other) => minor > other.minor;
  bool get isNegative => minor < 0;

  /// الكمية بالألف: 1500 = قطعة ونصف.
  Money timesMilli(int qtyMilli) => Money(divRound(minor * qtyMilli, 1000));

  /// النسبة بـ basis points: 1000 = 10%.
  Money percent(int basisPoints) =>
      Money(divRound(minor * basisPoints, 10000));

  /// تقريب نقدي لأقرب خطوة (مثلاً 100 = ليرة كاملة).
  Money roundToStep(int step) => Money(divRound(minor, step) * step);

  /// يقسم المبلغ حسب الأوزان دون ضياع أي وحدة (طريقة أكبر باقٍ).
  List<Money> allocate(List<int> weights) {
    if (weights.isEmpty || weights.any((w) => w < 0)) {
      throw ArgumentError.value(weights, 'weights');
    }
    final sum = weights.fold(0, (a, b) => a + b);
    if (sum == 0) throw ArgumentError.value(weights, 'weights', 'sum is 0');

    final abs = minor.abs();
    final shares = [for (final w in weights) abs * w ~/ sum];
    final order = List.generate(weights.length, (i) => i)
      ..sort((a, b) {
        final byRemainder =
            (abs * weights[b] % sum).compareTo(abs * weights[a] % sum);
        return byRemainder != 0 ? byRemainder : a.compareTo(b);
      });
    var left = abs - shares.fold(0, (a, b) => a + b);
    for (var i = 0; left > 0; i++, left--) {
      shares[order[i]]++;
    }
    return [for (final s in shares) Money(minor < 0 ? -s : s)];
  }

  List<Money> splitEvenly(int parts) => allocate(List.filled(parts, 1));

  @override
  int compareTo(Money other) => minor.compareTo(other.minor);
  @override
  bool operator ==(Object other) => other is Money && other.minor == minor;
  @override
  int get hashCode => minor.hashCode;
  @override
  String toString() => 'Money($minor)';
}

/// سعر وحدة واحدة من العملة الأجنبية بالليرة × 1,000,000.
final class ExchangeRate {
  ExchangeRate(this.micros) {
    if (micros <= 0) throw ArgumentError.value(micros, 'micros');
  }
  final int micros;

  /// [foreignMinor] بالسنت (أو الوحدة الصغرى للعملة الأجنبية).
  Money toLocal(int foreignMinor) =>
      Money(divRound(foreignMinor * micros, 1000000));
}
