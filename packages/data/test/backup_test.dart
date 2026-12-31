import 'dart:io';

import 'package:pos_data/pos_data.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:test/test.dart';

void main() {
  late Directory dir;
  String path(String name) => '${dir.path}${Platform.pathSeparator}$name';

  AppDatabase open() => AppDatabase.open(
        sqlite3.open(path('smart_pos.db')),
        schemaSql: File('../../db/schema.sql').readAsStringSync(),
        constraintsSql: File('../../db/constraints.sql').readAsStringSync(),
      );

  setUp(() => dir = Directory.systemTemp.createTempSync('pos_backup'));
  tearDown(() => dir.deleteSync(recursive: true));

  test('backup, change, restore on next start', () {
    var db = open();
    var backups = BackupService(db, dir);
    db.nextCounter('k');
    final saved = backups.backup().file;
    db.nextCounter('k');
    backups.stageRestore(saved);
    db.close();

    BackupService.applyPendingRestore(dir);
    db = open();
    expect(db.nextCounter('k'), 2);
    expect(File(path('before_restore.db')).existsSync(), isTrue);
    db.close();
  });

  test('keeps the newest copies and mirrors to the extra folder', () {
    final db = open();
    var second = 0;
    final backups = BackupService(db, dir,
        keep: 2, now: () => DateTime(2027, 1, 1, 0, 0, second++));
    backups.extraFolder = path('usb');
    for (var i = 0; i < 3; i++) {
      expect(backups.backup().warning, isNull);
    }
    expect(backups.list().length, 2);
    expect(Directory(path('usb')).listSync().length, 2);

    // مجلد غير صالح لا يمنع النسخة المحلية.
    File(path('file')).writeAsStringSync('x');
    backups.extraFolder = path('file');
    final result = backups.backup();
    expect(result.warning, isNotNull);
    expect(result.file.existsSync(), isTrue);
    db.close();
  });
}
