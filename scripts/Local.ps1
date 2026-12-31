
param(
    [ValidateSet('Install', 'Uninstall')]
    [string]$Action = 'Install'
)

$ErrorActionPreference = 'Stop'

# Resolve the local project and Openplanet plugin directories.
$sourceDirectory = (Resolve-Path "$PSScriptRoot\..\plugin").Path

$pluginsDirectory = (
    Resolve-Path "$env:USERPROFILE\OpenplanetNext\Plugins"
).Path

$junctionPath = Join-Path $pluginsDirectory 'GrindingStatsExtended'
$packagePath = "$junctionPath.op"

# Check whether the development junction already exists.
$existingItem = Get-Item `
    -LiteralPath $junctionPath `
    -Force `
    -ErrorAction SilentlyContinue

# Prevent modifications to unrelated files or directories.
if ($existingItem) {
    $isJunction = $existingItem.LinkType -eq 'Junction'
    $hasCorrectTarget = $existingItem.Target[0] -eq $sourceDirectory

    if (-not $isJunction -or -not $hasCorrectTarget) {
        throw "Refusing to change an unrelated path: $junctionPath"
    }
}

# Remove the development junction without deleting the source files.
if ($Action -eq 'Uninstall') {
    if ($existingItem) {
        [IO.Directory]::Delete($junctionPath)
    }

    return
}

# Prevent conflicts with an installed packaged version.
if (Test-Path $packagePath) {
    throw "A packaged copy already exists: $packagePath"
}

# Create the development junction if it does not exist.
if (-not $existingItem) {
    New-Item `
        -ItemType Junction `
        -Path $junctionPath `
        -Target $sourceDirectory |
        Out-Null
}

Write-Output "$junctionPath -> $sourceDirectory"
