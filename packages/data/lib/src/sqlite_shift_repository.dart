import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:pos_domain/pos_domain.dart';

import 'app_database.dart';

const _branch = 'demo-branch';
const _device = 'demo-device';
const _iterations = 20000;

String _userId(UserRole role) =>
    role == UserRole.manager ? 'demo-manager' : 'demo-user';

/// PBKDF2-HMAC-SHA256 بكتلة واحدة.
String _derive(String pin, List<int> salt, int iterations) {
  final hmac = Hmac(sha256, utf8.encode(pin));
  var u = hmac.convert([...salt, 0, 0, 0, 1]).bytes;
  final out = [...u];
  for (var i = 1; i < iterations; i++) {
    u = hmac.convert(u).bytes;
    for (var j = 0; j < out.length; j++) {
      out[j] ^= u[j];
    }
  }
  return base64.encode(out);
}

String _hashPin(String pin) {
  final random = Random.secure();
  final salt = List<int>.generate(16, (_) => random.nextInt(256));
  return 'pbkdf2\$$_iterations\$${base64.encode(salt)}'
      '\$${_derive(pin, salt, _iterations)}';
}

bool _checkPin(String pin, String stored) {
  final parts = stored.split('\$');
  if (parts.length != 4) return false;
  return _derive(pin, base64.decode(parts[2]), int.parse(parts[1])) == parts[3];
}

final class SqliteShiftRepository implements ShiftRepository {
  SqliteShiftRepository(this.db, {DateTime Function()? clock})
      : clock = clock ?? DateTime.now;

  final AppDatabase db;
  final DateTime Function() clock;

  UserRole? _role;

  @override
  UserRole? get role => _role;

  String get currentUserId => _userId(_role ?? (throw StateError('signed out')));

  String _storedPin(UserRole role) => db.raw.select(
        'SELECT "pinHash" FROM "User" WHERE "id" = ?',
        [_userId(role)],
      ).first.values.first as String;

  @override
  bool get needsSetup => UserRole.values.any((r) => _storedPin(r) == '!');

  /// مرة واحدة فقط عند أول تشغيل.
  @override
  void setPins({required String manager, required String cashier}) {
    if (!needsSetup) throw StateError('pins already set');
    final valid = RegExp(r'^\d{4,8}$');
    if (!valid.hasMatch(manager) || !valid.hasMatch(cashier)) {
      throw ArgumentError('pin must be 4 to 8 digits');
    }
    if (manager == cashier) throw ArgumentError('pins must differ');
    db.transaction(() {
      for (final (role, pin) in [
        (UserRole.manager, manager),
        (UserRole.cashier, cashier),
      ]) {
        db.raw.execute('UPDATE "User" SET "pinHash" = ? WHERE "id" = ?',
            [_hashPin(pin), _userId(role)]);
      }
    });
  }

  @override
  bool signIn(UserRole role, String pin) {
    if (!_checkPin(pin, _storedPin(role))) return false;
    _role = role;
    return true;
  }

  @override
  void signOut() => _role = null;

  void _requireManager() {
    if (_role != UserRole.manager) throw StateError('manager only');
  }

  @override
  OpenShift? currentShift() {
    final rows = db.raw.select(
      'SELECT "id","openedAt","openingFloat" FROM "Shift" '
      'WHERE "deviceId" = ? AND "closedAt" IS NULL',
      [_device],
    );
    if (rows.isEmpty) return null;
    final row = rows.first;
    return OpenShift(
      row['id'] as String,
      DateTime.fromMillisecondsSinceEpoch(row['openedAt'] as int),
      Money(row['openingFloat'] as int),
    );
  }

  @override
  void openShift(Money openingFloat) {
    if (openingFloat.isNegative) throw ArgumentError('negative float');
    db.raw.execute(
      'INSERT INTO "Shift" ("id","branchId","deviceId","openedById",'
      '"openingFloat","openedAt") VALUES (?,?,?,?,?,?)',
      [
        uuidV7(),
        _branch,
        _device,
        currentUserId,
        openingFloat.minor,
        clock().millisecondsSinceEpoch,
      ],
    );
  }

