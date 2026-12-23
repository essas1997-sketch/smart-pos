-- قيود لا يعبر عنها Prisma. تُطبق على SQLite بعد إنشاء الجداول.
-- إعدادات PRAGMA تُضبط عند كل فتح للقاعدة (انظر app_database.dart).

-- وردية مفتوحة واحدة لكل جهاز
CREATE UNIQUE INDEX "one_open_shift_per_device" ON "Shift"("deviceId") WHERE "closedAt" IS NULL;

-- الاختصار يشير إلى هدف واحد فقط
CREATE TRIGGER "alias_one_target" BEFORE INSERT ON "SearchAlias"
WHEN (NEW."productId" IS NOT NULL) + (NEW."variantId" IS NOT NULL) + (NEW."modifierId" IS NOT NULL) <> 1
BEGIN SELECT RAISE(ABORT, 'alias needs exactly one target'); END;

CREATE TRIGGER "alias_one_target_update" BEFORE UPDATE ON "SearchAlias"
WHEN (NEW."productId" IS NOT NULL) + (NEW."variantId" IS NOT NULL) + (NEW."modifierId" IS NOT NULL) <> 1
BEGIN SELECT RAISE(ABORT, 'alias needs exactly one target'); END;

-- سجل الدفع إضافة فقط
CREATE TRIGGER "payment_no_update" BEFORE UPDATE ON "Payment"
BEGIN SELECT RAISE(ABORT, 'payments are append-only'); END;
CREATE TRIGGER "payment_no_delete" BEFORE DELETE ON "Payment"
BEGIN SELECT RAISE(ABORT, 'payments are append-only'); END;

CREATE TRIGGER "payment_positive" BEFORE INSERT ON "Payment"
WHEN NEW."amount" <= 0
BEGIN SELECT RAISE(ABORT, 'payment amount must be positive'); END;

-- تقرير Z ثابت
CREATE TRIGGER "zreport_no_update" BEFORE UPDATE ON "ZReport"
BEGIN SELECT RAISE(ABORT, 'z report is immutable'); END;
CREATE TRIGGER "zreport_no_delete" BEFORE DELETE ON "ZReport"
BEGIN SELECT RAISE(ABORT, 'z report is immutable'); END;
