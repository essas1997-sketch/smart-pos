import 'package:flutter/foundation.dart';
import 'package:pos_application/pos_application.dart';
import 'package:pos_domain/pos_domain.dart';

class CartLine {
  CartLine(this.product, this.quantity, this.modifiers);
  final Product product;
  int quantity;
  List<Modifier> modifiers;

  Money get total =>
      ParsedItem(product, quantity, modifiers).line.total;

  bool sameAs(Product p, List<Modifier> m) =>
      product.id == p.id &&
      setEquals(modifiers.map((e) => e.id).toSet(), m.map((e) => e.id).toSet());
}

class Receipt {
  const Receipt(this.queueNumber, this.lines, this.total, this.payment);
  final int queueNumber;
  final List<CartLine> lines;
  final Money total;
  final PaymentInput payment;

  Money get change => payment.received - total;
}

class SalesController extends ChangeNotifier {
  SalesController(this.catalog, this.repository);

  Catalog catalog;
  final OrderRepository repository;
  final List<CartLine> lines = [];

  /// بعد تعديل المنيو تفرغ الفاتورة كي لا تبقى أسعار قديمة.
  void useCatalog(Catalog next) {
    catalog = next;
    lines.clear();
    notifyListeners();
  }

  Money get total => lines.fold(Money.zero, (sum, l) => sum + l.total);

  void add(Product product,
      {int quantity = 1, List<Modifier> modifiers = const []}) {
    for (final line in lines) {
      if (line.sameAs(product, modifiers)) {
        line.quantity += quantity;
        notifyListeners();
        return;
      }
    }
    lines.add(CartLine(product, quantity, [...modifiers]));
    notifyListeners();
  }

  /// يضيف السطر كله أو لا يضيف شيئاً. يعيد رسالة الخطأ إن وجدت.
  String? addText(String input) {
    final result = parseOrder(input, catalog);
    if (!result.isComplete) {
      if (result.errors.isEmpty) return null;
      return result.errors.map(describe).join('\n');
    }
    for (final item in result.items) {
      add(item.product, quantity: item.quantity, modifiers: item.modifiers);
    }
    return null;
  }

  void changeQuantity(CartLine line, int delta) {
    line.quantity += delta;
    if (line.quantity < 1) lines.remove(line);
    notifyListeners();
  }

  /// يبدل إضافة على السطر مع احترام حد المجموعة.
  void toggle(CartLine line, Modifier modifier) {
    final next = [...line.modifiers];
    if (next.any((m) => m.id == modifier.id)) {
      next.removeWhere((m) => m.id == modifier.id);
    } else {
      final sameGroup =
          next.where((m) => m.group.id == modifier.group.id).toList();
      if (sameGroup.length >= modifier.group.maxSelect) {
        if (modifier.group.maxSelect != 1) return;
        next.remove(sameGroup.single);
      }
      next.add(modifier);
    }
    line.modifiers = next;
    notifyListeners();
  }

  /// يحفظ الطلب مع دفعته ويعيد الوصل. عند الفشل تبقى الفاتورة كما هي.
  Receipt pay(PaymentInput payment) {
    final due = total;
    final saved = repository.save([
      for (final l in lines)
        NewOrderItem(
          productId: l.product.id,
          name: l.product.name,
          unitPrice: l.product.price,
          quantity: l.quantity,
          modifiers: [
            for (final m in l.modifiers) NewModifier(m.id, m.name, m.price),
          ],
        ),
    ], payment: payment);
    final receipt = Receipt(saved.queueNumber, [...lines], due, payment);
    lines.clear();
    notifyListeners();
    return receipt;
  }

  static String describe(ParseError error) {
    final what = switch (error.type) {
      ParseErrorType.badQuantity => 'كمية غير صالحة',
      ParseErrorType.unknownProduct => 'صنف غير معروف',
      ParseErrorType.unknownWord => 'كلمة غير مفهومة',
      ParseErrorType.modifierNotAllowed => 'إضافة لا تصلح لهذا الصنف',
      ParseErrorType.duplicateModifier => 'إضافة مكررة',
      ParseErrorType.tooManyInGroup => 'إضافتان متعارضتان',
    };
    return '$what: ${error.text}';
  }
}
