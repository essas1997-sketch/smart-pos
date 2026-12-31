import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pos_application/pos_application.dart';
import 'package:pos_data/pos_data.dart';
import 'package:sqlite3/sqlite3.dart';

import 'app.dart';
import 'features/admin/admin.dart';
import 'features/printing/printer_service.dart';
import 'features/sales/sales_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    final dir = await getApplicationSupportDirectory();
    BackupService.applyPendingRestore(dir);
    final db = AppDatabase.open(
      sqlite3.open('${dir.path}${Platform.pathSeparator}smart_pos.db'),
      schemaSql: await rootBundle.loadString('assets/db/schema.sql'),
      constraintsSql: await rootBundle.loadString('assets/db/constraints.sql'),
    );
    final catalog = demoCatalog();
    final shifts = SqliteShiftRepository(db);
    final repository =
        SqliteOrderRepository(db, currentUser: () => shifts.currentUserId)
          ..seedDemo([
        for (final p in catalog.products)
          SeedProduct(p.id, p.name, p.price, [
            for (final m in p.modifiers)
              SeedModifier(
                  m.id, m.name, m.price, m.group.id, m.group.maxSelect),
          ]),
      ]);
    final menu = SqliteMenuRepository(db)..initMenu(menuFrom(catalog));
    final backups = BackupService(db, dir);
    try {
      backups.backup();
    } catch (error) {
      // لا يمنع البيع؛ المدير يرى الخطأ عند النسخ اليدوي.
      debugPrint('backup failed: $error');
    }
    final admin =
        Admin(menu, menu, PrinterService(menu), backups: backups);
    runApp(PosApp(
      SalesController(catalogFrom(menu.load()), repository),
      shifts,
      admin: admin,
    ));
  } catch (error) {
    runApp(MaterialApp(
      home: Scaffold(
        body: Center(child: SelectableText('تعذر فتح قاعدة البيانات\n$error')),
      ),
    ));
  }
}