  @override
  void addCashMovement(Money amount, String reason, {required bool isOut}) {
    _requireManager();
    if (!(amount > Money.zero) || reason.trim().isEmpty) {
      throw ArgumentError('amount and reason are required');
    }
    final shift = currentShift() ?? (throw StateError('no open shift'));
    db.raw.execute(
      'INSERT INTO "CashMovement" ("id","shiftId","userId","type","amount",'
      '"reason","createdAt") VALUES (?,?,?,?,?,?,?)',
      [
        uuidV7(),
        shift.id,
        currentUserId,
        isOut ? 'PAY_OUT' : 'PAY_IN',
        amount.minor,
        reason.trim(),
        clock().millisecondsSinceEpoch,
      ],
    );
  }

  int _sum(String sql, List<Object?> args) =>
      db.raw.select(sql, args).first.values.first as int;

  @override
  ZReport closeShift(Money counted) {
    if (counted.isNegative) throw ArgumentError('negative count');
    final user = currentUserId;
    return db.transaction(() {
      final shift = currentShift() ?? (throw StateError('no open shift'));
      int payments(String column, String method) => _sum(
          'SELECT COALESCE(SUM("$column"),0) FROM "Payment" '
          'WHERE "shiftId" = ? AND "method" = ?',
          [shift.id, method]);
      int moved(String type) => _sum(
          'SELECT COALESCE(SUM("amount"),0) FROM "CashMovement" '
          'WHERE "shiftId" = ? AND "type" = ?',
          [shift.id, type]);

      final payIn = Money(moved('PAY_IN'));
      final payOut = Money(moved('PAY_OUT'));
      final expected = expectedLocalCash(
        openingFloat: shift.openingFloat,
        localCashIn: Money(payments('tendered', 'CASH')),
        changeGiven: Money(payments('changeGiven', 'CASH')),
        payIn: payIn,
        payOut: payOut,
      );
      final now = clock();
      final report = ZReport(
        sequence: db.nextCounter('zreport:$_branch'),
        openedAt: shift.openedAt,
        closedAt: now,
        openingFloat: shift.openingFloat,
        orderCount: _sum(
            'SELECT COUNT(DISTINCT "billId") FROM "Payment" '
            'WHERE "shiftId" = ?',
            [shift.id]),
        cashSales: Money(payments('amount', 'CASH')),
        shamCashSales: Money(payments('amount', 'MOBILE_WALLET')),
        payIn: payIn,
        payOut: payOut,
        expected: expected,
        counted: counted,
      );
      final ms = now.millisecondsSinceEpoch;
      final json = jsonEncode(report.toMap());
      db.raw.execute(
        'UPDATE "Shift" SET "closedById" = ?, "countedCash" = ?, '
        '"expectedCash" = ?, "closedAt" = ? WHERE "id" = ?',
        [user, counted.minor, expected.minor, ms, shift.id],
      );
      db.raw.execute(
        'INSERT INTO "ZReport" ("id","shiftId","branchId","sequence",'
        '"snapshotJson","createdAt") VALUES (?,?,?,?,?,?)',
        [uuidV7(), shift.id, _branch, report.sequence, json, ms],
      );
      db.raw.execute(
        'INSERT INTO "SyncQueue" ("opId","entity","entityId","operation",'
        '"payloadJson","createdAt") '
        "VALUES (?,'ZReport',?,'UPSERT',?,?)",
        [uuidV7(), shift.id, json, ms],
      );
      return report;
    });
  }

  @override
  List<ZReport> reports() {
    _requireManager();
    return [
      for (final row in db.raw.select(
          'SELECT "snapshotJson" FROM "ZReport" ORDER BY "sequence" DESC'))
        ZReport.fromMap(jsonDecode(row['snapshotJson'] as String)
            as Map<String, dynamic>),
    ];
  }
}
