import 'dart:io';

import 'package:pos_data/pos_data.dart';
import 'package:pos_domain/pos_domain.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:test/test.dart';

void main() {
  late AppDatabase db;
  late SqliteMenuRepository menu;

  const demo = MenuItem('a', 'عربي', Money.pounds(600),
      category: 'شاورما',
      aliases: ['ش ع'],
      modifiers: [
        MenuModifier('double', 'دبل', Money.pounds(300), groupId: 'size'),
      ]);

  setUp(() {
    db = AppDatabase.open(
      sqlite3.openInMemory(),
      schemaSql: File('../../db/schema.sql').readAsStringSync(),
      constraintsSql: File('../../db/constraints.sql').readAsStringSync(),
    );
    SqliteOrderRepository(db).seedDemo(const [
      SeedProduct('a', 'عربي', Money.pounds(600), [
        SeedModifier('double', 'دبل', Money.pounds(300), 'size', 1),
      ]),
    ]);
    menu = SqliteMenuRepository(db)..initMenu([demo]);
  });
  tearDown(() => db.close());

  test('imports category and aliases once', () {
    final item = menu.load().single;
    expect(item.category, 'شاورما');
    expect(item.aliases, ['ش ع']);
    expect(item.modifiers.single.id, 'double');
    menu.delete('a');
    menu.initMenu([demo]);
    expect(menu.load(), isEmpty);
  });

  test('adds, edits and removes', () {
    menu.save(const MenuItem('b', 'فلافل', Money.pounds(100),
        category: 'سندويش', aliases: ['ف']));
    menu.save(const MenuItem('a', 'عربي كبير', Money.pounds(700),
        category: 'شاورما'));
    final items = menu.load();
    expect(items.map((i) => i.name), ['عربي كبير', 'فلافل']);
    expect(items.first.modifiers, isEmpty);
    expect(items.first.aliases, isEmpty);
    expect(items.last.aliases, ['ف']);
  });

  test('new items can be sold', () {
    menu.save(const MenuItem('b', 'فلافل', Money.pounds(100),
        category: 'سندويش',
        modifiers: [
          MenuModifier('m1', 'حر', Money.zero, groupId: 'm1'),
        ]));
    final saved = SqliteOrderRepository(db).save(const [
      NewOrderItem(
          productId: 'b',
          name: 'فلافل',
          unitPrice: Money.pounds(100),
          quantity: 1,
          modifiers: [NewModifier('m1', 'حر', Money.zero)]),
    ]);
    expect(saved.queueNumber, 1);
  });

  test('printer settings and restaurant name persist', () {
    menu.saveSettings(const PrintSettings(
        restaurantName: 'شاورما الشام',
        mode: PrinterMode.network,
        host: '192.168.1.50',
        paperMm: 58));
    final s = SqliteMenuRepository(db).loadSettings();
    expect(s.restaurantName, 'شاورما الشام');
    expect(s.mode, PrinterMode.network);
    expect(s.widthDots, 384);
    menu.initMenu([demo]); // لا تمسح الإعدادات علامة المنيو
    expect(menu.load().length, 1);
  });
}
