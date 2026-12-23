import 'dart:math';

import 'money.dart';

final class NewModifier {
  const NewModifier(this.id, this.name, this.price);
  final String id;
  final String name;
  final Money price;
}

final class NewOrderItem {
  const NewOrderItem({
    required this.productId,
    required this.name,
    required this.unitPrice,
    required this.quantity,
    this.modifiers = const [],
  });
  final String productId;
  final String name;
  final Money unitPrice;
  final int quantity;
  final List<NewModifier> modifiers;
}

enum PayMethod { cash, shamCash }

final class PaymentInput {
  const PaymentInput(this.method, {required this.received, this.reference});
  final PayMethod method;
  final Money received;
  final String? reference;
}

final class SavedOrder {
  const SavedOrder(this.id, this.queueNumber);
  final String id;
  final int queueNumber;
}

abstract interface class OrderRepository {
  /// مع [payment] تحفظ الفاتورة والدفعة في المعاملة نفسها.
  SavedOrder save(List<NewOrderItem> items, {PaymentInput? payment});
}

/// يوم العمل لا ينتهي عند منتصف الليل: ما قبل [cutoffHour] يتبع اليوم السابق.
String businessDate(DateTime local, {int cutoffHour = 4}) {
  final day = DateTime.utc(local.year, local.month,
      local.hour < cutoffHour ? local.day - 1 : local.day);
  String two(int n) => n.toString().padLeft(2, '0');
  return '${day.year}-${two(day.month)}-${two(day.day)}';
}

final _random = Random.secure();

/// UUIDv7: مرتب زمنياً ولا يتعارض بين الأجهزة.
String uuidV7() {
  final ms = DateTime.now().millisecondsSinceEpoch;
  final bytes = List<int>.generate(16, (_) => _random.nextInt(256));
  for (var i = 0; i < 6; i++) {
    bytes[i] = (ms >> (8 * (5 - i))) & 0xff;
  }
  bytes[6] = 0x70 | (bytes[6] & 0x0f);
  bytes[8] = 0x80 | (bytes[8] & 0x3f);
  final h = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-'
      '${h.substring(16, 20)}-${h.substring(20)}';
}
