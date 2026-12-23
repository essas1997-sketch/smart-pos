import 'dart:io';

import 'package:pos_data/pos_data.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:test/test.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase.open(
      sqlite3.openInMemory(),
      schemaSql: File('../../db/schema.sql').readAsStringSync(),
      constraintsSql: File('../../db/constraints.sql').readAsStringSync(),
    );
  });
  tearDown(() => db.close());

  test('queue numbers restart each business day', () {
    expect(db.nextQueueNumber('b', '2026-12-23'), 1);
    expect(db.nextQueueNumber('b', '2026-12-23'), 2);
    expect(db.nextQueueNumber('b', '2026-12-24'), 1);
  });

  test('failed transaction does not consume a number', () {
    expect(
      () => db.transaction(() {
        db.nextCounter('k');
        throw StateError('boom');
      }),
      throwsStateError,
    );
    expect(db.nextCounter('k'), 1);
  });

  test('foreign keys are enforced', () {
    expect(
      () => db.raw.execute(
          'INSERT INTO "Category" ("id","branchId","name") VALUES (\'c\',\'none\',\'x\')'),
      throwsA(isA<SqliteException>()),
    );
  });
}
