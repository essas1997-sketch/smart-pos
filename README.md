# الكاشير الذكي: الخطوة 1

المتطلبات: Dart 3.10 أو أحدث (يأتي مع Flutter) و Node.js.

```sh
sh tool/gen_schema.sh                      # يولد db/schema.sql
cd packages/domain && dart pub get && dart test
cd ../data && dart pub get && dart test
```

على Windows شغل السكربت من Git Bash.
