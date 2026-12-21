#!/usr/bin/env bash
# Imports the example credential (Mailpit SMTP) and every workflow in workflows/ into n8n.
# Safe to run again: items with the same ID are overwritten, not duplicated.
#
# Usage: ./scripts/import-examples.sh
set -euo pipefail
# Git Bash on Windows would rewrite "/tmp/..." into a Windows path; keep paths as written.
export MSYS_NO_PATHCONV=1

cd "$(dirname "$0")/.."

docker compose exec -T -u root n8n rm -rf /tmp/import-credentials /tmp/import-workflows
docker compose cp credentials n8n:/tmp/import-credentials
docker compose cp workflows n8n:/tmp/import-workflows

docker compose exec -T n8n sh -c '
  set -e
  n8n import:credentials --separate --input=/tmp/import-credentials
  n8n import:workflow    --separate --input=/tmp/import-workflows
  n8n list:workflow
'
docker compose exec -T -u root n8n rm -rf /tmp/import-credentials /tmp/import-workflows
echo "==> Imported. Open http://localhost:5678 to see the workflows."
