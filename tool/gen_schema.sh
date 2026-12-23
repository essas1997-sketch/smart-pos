#!/usr/bin/env sh
# يولد db/schema.sql من مخطط Prisma. يحتاج Node.js. شغله من جذر المشروع.
set -e
export DATABASE_URL="file:./dev.db"
npx --yes prisma@6 migrate diff --from-empty --to-schema-datamodel prisma/schema.prisma --script --output db/schema.sql
echo "OK: db/schema.sql"
