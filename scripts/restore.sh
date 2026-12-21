#!/usr/bin/env bash
# Restore a backup made by backup.sh. REPLACES the current database.
#
# Usage: ./scripts/restore.sh backups/2026-12-01_080000        (asks for confirmation)
#        ./scripts/restore.sh backups/2026-12-01_080000 --yes  (no question, for automation)
set -euo pipefail
# Git Bash on Windows would rewrite "/tmp/..." into a Windows path; keep paths as written.
export MSYS_NO_PATHCONV=1

cd "$(dirname "$0")/.."

backup="${1:-}"
if [[ -z "${backup}" || ! -f "${backup}/postgres.dump" ]]; then
  echo "Usage: $0 <backup-folder> [--yes]" >&2
  echo "Available backups:" >&2
  ls -1d backups/*/ 2>/dev/null >&2 || echo "  (none)" >&2
  exit 1
fi

if [[ "${2:-}" != "--yes" ]]; then
  echo "This will REPLACE all current n8n data with the backup in: ${backup}"
  read -r -p "Type YES to continue: " answer
  [[ "${answer}" == "YES" ]] || { echo "Cancelled."; exit 1; }
fi

echo "--> Stopping n8n"
docker compose stop n8n

echo "--> Restoring database"
docker compose up -d --wait postgres
docker compose cp "${backup}/postgres.dump" postgres:/tmp/postgres.dump
docker compose exec -T postgres sh -c '
  set -e
  dropdb   -U "$POSTGRES_USER" --maintenance-db=postgres --if-exists --force "$POSTGRES_DB"
  createdb -U "$POSTGRES_USER" --maintenance-db=postgres -O "$POSTGRES_USER" "$POSTGRES_DB"
  pg_restore -U "$POSTGRES_USER" -d "$POSTGRES_DB" --no-owner --exit-on-error /tmp/postgres.dump
  rm -f /tmp/postgres.dump
'

echo "--> Starting n8n"
docker compose up -d --wait n8n

echo "==> Restore complete. Open http://localhost:5678 (or your domain)."
