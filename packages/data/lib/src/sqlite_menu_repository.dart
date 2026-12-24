import 'dart:convert';

import 'package:pos_domain/pos_domain.dart';

import 'app_database.dart';

const _branch = 'demo-branch';

/// المنيو وإعدادات المحل. يتطلب وجود سطر الفرع (seedDemo).
final class SqliteMenuRepository implements MenuRepository, SettingsRepository {
  SqliteMenuRepository(this.db, {DateTime Function()? clock})
      : clock = clock ?? DateTime.now;

  final AppDatabase db;
  final DateTime Function() clock;

  Map<String, dynamic> get _json => jsonDecode(db.raw.select(
        'SELECT "settingsJson" FROM "Branch" WHERE "id" = ?',
        [_branch],
      ).first.values.first as String) as Map<String, dynamic>;

  void _writeJson(Map<String, dynamic> json) => db.raw.execute(
      'UPDATE "Branch" SET "settingsJson" = ? WHERE "id" = ?',
      [jsonEncode(json), _branch]);

  /// ينقل المنيو التجريبي إلى القاعدة مرة واحدة فقط.
  void initMenu(List<MenuItem> demo) {
    if (_json['menuReady'] == true) return;
    for (final item in demo) {
      save(item);
    }
    _writeJson({..._json, 'menuReady': true});
  }

  List<String> _aliases(String column, String id) => [
        for (final row in db.raw.select(
            'SELECT "alias" FROM "SearchAlias" WHERE "$column" = ? '
            'ORDER BY rowid',
            [id]))
          row['alias'] as String,
      ];

  @override
  List<MenuItem> load() => [
        for (final p in db.raw.select(
            'SELECT p."id", p."name", p."basePrice", c."name" AS "category" '
            'FROM "Product" p JOIN "Category" c ON c."id" = p."categoryId" '
            'WHERE p."deletedAt" IS NULL ORDER BY p.rowid'))
          MenuItem(
            p['id'] as String,
            p['name'] as String,
            Money(p['basePrice'] as int),
            category: p['category'] as String,
            aliases: _aliases('productId', p['id'] as String),
            modifiers: _modifiers(p['id'] as String),
          ),
      ];

  List<MenuModifier> _modifiers(String productId) => [
        for (final m in db.raw.select(
            'SELECT m."id", m."name", m."priceDelta", g."id" AS "groupId", '
            'g."maxSelect" FROM "Modifier" m '
            'JOIN "ModifierGroup" g ON g."id" = m."groupId" '
            'JOIN "ProductModifierGroup" l ON l."groupId" = g."id" '
            'WHERE l."productId" = ? AND m."deletedAt" IS NULL '
            'ORDER BY m.rowid',
            [productId]))
          MenuModifier(
            _short(productId, m['id'] as String),
            m['name'] as String,
            Money(m['priceDelta'] as int),
            groupId: _short(productId, m['groupId'] as String),
            maxSelect: m['maxSelect'] as int,
            aliases: _aliases('modifierId', m['id'] as String),
          ),
      ];

  /// في القاعدة المعرف "المنتج:الإضافة".
  String _short(String productId, String id) =>
      id.substring(productId.length + 1);

  @override
  void save(MenuItem item) => db.transaction(() {
        final now = clock().millisecondsSinceEpoch;
        final found = db.raw.select(
            'SELECT "id" FROM "Category" WHERE "branchId" = ? AND "name" = ?',
            [_branch, item.category]);
        final category =
            found.isEmpty ? uuidV7() : found.first.values.first as String;
        if (found.isEmpty) {
          db.raw.execute(
              'INSERT INTO "Category" ("id","branchId","name") VALUES (?,?,?)',
              [category, _branch, item.category]);
        }
        db.raw.execute(
          'INSERT INTO "Product" ("id","categoryId","name","basePrice",'
          '"updatedAt") VALUES (?,?,?,?,?) '
          'ON CONFLICT("id") DO UPDATE SET "categoryId" = excluded."categoryId",'
          ' "name" = excluded."name", "basePrice" = excluded."basePrice",'
          ' "updatedAt" = excluded."updatedAt", "deletedAt" = NULL',
          [item.id, category, item.name, item.price.minor, now],
        );

        void alias(String column, String target, List<String> values) {
          db.raw.execute(
              'DELETE FROM "SearchAlias" WHERE "$column" = ?', [target]);
          for (final value in values) {
            db.raw.execute(
                'INSERT INTO "SearchAlias" ("id","alias","$column") '
                'VALUES (?,?,?)',
                [uuidV7(), value, target]);
          }
        }

        alias('productId', item.id, item.aliases);
        // المحذوفة تبقى في القاعدة لأن طلبات قديمة تشير إليها.
        db.raw.execute(
          'UPDATE "Modifier" SET "deletedAt" = ? WHERE "groupId" IN '
          '(SELECT "groupId" FROM "ProductModifierGroup" WHERE "productId" = ?)',
          [now, item.id],
        );
        for (final m in item.modifiers) {
          final group = '${item.id}:${m.groupId}';
          final id = '${item.id}:${m.id}';
          db.raw.execute(
            'INSERT OR IGNORE INTO "ModifierGroup" '
            '("id","branchId","name","maxSelect") VALUES (?,?,?,?)',
            [group, _branch, m.groupId, m.maxSelect],
          );
          db.raw.execute(
            'INSERT OR IGNORE INTO "ProductModifierGroup" '
            '("productId","groupId") VALUES (?,?)',
            [item.id, group],
          );
          db.raw.execute(
            'INSERT INTO "Modifier" ("id","groupId","name","priceDelta") '
            'VALUES (?,?,?,?) ON CONFLICT("id") DO UPDATE SET '
            '"name" = excluded."name", "priceDelta" = excluded."priceDelta", '
            '"deletedAt" = NULL',
            [id, group, m.name, m.price.minor],
          );
          alias('modifierId', id, m.aliases);
        }
      });

  @override
  void delete(String id) => db.raw.execute(
      'UPDATE "Product" SET "deletedAt" = ? WHERE "id" = ?',
      [clock().millisecondsSinceEpoch, id]);

  @override
  PrintSettings loadSettings() {
    final name = db.raw.select(
        'SELECT "name" FROM "Branch" WHERE "id" = ?',
        [_branch]).first.values.first as String;
    final p = (_json['printer'] as Map<String, dynamic>?) ?? const {};
    return PrintSettings(
      restaurantName: name,
      mode: PrinterMode.values.asNameMap()[p['mode']] ?? PrinterMode.none,
      host: p['host'] as String? ?? '',
      port: p['port'] as int? ?? 9100,
      printerName: p['printerName'] as String? ?? '',
      paperMm: p['paperMm'] as int? ?? 80,
    );
  }

  @override
  void saveSettings(PrintSettings s) => db.transaction(() {
        db.raw.execute('UPDATE "Branch" SET "name" = ? WHERE "id" = ?',
            [s.restaurantName, _branch]);
        _writeJson({
          ..._json,
          'printer': {
            'mode': s.mode.name,
            'host': s.host,
            'port': s.port,
            'printerName': s.printerName,
            'paperMm': s.paperMm,
          },
        });
      });
}
