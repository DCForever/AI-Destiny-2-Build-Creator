#Requires -Version 7.6

param(
  [string]$Source = '',
  [string]$Destination = ''
)

$ErrorActionPreference = 'Stop'

if ([string]::IsNullOrWhiteSpace($Source)) {
  if (-not [string]::IsNullOrWhiteSpace($env:PROJECTTRACKER_ROOT)) {
    $Source = Join-Path $env:PROJECTTRACKER_ROOT 'Projects\Destiny 2 Build Creator'
  } else {
    Write-Error 'No ProjectTracker source given. Pass -Source <project folder> or set PROJECTTRACKER_ROOT.'
    exit 1
  }
}

if ([string]::IsNullOrWhiteSpace($Destination)) {
  $Destination = Join-Path $PSScriptRoot '..\docs\projecttracker'
}

if (-not (Test-Path -LiteralPath $Source -PathType Container)) {
  Write-Error "ProjectTracker source folder is missing: $Source. Pass -Source or set PROJECTTRACKER_ROOT."
  exit 1
}

if (-not (Test-Path -LiteralPath $Destination -PathType Container)) {
  New-Item -ItemType Directory -Path $Destination -Force | Out-Null
}

Copy-Item -Path (Join-Path $Source '*') -Destination $Destination -Recurse -Force

$copiedFileCount = (Get-ChildItem -LiteralPath $Source -File -Recurse).Count
Write-Output "Copied $copiedFileCount files from '$Source' to '$Destination' (counted in source)."

exit 0
