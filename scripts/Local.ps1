param([ValidateSet('Install','Uninstall')][string]$Action = 'Install')
$ErrorActionPreference = 'Stop'
$source = (Resolve-Path "$PSScriptRoot\..\plugin").Path
$plugins = (Resolve-Path "$env:USERPROFILE\OpenplanetNext\Plugins").Path
$link = Join-Path $plugins 'GrindingStatsExtended'
$existing = Get-Item -LiteralPath $link -Force -ErrorAction SilentlyContinue
if ($existing -and ($existing.LinkType -ne 'Junction' -or $existing.Target[0] -ne $source)) {
    throw "Refusing to change an unrelated path: $link"
}
if ($Action -eq 'Uninstall') {
    if ($existing) { [IO.Directory]::Delete($link) }
    return
}
if (Test-Path "$link.op") { throw "A packaged copy already exists: $link.op" }
if (-not $existing) { New-Item -ItemType Junction -Path $link -Target $source | Out-Null }
Write-Output "$link -> $source"
