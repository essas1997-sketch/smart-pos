import 'dart:convert';

import 'package:pos_domain/pos_domain.dart';

import 'app_database.dart';

/// بيانات منتج لتهيئة القاعدة.
final class SeedProduct {
  const SeedProduct(this.id, this.name, this.price, this.modifiers);
  final String id;
  final String name;
  final Money price;
  final List<SeedModifier> modifiers;
}

final class SeedModifier {
  const SeedModifier(this.id, this.name, this.price, this.groupId, this.max);
  final String id;
  final String name;
  final Money price;
  final String groupId;
  final int max;
}

const _branch = 'demo-branch';
const _device = 'demo-device';
const _user = 'demo-user';

final class SqliteOrderRepository implements OrderRepository {
  SqliteOrderRepository(this.db,
      {DateTime Function()? clock, String Function()? currentUser})
      : clock = clock ?? DateTime.now,
        currentUser = currentUser ?? (() => _user);

  /// معرف المستخدم المسجل دخوله.
  final String Function() currentUser;

  final AppDatabase db;
  final DateTime Function() clock;

  /// بيانات تجريبية. آمنة عند إعادة التشغيل.
  /// معرف الإضافة في القاعدة هو "المنتج:الإضافة" لأن السعر يختلف حسب الصنف.
  void seedDemo(List<SeedProduct> products) => db.transaction(() {
        final now = clock().millisecondsSinceEpoch;
        void insert(String table, Map<String, Object?> row) {
          final columns = row.keys.map((c) => '"$c"').join(',');
          final marks = List.filled(row.length, '?').join(',');
          db.raw.execute(
              'INSERT OR IGNORE INTO "$table" ($columns) VALUES ($marks)',
              row.values.toList());
        }

        insert('Branch', {
          'id': _branch,
          'name': 'مطعم تجريبي',
          'createdAt': now,
          'updatedAt': now,
        });
        insert('Role', {'id': 'demo-role', 'branchId': _branch, 'name': 'كاشير'});
        insert('User', {
          'id': _user,
          'branchId': _branch,
          'roleId': 'demo-role',
          'name': 'كاشير',
          'pinHash': '!', // لا تسجيل دخول بعد
        });
        insert('Role',
            {'id': 'demo-manager-role', 'branchId': _branch, 'name': 'مدير'});
        insert('User', {
          'id': 'demo-manager',
          'branchId': _branch,
          'roleId': 'demo-manager-role',
          'name': 'مدير',
          'pinHash': '!',
        });
        insert('Device', {
          'id': _device,
          'branchId': _branch,
          'name': 'الكاشير',
          'type': 'HUB',
        });
        insert('Category',
            {'id': 'demo-category', 'branchId': _branch, 'name': 'المنيو'});
        for (final p in products) {
          insert('Product', {
            'id': p.id,
            'categoryId': 'demo-category',
            'name': p.name,
            'basePrice': p.price.minor,
            'updatedAt': now,
          });
          for (final m in p.modifiers) {
            final group = '${p.id}:${m.groupId}';
            insert('ModifierGroup', {
              'id': group,
              'branchId': _branch,
              'name': m.groupId,
              'maxSelect': m.max,
            });
            insert('ProductModifierGroup',
                {'productId': p.id, 'groupId': group});
            insert('Modifier', {
              'id': '${p.id}:${m.id}',
              'groupId': group,
              'name': m.name,
              'priceDelta': m.price.minor,
            });
          }
        }
      });

