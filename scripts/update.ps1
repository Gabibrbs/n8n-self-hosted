<#
.SYNOPSIS
  Update n8n to a new version, safely: backup first, then switch version.
.EXAMPLE
  .\scripts\update.ps1 3.7.0
.NOTES
  Find versions at https://github.com/n8n-io/n8n/releases (use "stable" ones, not "pre-release").
#>
param([Parameter(Position = 0)] [string] $Version)
$ErrorActionPreference = 'Stop'
Set-Location (Join-Path $PSScriptRoot '..')

function Invoke-Docker {
    # Runs "docker <args>", shows its output, and stops the script if it fails.
    # (Docker prints progress on stderr; Windows PowerShell would treat that as an error.)
    $ErrorActionPreference = 'Continue'
    & docker @args 2>&1 | ForEach-Object { Write-Host "$_" }
    if ($LASTEXITCODE -ne 0) { throw "Command failed: docker $($args -join ' ')" }
}

if ($Version -notmatch '^\d+\.\d+\.\d+$') {
    Write-Host 'Usage: .\scripts\update.ps1 <version>   e.g. .\scripts\update.ps1 3.7.0'
    exit 1
}

$envLines = Get-Content .env
$oldLine = $envLines | Where-Object { $_ -match '^N8N_VERSION=' } | Select-Object -First 1
$old = if ($oldLine) { $oldLine.Split('=', 2)[1] } else { 'unknown' }
Write-Host "==> Updating n8n from $old to $Version"

Write-Host '--> Step 1/4: backup'
& (Join-Path $PSScriptRoot 'backup.ps1')

Write-Host '--> Step 2/4: download the new image'
Invoke-Docker pull "n8nio/n8n:$Version"

Write-Host '--> Step 3/4: save the new version in .env'
if ($oldLine) {
    $envLines = $envLines | ForEach-Object { if ($_ -match '^N8N_VERSION=') { "N8N_VERSION=$Version" } else { $_ } }
} else {
    $envLines += "N8N_VERSION=$Version"
}
# Write UTF-8 without BOM so Docker Compose reads it correctly.
[System.IO.File]::WriteAllLines((Join-Path (Get-Location) '.env'), [string[]]$envLines)

Write-Host '--> Step 4/4: restart n8n with the new version'
& docker compose up -d --wait n8n
if ($LASTEXITCODE -eq 0) {
    Write-Host "==> n8n $Version is running."
} else {
    $latest = Get-ChildItem -Directory backups | Sort-Object Name | Select-Object -Last 1
    Write-Host '!! n8n did not become healthy. To go back:'
    Write-Host "   1. set N8N_VERSION=$old in .env"
    Write-Host "   2. .\scripts\restore.ps1 backups\$($latest.Name)"
    exit 1
}
