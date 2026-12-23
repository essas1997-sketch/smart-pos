import 'package:pos_domain/pos_domain.dart';

/// 1800 ليرة تعرض "1,800"، وتظهر القروش فقط عند وجودها.
String formatMoney(Money money) {
  final abs = money.minor.abs();
  final pounds = (abs ~/ 100).toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');
  final rest = abs % 100;
  final fraction = rest == 0 ? '' : '.${rest.toString().padLeft(2, '0')}';
  return '${money.isNegative ? '-' : ''}$pounds$fraction';
}
