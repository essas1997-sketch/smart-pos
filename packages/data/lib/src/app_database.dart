import 'package:sqlite3/sqlite3.dart';

const schemaVersion = 2;

class AppDatabase {
  AppDatabase._(this.raw);
  final Database raw;

  /// [schemaSql] و [constraintsSql] محتوى db/schema.sql و db/constraints.sql.
  factory AppDatabase.open(
    Database db, {
    required String schemaSql,
    required String constraintsSql,
  }) {
    // إعدادات لكل اتصال، يجب ضبطها عند كل فتح.
    db.execute('PRAGMA journal_mode = WAL');
    db.execute('PRAGMA synchronous = FULL');
    db.execute('PRAGMA foreign_keys = ON');

    final app = AppDatabase._(db);
    final version = db.select('PRAGMA user_version').first.values.first as int;
    if (version == 0) {
      app.transaction(() {
        db.execute(schemaSql);
        db.execute(constraintsSql);
        db.execute('PRAGMA user_version = $schemaVersion');
      });
    } else if (version == 1) {
      app.transaction(() {
        db.execute('ALTER TABLE "Payment" ADD COLUMN "reference" TEXT');
        db.execute('PRAGMA user_version = $schemaVersion');
      });
    } else if (version != schemaVersion) {
      throw StateError('unsupported schema version $version');
    }
    return app;
  }

  /// معاملة غير متداخلة. [action] متزامن.
  T transaction<T>(T Function() action) {
    raw.execute('BEGIN IMMEDIATE');
    try {
      final result = action();
      raw.execute('COMMIT');
      return result;
    } catch (_) {
      raw.execute('ROLLBACK');
      rethrow;
    }
  }

  /// رقم تالٍ بلا تكرار. يُستدعى داخل معاملة إنشاء الطلب.
  int nextCounter(String key) => raw.select(
        'INSERT INTO "Counter" ("key", "value") VALUES (?, 1) '
        'ON CONFLICT("key") DO UPDATE SET "value" = "value" + 1 '
        'RETURNING "value"',
        [key],
      ).first.values.first as int;

  int nextQueueNumber(String branchId, String businessDate) =>
      nextCounter('queue:$branchId:$businessDate');

  void close() => raw.close();
}
