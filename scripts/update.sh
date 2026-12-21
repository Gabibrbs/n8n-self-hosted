#!/usr/bin/env bash
# Update n8n to a new version, safely: backup first, then switch version.
#
# Usage: ./scripts/update.sh 3.7.0
# Find versions at https://github.com/n8n-io/n8n/releases (use "stable" ones, not "pre-release").
set -euo pipefail
# Git Bash on Windows would rewrite "/tmp/..." into a Windows path; keep paths as written.
export MSYS_NO_PATHCONV=1

cd "$(dirname "$0")/.."

new="${1:-}"
if [[ ! "${new}" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  echo "Usage: $0 <version>   e.g. $0 3.7.0" >&2
  exit 1
fi

old="$(grep -E '^N8N_VERSION=' .env | cut -d= -f2 || true)"
echo "==> Updating n8n from ${old:-unknown} to ${new}"

echo "--> Step 1/4: backup"
./scripts/backup.sh

echo "--> Step 2/4: download the new image"
docker pull "n8nio/n8n:${new}"

echo "--> Step 3/4: save the new version in .env"
if grep -qE '^N8N_VERSION=' .env; then
  sed -i.bak -E "s/^N8N_VERSION=.*/N8N_VERSION=${new}/" .env && rm -f .env.bak
else
  echo "N8N_VERSION=${new}" >> .env
fi

echo "--> Step 4/4: restart n8n with the new version"
if docker compose up -d --wait n8n; then
  echo "==> n8n ${new} is running."
else
  latest="$(find backups -mindepth 1 -maxdepth 1 -type d | sort | tail -n 1)"
  echo "!! n8n did not become healthy. To go back:" >&2
  echo "   1. set N8N_VERSION=${old} in .env" >&2
  echo "   2. ./scripts/restore.sh ${latest}" >&2
  exit 1
fi