  /// الطلب وأصنافه ورقم الدور وسطر المزامنة في معاملة واحدة.
  @override
  SavedOrder save(List<NewOrderItem> items, {PaymentInput? payment}) {
    if (items.isEmpty) throw ArgumentError.value(items, 'items', 'empty');
    return db.transaction(() {
      final time = clock();
      final now = time.millisecondsSinceEpoch;
      final date = businessDate(time);
      final orderId = uuidV7();
      final number = db.nextQueueNumber(_branch, date);
      db.raw.execute(
        'INSERT INTO "Order" ("id","branchId","deviceId","createdById",'
        '"businessDate","queueNumber","type","status","createdAt","updatedAt") '
        "VALUES (?,?,?,?,?,?,'TAKEAWAY','SENT',?,?)",
        [orderId, _branch, _device, currentUser(), date, number, now, now],
      );
      final billed = <(String, int, Money)>[];
      for (final item in items) {
        final itemId = uuidV7();
        final line = OrderLine(
          unitPrice: item.unitPrice,
          qtyMilli: item.quantity * 1000,
          modifiers: [for (final m in item.modifiers) ModifierLine(m.price)],
        );
        billed.add((itemId, item.quantity * 1000, line.total));
        db.raw.execute(
          'INSERT INTO "OrderItem" ("id","orderId","productId","nameSnap",'
          '"unitPrice","qtyMilli") VALUES (?,?,?,?,?,?)',
          [
            itemId,
            orderId,
            item.productId,
            item.name,
            item.unitPrice.minor,
            item.quantity * 1000,
          ],
        );
        for (final m in item.modifiers) {
          db.raw.execute(
            'INSERT INTO "OrderItemModifier" ("id","orderItemId",'
            '"modifierId","nameSnap","priceDelta") VALUES (?,?,?,?,?)',
            [
              uuidV7(),
              itemId,
              '${item.productId}:${m.id}',
              m.name,
              m.price.minor,
            ],
          );
        }
      }
      if (payment != null) _pay(orderId, billed, payment, now);
      final payload = jsonEncode({
        if (payment != null)
          'payment': {
            'method': payment.method.name,
            'received': payment.received.minor,
            'reference': payment.reference,
          },
        'id': orderId,
        'businessDate': date,
        'queueNumber': number,
        'createdAt': now,
        'items': [
          for (final i in items)
            {
              'productId': i.productId,
              'name': i.name,
              'unitPrice': i.unitPrice.minor,
              'quantity': i.quantity,
              'modifiers': [
                for (final m in i.modifiers)
                  {'id': m.id, 'name': m.name, 'price': m.price.minor},
              ],
            },
        ],
      });
      db.raw.execute(
        'INSERT INTO "SyncQueue" ("opId","entity","entityId","operation",'
        '"payloadJson","createdAt") '
        "VALUES (?,'Order',?,'UPSERT',?,?)",
        [uuidV7(), orderId, payload, now],
      );
      return SavedOrder(orderId, number);
    });
  }

  /// فاتورة مدفوعة بالكامل. يرفض المبلغ الناقص فتلغى المعاملة كلها.
  void _pay(String orderId, List<(String, int, Money)> lines,
      PaymentInput payment, int now) {
    final total = lines.fold(Money.zero, (sum, l) => sum + l.$3);
    if (payment.received < total) {
      throw ArgumentError.value(payment.received, 'received', 'less than total');
    }
    final tender = Tender.settle(due: total, received: payment.received);
    final billId = uuidV7();
    db.raw.execute(
      'INSERT INTO "Bill" ("id","orderId","status","subtotal","total",'
      '"createdAt","closedAt") VALUES (?,?,\'PAID\',?,?,?,?)',
      [billId, orderId, total.minor, total.minor, now, now],
    );
    for (final (itemId, qty, amount) in lines) {
      db.raw.execute(
        'INSERT INTO "BillLine" ("billId","orderItemId","qtyMilli","amount") '
        'VALUES (?,?,?,?)',
        [billId, itemId, qty, amount.minor],
      );
    }
    db.raw.execute(
      'INSERT INTO "Payment" ("id","billId","shiftId","userId","method",'
      '"amount","tendered","changeGiven","reference","createdAt") '
      'VALUES (?,?,?,?,?,?,?,?,?,?)',
      [
        uuidV7(),
        billId,
        _openShift(),
        currentUser(),
        payment.method == PayMethod.cash ? 'CASH' : 'MOBILE_WALLET',
        tender.applied.minor,
        payment.received.minor,
        tender.change.minor,
        payment.reference,
        now,
      ],
    );
  }

  String _openShift() {
    final open = db.raw.select(
      'SELECT "id" FROM "Shift" WHERE "deviceId" = ? AND "closedAt" IS NULL',
      [_device],
    );
    if (open.isEmpty) throw StateError('لا توجد وردية مفتوحة');
    return open.first.values.first as String;
  }
}
