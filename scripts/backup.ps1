<#
.SYNOPSIS
  Backup: database dump + JSON export of all workflows and credentials.
.DESCRIPTION
  Creates backups\<YYYY-MM-DD_HHmmss>\ with:
    postgres.dump   full database (workflows, credentials, users, history)
    workflows\      one JSON file per workflow (readable, importable anywhere)
    credentials\    one JSON file per credential, still ENCRYPTED with N8N_ENCRYPTION_KEY
.EXAMPLE
  .\scripts\backup.ps1
#>
$ErrorActionPreference = 'Stop'
Set-Location (Join-Path $PSScriptRoot '..')

function Invoke-Docker {
    # Runs "docker <args>", shows its output, and stops the script if it fails.
    # (Docker prints progress on stderr; Windows PowerShell would treat that as an error.)
    $ErrorActionPreference = 'Continue'
    & docker @args 2>&1 | ForEach-Object { Write-Host "$_" }
    if ($LASTEXITCODE -ne 0) { throw "Command failed: docker $($args -join ' ')" }
}

$stamp = Get-Date -Format 'yyyy-MM-dd_HHmmss'
$dest = Join-Path 'backups' $stamp
New-Item -ItemType Directory -Force -Path $dest | Out-Null

Write-Host "==> Backing up to $dest"

Write-Host '--> Database (pg_dump)'
Invoke-Docker compose exec -T postgres sh -c 'pg_dump -U $POSTGRES_USER -d $POSTGRES_DB --format=custom --file=/tmp/postgres.dump'
Invoke-Docker compose cp postgres:/tmp/postgres.dump "$dest/postgres.dump"
Invoke-Docker compose exec -T postgres rm -f /tmp/postgres.dump

Write-Host '--> Workflows and credentials (n8n export)'
$export = 'set -e; rm -rf /tmp/n8n-export; mkdir -p /tmp/n8n-export/workflows /tmp/n8n-export/credentials; ' +
          'n8n export:workflow --all --backup --output=/tmp/n8n-export/workflows/ || echo no workflows yet; ' +
          'n8n export:credentials --all --backup --output=/tmp/n8n-export/credentials/ || echo no credentials yet'
Invoke-Docker compose exec -T n8n sh -c $export
Invoke-Docker compose cp n8n:/tmp/n8n-export/workflows "$dest/workflows"
Invoke-Docker compose cp n8n:/tmp/n8n-export/credentials "$dest/credentials"
Invoke-Docker compose exec -T -u root n8n rm -rf /tmp/n8n-export

Write-Host "==> Done: $dest"
Write-Host '    Copy this folder somewhere safe (another disk or cloud storage).'
Write-Host '    Credentials only work again with the same N8N_ENCRYPTION_KEY - keep it in your password manager.'
