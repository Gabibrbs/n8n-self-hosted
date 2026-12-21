<#
.SYNOPSIS
  Imports the example credential (Mailpit SMTP) and every workflow in workflows\ into n8n.
.DESCRIPTION
  Safe to run again: items with the same ID are overwritten, not duplicated.
.EXAMPLE
  .\scripts\import-examples.ps1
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

Invoke-Docker compose exec -T -u root n8n rm -rf /tmp/import-credentials /tmp/import-workflows
Invoke-Docker compose cp credentials n8n:/tmp/import-credentials
Invoke-Docker compose cp workflows n8n:/tmp/import-workflows

$import = 'set -e; ' +
          'n8n import:credentials --separate --input=/tmp/import-credentials; ' +
          'n8n import:workflow --separate --input=/tmp/import-workflows; ' +
                    'n8n list:workflow'
Invoke-Docker compose exec -T n8n sh -c $import

Write-Host '==> Imported. Open http://localhost:5678 to see the workflows.'
