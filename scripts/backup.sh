#!/usr/bin/env bash
# Backup: database dump + JSON export of all workflows and credentials.
# Creates backups/<YYYY-MM-DD_HHMMSS>/ with:
#   postgres.dump   full database (workflows, credentials, users, history)
#   workflows/      one JSON file per workflow (readable, importable anywhere)
#   credentials/    one JSON file per credential, still ENCRYPTED with N8N_ENCRYPTION_KEY
#
# Usage: ./scripts/backup.sh
set -euo pipefail
# Git Bash on Windows would rewrite "/tmp/..." into a Windows path; keep paths as written.
export MSYS_NO_PATHCONV=1

cd "$(dirname "$0")/.."

stamp="$(date +%Y-%m-%d_%H%M%S)"
dest="backups/${stamp}"
mkdir -p "${dest}"

echo "==> Backing up to ${dest}"

echo "--> Database (pg_dump)"
docker compose exec -T postgres sh -c \
  'pg_dump -U "$POSTGRES_USER" -d "$POSTGRES_DB" --format=custom --file=/tmp/postgres.dump'
docker compose cp postgres:/tmp/postgres.dump "${dest}/postgres.dump"
docker compose exec -T postgres rm -f /tmp/postgres.dump

echo "--> Workflows and credentials (n8n export)"
docker compose exec -T n8n sh -c '
  set -e
  rm -rf /tmp/n8n-export && mkdir -p /tmp/n8n-export/workflows /tmp/n8n-export/credentials
  n8n export:workflow    --all --backup --output=/tmp/n8n-export/workflows/   || echo "(no workflows yet)"
  n8n export:credentials --all --backup --output=/tmp/n8n-export/credentials/ || echo "(no credentials yet)"
'
docker compose cp n8n:/tmp/n8n-export/workflows "${dest}/workflows"
docker compose cp n8n:/tmp/n8n-export/credentials "${dest}/credentials"
docker compose exec -T -u root n8n rm -rf /tmp/n8n-export

echo "==> Done: ${dest}"
echo "    Copy this folder somewhere safe (another disk or cloud storage)."
echo "    Credentials only work again with the same N8N_ENCRYPTION_KEY - keep it in your password manager."
