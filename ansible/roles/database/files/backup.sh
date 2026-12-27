#!/bin/bash
# Nightly logical backup (bmc-backup.timer): mysqldump of every database,
# compressed and streamed to s3://<backups bucket>/mysql/<environment>/, then
# a manifest next to it (<timestamp>.manifest.json) with the file's SHA-256
# and size and the row count of every service table, to check a restore
# against (docs/runbooks/database.md).
#
# The manifest is written last, and only if every step worked: a .sql.gz
# without one is an incomplete backup and must not be used.
# The host may only add objects there; rotation is the bucket's lifecycle rule.
set -euo pipefail
# shellcheck disable=SC1091
source /etc/bmc/database.env

: "${BMC_BACKUPS_BUCKET:?}" "${BMC_ENVIRONMENT:?}" "${AWS_REGION:?}" "${BMC_DATABASES:?}"

started=$(date -u +%Y-%m-%dT%H%M%SZ)
key="mysql/${BMC_ENVIRONMENT}/${started}.sql.gz"
manifest="mysql/${BMC_ENVIRONMENT}/${started}.manifest.json"
SECONDS=0

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

MYSQL_PWD=$(cat /run/bmc/backup_password)
export MYSQL_PWD
query() { docker exec -i -e MYSQL_PWD bmc-mysql mysql --user=backup --batch --skip-column-names; }

# --- 1. Dump, upload and checksum in one pass -------------------------------
# The dump never touches the disk; the pipes give the same bytes to S3, to
# sha256sum and to wc.
mkfifo "$work/sha256.pipe" "$work/bytes.pipe"
sha256sum <"$work/sha256.pipe" >"$work/sha256" &
sha256_pid=$!
wc -c <"$work/bytes.pipe" >"$work/bytes" &
bytes_pid=$!

docker exec -e MYSQL_PWD bmc-mysql \
  mysqldump --user=backup --single-transaction --routines --triggers --events \
  --all-databases \
  | gzip -9 \
  | tee "$work/sha256.pipe" "$work/bytes.pipe" \
  | aws s3 cp - "s3://${BMC_BACKUPS_BUCKET}/${key}" --region "$AWS_REGION" --only-show-errors
wait "$sha256_pid"
wait "$bytes_pid"

# --- 2. Row counts ----------------------------------------------------------
# Taken right after the dump: a write in between shows up as a difference.
read -r -a databases <<<"$BMC_DATABASES"
for db in "${databases[@]}"; do
  [[ "$db" =~ ^[a-z][a-z0-9_]{0,31}$ ]] || { echo "Invalid database name: $db" >&2; exit 1; }
  query <<<"SELECT CONCAT('SELECT ''', table_schema, '.', table_name, ''', COUNT(*) FROM \`', table_schema, '\`.\`', table_name, '\`;')
    FROM information_schema.tables WHERE table_type = 'BASE TABLE' AND table_schema = '$db' ORDER BY table_name;"
done >"$work/count.sql"
query <"$work/count.sql" >"$work/rows"
[ -s "$work/rows" ] || { echo "No service tables found: ${BMC_DATABASES}" >&2; exit 1; }

# --- 3. Manifest ------------------------------------------------------------
jq -Rn --arg file "${key##*/}" --arg started "$started" \
  --arg sha256 "$(cut -d' ' -f1 "$work/sha256")" \
  --argjson bytes "$(tr -d ' ' <"$work/bytes")" --argjson seconds "$SECONDS" \
  '{file: $file, started: $started, seconds: $seconds, bytes: $bytes, sha256: $sha256,
    rows: ([inputs | split("\t") | {(.[0]): (.[1] | tonumber)}] | add)}' \
  <"$work/rows" >"$work/manifest.json"
aws s3 cp "$work/manifest.json" "s3://${BMC_BACKUPS_BUCKET}/${manifest}" --region "$AWS_REGION" --only-show-errors

echo "Backup written to s3://${BMC_BACKUPS_BUCKET}/${key} ($(cat "$work/bytes") bytes, $(wc -l <"$work/rows") tables, manifest next to it)"
