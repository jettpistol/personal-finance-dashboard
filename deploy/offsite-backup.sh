#!/bin/sh
# Copies the app's daily database backups and the receipt photos off this server, to an
# rclone remote (for example Google Drive). Run it from cron once a day; see
# docs/deploy/oracle-cloud.md.
#
#   deploy/offsite-backup.sh gdrive:finanzas
#
# It uses "rclone copy", never "sync": a file deleted or damaged on the server is never
# deleted from the remote. secret.key and .env are never copied: keep them in a password
# manager instead, so the remote alone can't open the stored Mercado Pago and Gmail tokens.
set -eu

REMOTE="${1:-}"
if [ -z "$REMOTE" ]; then
  echo "usage: $0 <rclone-remote:path>   e.g. $0 gdrive:finanzas" >&2
  exit 2
fi

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DATA="${DATA:-$ROOT/data}"

if [ ! -d "$DATA/backups" ]; then
  echo "$(date -Is) no backups folder at $DATA/backups: is the app running with its data in $DATA?" >&2
  exit 1
fi

echo "$(date -Is) copying $DATA/backups -> $REMOTE/backups"
rclone copy "$DATA/backups" "$REMOTE/backups" --exclude '*-wal' --exclude '*-shm'

if [ -d "$DATA/receipts" ]; then
  echo "$(date -Is) copying $DATA/receipts -> $REMOTE/receipts"
  rclone copy "$DATA/receipts" "$REMOTE/receipts"
fi

echo "$(date -Is) done"
