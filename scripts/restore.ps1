<#
.SYNOPSIS
  Restore a backup made by backup.ps1. REPLACES the current database.
.EXAMPLE
  .\scripts\restore.ps1 backups\2026-12-01_080000
.EXAMPLE
  .\scripts\restore.ps1 backups\2026-12-01_080000 -Yes   # no question, for automation
#>
param(
    [Parameter(Position = 0)] [string] $Backup,
    [switch] $Yes
)
$ErrorActionPreference = 'Stop'
Set-Location (Join-Path $PSScriptRoot '..')

function Invoke-Docker {
    # Runs "docker <args>", shows its output, and stops the script if it fails.
    # (Docker prints progress on stderr; Windows PowerShell would treat that as an error.)
    $ErrorActionPreference = 'Continue'
    & docker @args 2>&1 | ForEach-Object { Write-Host "$_" }
    if ($LASTEXITCODE -ne 0) { throw "Command failed: docker $($args -join ' ')" }
}

if (-not $Backup -or -not (Test-Path (Join-Path $Backup 'postgres.dump'))) {
    Write-Host 'Usage: .\scripts\restore.ps1 <backup-folder> [-Yes]'
    Write-Host 'Available backups:'
    Get-ChildItem -Directory backups -ErrorAction SilentlyContinue | ForEach-Object { Write-Host "  backups\$($_.Name)" }
    exit 1
}

if (-not $Yes) {
    Write-Host "This will REPLACE all current n8n data with the backup in: $Backup"
    $answer = Read-Host 'Type YES to continue'
    if ($answer -cne 'YES') { Write-Host 'Cancelled.'; exit 1 }
}

Write-Host '--> Stopping n8n'
Invoke-Docker compose stop n8n

Write-Host '--> Restoring database'
Invoke-Docker compose up -d --wait postgres
Invoke-Docker compose cp (Join-Path $Backup 'postgres.dump') postgres:/tmp/postgres.dump
$restore = 'set -e; ' +
           'dropdb -U $POSTGRES_USER --maintenance-db=postgres --if-exists --force $POSTGRES_DB; ' +
           'createdb -U $POSTGRES_USER --maintenance-db=postgres -O $POSTGRES_USER $POSTGRES_DB; ' +
           'pg_restore -U $POSTGRES_USER -d $POSTGRES_DB --no-owner --exit-on-error /tmp/postgres.dump; ' +
           'rm -f /tmp/postgres.dump'
Invoke-Docker compose exec -T postgres sh -c $restore

Write-Host '--> Starting n8n'
Invoke-Docker compose up -d --wait n8n

Write-Host '==> Restore complete. Open http://localhost:5678 (or your domain).'
