import 'package:pos_domain/pos_domain.dart';

import 'normalize.dart';

final class ModifierGroup {
  const ModifierGroup(this.id, {this.maxSelect = 1});
  final String id;
  final int maxSelect;
}

final class Modifier {
  const Modifier(this.id, this.name, this.group,
      {this.price = Money.zero, this.aliases = const []});
  final String id;
  final String name;
  final ModifierGroup group;
  final Money price;
  final List<String> aliases;
}

final class Product {
  const Product(this.id, this.name, this.price,
      {this.aliases = const [],
      this.modifiers = const [],
      this.category = 'أخرى'});
  final String id;
  final String name;
  final Money price;
  final List<String> aliases;
  final List<Modifier> modifiers;
  final String category;
}

/// فهرس البحث. الاسم الكامل يعمل كاختصار أيضاً.
final class Catalog {
  Catalog(this.products) {
    for (final product in products) {
      for (final alias in {product.name, ...product.aliases}.map(normalize)) {
        final other = _products[alias];
        if (other != null && other != product) {
          throw ArgumentError(
              'alias "$alias" used by ${other.id} and ${product.id}');
        }
        _products[alias] = product;
      }
    }
  }

  final List<Product> products;
  final Map<String, Product> _products = {};

  Product? product(String normalizedAlias) => _products[normalizedAlias];

  /// الإضافة تُحل ضمن إضافات المنتج فقط، لذلك "دبل" يختلف سعره حسب الصنف.
  Modifier? modifierOf(Product product, String normalizedAlias) {
    for (final m in product.modifiers) {
      if ({m.name, ...m.aliases}.map(normalize).contains(normalizedAlias)) {
        return m;
      }
    }
    return null;
  }

  bool isModifierAlias(String normalizedAlias) =>
      products.any((p) => modifierOf(p, normalizedAlias) != null);

  /// اقتراحات أثناء الكتابة.
  List<Product> suggest(String query, {int limit = 5}) {
    final q = normalize(query);
    if (q.isEmpty) return const [];
    final found = <Product>{
      for (final e in _products.entries)
        if (e.key.startsWith(q)) e.value,
    };
    return found.take(limit).toList();
  }
}
