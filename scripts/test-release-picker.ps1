$ErrorActionPreference = "Stop"
$root = Split-Path $PSScriptRoot
$fixture = Join-Path ([IO.Path]::GetTempPath()) ("gainz-release-" + [guid]::NewGuid())
try {
    New-Item -ItemType Directory -Path "$fixture/app/docs/assets/screenshots" -Force | Out-Null
    foreach ($file in 'scripts/sync-from-app.ps1','index.html','download/index.html','sample-packet/index.html') {
        $target = Join-Path $fixture $file
        New-Item -ItemType Directory -Path (Split-Path $target) -Force | Out-Null
        Copy-Item -LiteralPath (Join-Path $root $file) -Destination $target
    }
    $original = Get-Content "$fixture/download/index.html" -Raw
    $pilotPattern = '(?s)<label id="pilot-label".*?</label>|<section class="release-options pilot".*?</section>'
    $pilot = [regex]::Matches($original, $pilotPattern)
    if ($pilot.Count -ne 2) { throw "Missing pilot label or release panel" }
    foreach ($version in '9.8.7', '9.8.8') {
        Set-Content "$fixture/app/VERSION" -Value $version -Encoding ascii
        foreach ($extension in 'png','jpg') {
            Set-Content "$fixture/app/docs/assets/screenshots/demo.$extension" -Value $version -Encoding ascii
        }
        & "$fixture/scripts/sync-from-app.ps1" -AppRepoPath "$fixture/app"
        foreach ($extension in 'png','jpg') {
            if ((Get-Content "$fixture/assets/screenshots/demo.$extension") -ne $version) {
                throw "Screenshot sync skipped $extension for $version"
            }
        }
        $page = Get-Content "$fixture/download/index.html" -Raw
        if (($pilot.Value -join '') -cne ([regex]::Matches($page, $pilotPattern).Value -join '')) {
            throw "Stable sync modified pilot"
        }
        foreach ($os in 'Windows','macOS') {
            $zip = "BasisTrace-$os-v$version.zip"
            if ([regex]::Matches($page, [regex]::Escape($zip)).Count -ne 4) {
                throw "Check package link, checksum, filename and command for $zip"
            }
        }
        $originalAdvisory = [regex]::Match($original, '(?s)<aside class="import-advisory".*?</aside>').Value
        $updatedAdvisory = [regex]::Match($page, '(?s)<aside class="import-advisory".*?</aside>').Value
        if (-not $originalAdvisory -or $originalAdvisory -cne $updatedAdvisory) {
            throw "Stable sync must preserve historical import advisory verbatim for $version"
        }
        $stableSection = [regex]::Match($page, '(?s)<section class="release-options stable".*?</section>').Value
        if (-not $stableSection.Contains('<code>BasisTrace.exe</code>') -or -not $stableSection.Contains('<code>BasisTrace.app</code>')) {
            throw "Stable section must use BasisTrace.exe and BasisTrace.app for $version"
        }
        if ($stableSection.Contains('56754f492cbbc3a43f2e83840120911e11ab009eceb0353ba2f0a0d31491b061') -or
            $stableSection.Contains('6ca8013c5cb1bea36529f7c4ee57f296c79e242ebdc0a486832a7a30860edbce')) {
            throw "Stable section must clear stale inline SHA-256 digest for $version"
        }
        if (!$page.Contains("Stable $version") -or !$page.Contains("/blob/v$version/docs/user-walkthrough.md")) {
            throw "Stable release selection and walkthrough must match"
        }
    }
} finally {
    if ((Split-Path $fixture -Leaf) -match '^gainz-release-[0-9a-f-]{36}$' -and
        (Split-Path $fixture) -eq [IO.Path]::GetTempPath().TrimEnd('\')) {
        Remove-Item -LiteralPath $fixture -Recurse -Force
    }
}
