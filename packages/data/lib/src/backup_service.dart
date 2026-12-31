import 'dart:io';

import 'package:sqlite3/sqlite3.dart';

import 'app_database.dart';

/// نتيجة النسخ. [warning] يعني أن النسخة المحلية نجحت والخارجية لم تنجح.
class BackupResult {
  const BackupResult(this.file, [this.warning]);
  final File file;
  final String? warning;
}

/// نسخ احتياطية لقاعدة البيانات، واسترجاعها عند الإقلاع التالي.
class BackupService {
  BackupService(this.db, this.dataDir,
      {this.keep = 30, DateTime Function()? now})
      : _now = now ?? DateTime.now;

  final AppDatabase db;
  final Directory dataDir;
  final int keep;
  final DateTime Function() _now;

  static final _name = RegExp(r'smart_pos-\d{8}-\d{9}\.db$');
  static String _join(String a, String b) => '$a${Platform.pathSeparator}$b';

  Directory get folder => Directory(_join(dataDir.path, 'backups'));
  File get _extraFile => File(_join(dataDir.path, 'backup_folder.txt'));

  /// مجلد إضافي (فلاشة أو قرص آخر). فارغ يعني بدون.
  String get extraFolder =>
      _extraFile.existsSync() ? _extraFile.readAsStringSync().trim() : '';
  set extraFolder(String path) => _extraFile.writeAsStringSync(path.trim());

  BackupResult backup() {
    folder.createSync(recursive: true);
    final t = _now();
    String n(int v, [int width = 2]) => v.toString().padLeft(width, '0');
    final file = File(_join(
        folder.path,
        'smart_pos-${n(t.year, 4)}${n(t.month)}${n(t.day)}-'
        '${n(t.hour)}${n(t.minute)}${n(t.second)}${n(t.millisecond, 3)}.db'));
    // VACUUM INTO يعطي نسخة متماسكة حتى مع وجود ملف WAL.
    db.raw.execute('VACUUM INTO ?', [file.path]);
    _prune(folder);

    final extra = extraFolder;
    if (extra.isEmpty) return BackupResult(file);
    try {
      final target = Directory(extra)..createSync(recursive: true);
      file.copySync(_join(target.path, file.uri.pathSegments.last));
      _prune(target);
      return BackupResult(file);
    } on FileSystemException catch (error) {
      return BackupResult(file, 'تعذر النسخ إلى المجلد الإضافي: ${error.message}');
    }
  }

  /// الأحدث أولاً.
  List<File> list() => _backupsIn(folder).reversed.toList();

  List<File> _backupsIn(Directory dir) => !dir.existsSync()
      ? []
      : (dir
          .listSync()
          .whereType<File>()
          .where((f) => _name.hasMatch(f.path))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path)));

  void _prune(Directory dir) {
    final files = _backupsIn(dir);
    for (var i = 0; i < files.length - keep; i++) {
      files[i].deleteSync();
    }
  }

  /// يجهز الاسترجاع. يطبق عند إعادة فتح البرنامج.
  void stageRestore(File source) {
    final check = sqlite3.open(source.path, mode: OpenMode.readOnly);
    try {
      if (check.select('PRAGMA quick_check').first.values.first != 'ok') {
        throw StateError('ملف النسخة تالف');
      }
    } finally {
      check.close();
    }
    source.copySync(_join(dataDir.path, 'restore_pending.db'));
  }

  /// يستدعى قبل فتح القاعدة. القاعدة القديمة تبقى باسم before_restore.db.
  static void applyPendingRestore(Directory dataDir) {
    final pending = File(_join(dataDir.path, 'restore_pending.db'));
    if (!pending.existsSync()) return;
    // ملفا WAL و SHM يتبعان القاعدة القديمة، ولا يجوز أن يقرآ مع الجديدة.
    for (final suffix in const ['', '-wal', '-shm']) {
      final old = File(_join(dataDir.path, 'before_restore.db$suffix'));
      if (old.existsSync()) old.deleteSync();
      final current = File(_join(dataDir.path, 'smart_pos.db$suffix'));
      if (current.existsSync()) current.renameSync(old.path);
    }
    pending.renameSync(_join(dataDir.path, 'smart_pos.db'));
  }
}
