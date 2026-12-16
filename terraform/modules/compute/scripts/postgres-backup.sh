#!/bin/bash
set -euo pipefail

AWS_REGION="${1:?AWS region is required}"
BACKUP_BUCKET="${2:?Backup bucket is required}"

umask 077

TIMESTAMP=$(date -u +%Y%m%dT%H%M%SZ)
BACKUP_DIR=$(mktemp -d)
BACKUP_FILE="$BACKUP_DIR/language_exchange-$TIMESTAMP.dump"

trap 'rm -rf "$BACKUP_DIR"' EXIT

echo "Starting PostgreSQL backup"

sudo -u postgres pg_dump \
  --dbname=language_exchange \
  --format=custom \
  --compress=6 > "$BACKUP_FILE"

test -s "$BACKUP_FILE"

pg_restore --list "$BACKUP_FILE" > /dev/null

aws s3 cp "$BACKUP_FILE" \
  "s3://$BACKUP_BUCKET/postgresql/language_exchange-$TIMESTAMP.dump" \
  --region "$AWS_REGION" \
  --sse AES256 \
  --only-show-errors

echo "PostgreSQL backup completed: $TIMESTAMP"