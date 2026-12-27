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
    $currentStable = [regex]::Match($original, '<label id="stable-label"[^>]*>Stable\s+([^<]+)</label>').Groups[1].Value.Trim()
    if (-not $currentStable) { throw "Missing current stable version label" }
    # Same-version sync must preserve verified inline SHA-256 digests.
    Set-Content "$fixture/app/VERSION" -Value $currentStable -Encoding ascii
    Set-Content "$fixture/app/docs/assets/screenshots/demo.png" -Value $currentStable -Encoding ascii
    Set-Content "$fixture/app/docs/assets/screenshots/demo.jpg" -Value $currentStable -Encoding ascii
    & "$fixture/scripts/sync-from-app.ps1" -AppRepoPath "$fixture/app"
    $samePage = Get-Content "$fixture/download/index.html" -Raw
    $sameStable = [regex]::Match($samePage, '(?s)<section class="release-options stable".*?</section>').Value
    foreach ($digest in '027fc72827c865766f2e62433f564f6f44dc17788a1dafb66e367bfde098f671', '253639a9faf9358e626f264b8bb0ef24e19ff99d891d1d78345a9b4f76b48a29') {
        if (-not $sameStable.Contains($digest)) {
            throw "Same-version sync must preserve inline SHA-256 digest $digest for $currentStable"
        }
    }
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
        $homePage = Get-Content "$fixture/index.html" -Raw
        if (-not $homePage.Contains('"downloadUrl": "https://github.com/salexandert/BasisTrace/releases/latest/download/BasisTrace-Windows.zip"')) {
            throw "index.html downloadUrl must point to BasisTrace-Windows.zip for $version"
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
            $stableSection.Contains('6ca8013c5cb1bea36529f7c4ee57f296c79e242ebdc0a486832a7a30860edbce') -or
            $stableSection.Contains('d33e01069653eb1675f6d810ec114cef5d8b9e20b504a91875773ffcddc17368') -or
            $stableSection.Contains('286e4a39a4d627c57758a895344dafaa89d1d454658f2b58c30467cd363b9c32') -or
            $stableSection.Contains('6b05d682d654eb78f0670cfc208cbbf9f83a144febf9d2ec4c33864694af722c') -or
            $stableSection.Contains('9e9c85d6ae4390cde74c71dcd47a2346d4bd9a3778f4a05204dc76d1417a71cb') -or
            $stableSection.Contains('19db7d262831d41a8da710b805c87758d30ad7bd00d4d138905acc4334576df6') -or
            $stableSection.Contains('855ffa1fd9a6748659d0a9a3f4fe42b27275bbc8b8f3806639905493bd0b958f') -or
            $stableSection.Contains('027fc72827c865766f2e62433f564f6f44dc17788a1dafb66e367bfde098f671') -or
            $stableSection.Contains('253639a9faf9358e626f264b8bb0ef24e19ff99d891d1d78345a9b4f76b48a29')) {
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
