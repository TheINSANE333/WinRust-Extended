# The one command that says whether a change is good: clippy (warnings are errors) and tests of both Cargo projects.
#   check.ps1              everything
#   check.ps1 -p topbar    only one workspace package
param([Alias('p')][string]$Package)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
# The installer embeds every exe named in payload.txt (build.rs). A partial payload must be refreshed too.
if (-not $Package) {
    $missing = @(
        foreach ($line in Get-Content "$root\payload.txt") {
            if ($line -match '^\s*(#|$)') { continue }
            $name = ($line -split '=', 2)[0].Trim()
            $path = Join-Path "$root\payload" $name
            if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { $path }
        }
    )
    if ($missing.Count) {
        Write-Host "payload is incomplete; rebuilding plugins ($($missing.Count) missing exe(s))"
        & "$PSScriptRoot\build-plugins.ps1"
        if ($LASTEXITCODE) { exit 1 }
    }
}

# assigned in each branch: an `if` used as a value unrolls `, @(..)`, and -p then ran in a folder named after the first
# letter of the path ("Cannot find path '...\D'")
if ($Package) { $runs = , @($root, @('-p', $Package)) } else {
    $runs = @($root, @('--workspace')), @("$root\plugins\rust-search", @())
}
foreach ($r in $runs) {
    Push-Location $r[0]
    $sel = $r[1]
    cargo clippy --locked @sel --all-targets -- -D warnings; $c = $LASTEXITCODE
    if (-not $c) { cargo test --locked @sel; $c = $LASTEXITCODE }
    Pop-Location
    if ($c) { Write-Host "check: FAILED in $($r[0])" -ForegroundColor Red; exit 1 }
}
Write-Host 'check: OK' -ForegroundColor Green
