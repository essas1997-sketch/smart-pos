import 'package:pos_application/pos_application.dart';
import 'package:pos_data/pos_data.dart';
import 'package:pos_domain/pos_domain.dart';

import '../printing/printer_service.dart';

/// ما يحتاجه المدير: المنيو والإعدادات والطابعة.
class Admin {
  Admin(this.menu, this.settings, this.printer, {this.backups});
  final BackupService? backups;
  final MenuRepository menu;
  final SettingsRepository settings;
  final PrinterService printer;
}

/// يبني فهرس البحث. يرمي ArgumentError إذا تكرر اختصار.
Catalog catalogFrom(List<MenuItem> items) {
  final groups = <String, ModifierGroup>{};
  return Catalog([
    for (final i in items)
      Product(
        i.id,
        i.name,
        i.price,
        category: i.category,
        aliases: i.aliases,
        modifiers: [
          for (final m in i.modifiers)
            Modifier(
              m.id,
              m.name,
              groups.putIfAbsent('${m.groupId}/${m.maxSelect}',
                  () => ModifierGroup(m.groupId, maxSelect: m.maxSelect)),
              price: m.price,
              aliases: m.aliases,
            ),
        ],
      ),
  ]);
}

List<MenuItem> menuFrom(Catalog catalog) => [
      for (final p in catalog.products)
        MenuItem(
          p.id,
          p.name,
          p.price,
          category: p.category,
          aliases: p.aliases,
          modifiers: [
            for (final m in p.modifiers)
              MenuModifier(m.id, m.name, m.price,
                  groupId: m.group.id,
                  maxSelect: m.group.maxSelect,
                  aliases: m.aliases),
          ],
        ),
    ];
