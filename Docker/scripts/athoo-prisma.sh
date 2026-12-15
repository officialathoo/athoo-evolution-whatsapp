#!/bin/bash
set -euo pipefail

case "${1:-}" in
  deploy)
    exec node runWithProvider.js 'rm -rf ./prisma/migrations && cp -r ./prisma/DATABASE_PROVIDER-migrations ./prisma/migrations && ./node_modules/.bin/prisma migrate deploy --schema ./prisma/DATABASE_PROVIDER-schema.prisma'
    ;;
  generate)
    exec node runWithProvider.js './node_modules/.bin/prisma generate --schema ./prisma/DATABASE_PROVIDER-schema.prisma'
    ;;
  *)
    echo "Expected deploy or generate" >&2
    exit 2
    ;;
esac
