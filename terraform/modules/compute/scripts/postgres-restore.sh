#!/bin/bash
set -euo pipefail

AWS_REGION="${1:?AWS region is required}"
BACKUP_BUCKET="${2:?Backup bucket is required}"
BACKUP_KEY="${3:?Backup object key is required}"

umask 077

RESTORE_DIR=$(mktemp -d)
RESTORE_FILE="$RESTORE_DIR/database.dump"
RESTORE_DB="language_exchange_restore_$(date -u +%Y%m%d%H%M%S)"

trap 'rm -rf "$RESTORE_DIR"' EXIT

echo "Downloading PostgreSQL backup"

aws s3 cp \
  "s3://$BACKUP_BUCKET/$BACKUP_KEY" \
  "$RESTORE_FILE" \
  --region "$AWS_REGION" \
  --only-show-errors

pg_restore --list "$RESTORE_FILE" > /dev/null

sudo -u postgres createdb \
  --owner=db_admin "$RESTORE_DB"

sudo -u postgres pg_restore \
  --dbname="$RESTORE_DB" \
  --exit-on-error \
  < "$RESTORE_FILE"

echo "Database restored successfully: $RESTORE_DB"

sudo -u postgres psql -d "$RESTORE_DB" -c "\dt"