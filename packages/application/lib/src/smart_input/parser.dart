import 'package:pos_domain/pos_domain.dart';

import 'catalog.dart';
import 'normalize.dart';

enum ParseErrorType {
  badQuantity,
  unknownProduct,
  unknownWord,
  modifierNotAllowed,
  duplicateModifier,
  tooManyInGroup,
}

final class ParseError {
  const ParseError(this.type, this.text);
  final ParseErrorType type;

  /// الجزء الذي سبب الخطأ (بعد التطبيع).
  final String text;
}

final class ParsedItem {
  const ParsedItem(this.product, this.quantity, this.modifiers);
  final Product product;
  final int quantity;
  final List<Modifier> modifiers;

  OrderLine get line => OrderLine(
        unitPrice: product.price,
        qtyMilli: quantity * 1000,
        modifiers: [for (final m in modifiers) ModifierLine(m.price)],
      );
}

final class ParseResult {
  const ParseResult(this.items, this.errors);
  final List<ParsedItem> items;
  final List<ParseError> errors;

  /// لا يضاف شيء للفاتورة تلقائياً ما لم يُفهم السطر كله.
  bool get isComplete => errors.isEmpty && items.isNotEmpty;
}

const maxQuantity = 200;

/// الصيغة: [كمية] منتج [إضافات...] ثم "+" أو "و" لصنف آخر.
ParseResult parseOrder(String input, Catalog catalog) {
  final items = <ParsedItem>[];
  final errors = <ParseError>[];
  var words = <String>[];

  void flush() {
    if (words.isEmpty) return;
    _parseSegment(words, catalog, items, errors);
    words = <String>[];
  }

  for (final word in normalize(input).split(' ')) {
    if (word == '+' || word == 'و') {
      flush();
    } else if (word.isNotEmpty) {
      words.add(word);
    }
  }
  flush();
  return ParseResult(items, errors);
}

final _number = RegExp(r'^\d+(\.\d+)?$');

void _parseSegment(List<String> segment, Catalog catalog,
    List<ParsedItem> items, List<ParseError> errors) {
  final words = [...segment];
  final text = segment.join(' ');
  void fail(ParseErrorType type, String at) =>
      errors.add(ParseError(type, at));

  // الكمية في أول المقطع أو آخره، وليس الاثنين.
  String? quantityText;
  if (_number.hasMatch(words.first)) {
    quantityText = words.removeAt(0);
  } else if (_number.hasMatch(words.last)) {
    quantityText = words.removeLast();
  }
  final quantity = quantityText == null ? 1 : int.tryParse(quantityText);
  if (quantity == null || quantity < 1 || quantity > maxQuantity) {
    return fail(ParseErrorType.badQuantity, text);
  }

  // أطول اختصار منتج من البداية: "ش ع ل" قبل "ش ع".
  Product? product;
  var used = 0;
  for (var n = words.length; n > 0 && product == null; n--) {
    product = catalog.product(words.take(n).join(' '));
    used = n;
  }
  if (product == null) return fail(ParseErrorType.unknownProduct, text);

  final modifiers = <Modifier>[];
  final perGroup = <String, int>{};
  var i = used;
  while (i < words.length) {
    Modifier? found;
    var end = words.length;
    for (; end > i; end--) {
      found = catalog.modifierOf(product, words.sublist(i, end).join(' '));
      if (found != null) break;
    }
    if (found == null) {
      final rest = words.sublist(i).join(' ');
      return fail(
          catalog.isModifierAlias(rest)
              ? ParseErrorType.modifierNotAllowed
              : ParseErrorType.unknownWord,
          rest);
    }
    if (modifiers.contains(found)) {
      return fail(ParseErrorType.duplicateModifier, found.name);
    }
    final count = perGroup.update(found.group.id, (c) => c + 1,
        ifAbsent: () => 1);
    if (count > found.group.maxSelect) {
      return fail(ParseErrorType.tooManyInGroup, found.name);
    }
    modifiers.add(found);
    i = end;
  }
  items.add(ParsedItem(product, quantity, modifiers));
}
