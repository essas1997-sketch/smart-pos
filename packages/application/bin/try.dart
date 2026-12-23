import 'dart:convert';
import 'dart:io';

import 'package:pos_application/pos_application.dart';

/// للتجربة: dart run bin/try.dart ثم اكتب طلباً مثل "2 ش ع دبل".
void main() {
  final menu = demoCatalog();
  while (true) {
    stdout.write('> ');
    final input = stdin.readLineSync(encoding: utf8);
    if (input == null || input.trim().isEmpty) break;
    final result = parseOrder(input, menu);
    for (final item in result.items) {
      final extras = item.modifiers.map((m) => m.name).join('، ');
      stdout.writeln('${item.quantity} × ${item.product.name} [$extras] '
          '= ${item.line.total.minor / 100}');
    }
    for (final error in result.errors) {
      stdout.writeln('خطأ ${error.type.name}: ${error.text}');
    }
  }
}
