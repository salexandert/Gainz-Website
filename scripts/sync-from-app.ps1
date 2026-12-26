param(
    [string]$AppRepoPath = "..\BasisTrace"
)

$ErrorActionPreference = "Stop"

$repoRoot = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot "..")).Path
$resolvedApp = (Resolve-Path -LiteralPath $AppRepoPath).Path
$versionPath = Join-Path $resolvedApp "VERSION"
$screenshotSource = Join-Path $resolvedApp "docs\assets\screenshots"
$screenshotDestination = Join-Path $repoRoot "assets\screenshots"
$downloadSource = Join-Path $resolvedApp "docs\assets\downloads"
$downloadDestination = Join-Path $repoRoot "assets\downloads"
$sampleMetadataSource = Join-Path $downloadSource "gainz-synthetic-audit-packet-sample.json"

if (-not (Test-Path -LiteralPath $versionPath)) {
    throw "VERSION file not found: $versionPath"
}

$version = (Get-Content -LiteralPath $versionPath -Raw).Trim()
if ($version -notmatch '^\d+\.\d+\.\d+(-[0-9A-Za-z.-]+)?$') {
    throw "Unexpected BasisTrace VERSION value: $version"
}

# A preview can illustrate the pilot without replacing the stable release fixture.
$pilotSource = Join-Path $resolvedApp "docs\assets\pilot"
$pilotMetadata = Join-Path $pilotSource "gainz-synthetic-audit-packet-sample.json"
if (Test-Path -LiteralPath $pilotMetadata) {
    $pilot = Get-Content -LiteralPath $pilotMetadata -Raw | ConvertFrom-Json
    if ([version]$pilot.version -gt [version]($version.Split('-')[0])) {
        $pilotZip = Join-Path $pilotSource "gainz-synthetic-audit-packet-sample.zip"
        if ((Get-FileHash -Algorithm SHA256 -LiteralPath $pilotZip).Hash -ne $pilot.sha256) {
            throw "Pilot sample checksum mismatch."
        }
        $downloadSource = $pilotSource
        $sampleMetadataSource = $pilotMetadata
    }
}

function Write-Utf8NoBom {
    param(
        [string]$Path,
        [string]$Content
    )

    $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText($Path, $Content, $utf8NoBom)
}

function Update-WebsiteFile {
    param(
        [string]$RelativePath,
        [scriptblock]$Updater
    )

    $path = Join-Path $repoRoot $RelativePath
    if (-not (Test-Path -LiteralPath $path)) {
        throw "Website file not found: $path"
    }

    $original = Get-Content -LiteralPath $path -Raw
    $updated = & $Updater $original
    if ($updated -ne $original) {
        Write-Utf8NoBom -Path $path -Content $updated
        Write-Host "Updated $RelativePath"
    }
}

function Update-VersionText {
    param([string]$Text)

    $semver = '\d+\.\d+\.\d+(?:-[0-9A-Za-z.-]+)?'
    $updated = $Text
    $updated = [regex]::Replace($updated, '("softwareVersion":\s*")[^"]+(")', {
        param($match)
        $match.Groups[1].Value + $version + $match.Groups[2].Value
    })
    $updated = [regex]::Replace($updated, "(Latest release\s+)$semver", {
        param($match)
        $match.Groups[1].Value + $version
    })
    $updated = [regex]::Replace($updated, "(Version\s+)$semver", {
        param($match)
        $match.Groups[1].Value + $version
    })
    $updated = [regex]::Replace($updated, "((?:BasisTrace|Gainz)\s+)$semver", {
        param($match)
        $match.Groups[1].Value + $version
    })

    return $updated
}

if (-not (Test-Path -LiteralPath $screenshotSource)) {
    throw "Screenshot source not found: $screenshotSource"
}

if (-not (Test-Path -LiteralPath $screenshotDestination)) {
    New-Item -ItemType Directory -Path $screenshotDestination | Out-Null
}

$screenshots = Get-ChildItem -LiteralPath $screenshotSource -File | Where-Object { $_.Extension -in '.png', '.jpg' }
if ($screenshots.Count -eq 0) {
    Write-Warning "No screenshots found in $screenshotSource"
} else {
    foreach ($screenshot in $screenshots) {
        Copy-Item -LiteralPath $screenshot.FullName -Destination $screenshotDestination -Force
    }
    Write-Host "Copied screenshots from $screenshotSource"
}

if (Test-Path -LiteralPath $downloadSource) {
    if (-not (Test-Path -LiteralPath $downloadDestination)) {
        New-Item -ItemType Directory -Path $downloadDestination | Out-Null
    }

    $downloads = Get-ChildItem -LiteralPath $downloadSource -File -Filter "gainz-synthetic-audit-packet-sample.*" |
        Where-Object { $_.Extension -in '.json', '.zip' }
    foreach ($download in $downloads) {
        Copy-Item -LiteralPath $download.FullName -Destination $downloadDestination -Force
    }
    Write-Host "Copied sample downloads from $downloadSource"
}

$htmlFiles = @(
    "index.html",
    "download\index.html",
    "sample-packet\index.html"
)

foreach ($htmlFile in $htmlFiles) {
    Update-WebsiteFile -RelativePath $htmlFile -Updater {
        param($text)
        # Preserve historical import advisories verbatim so old version warnings are never rewritten to the new release.
        $advisoryPattern = '(?s)<aside class="import-advisory".*?</aside>'
        $advisoryPlaceholder = '<!--__BASISTRACE_IMPORT_ADVISORY_PLACEHOLDER__-->'
        $advisoryMatch = [regex]::Match($text, $advisoryPattern)
        $workingText = if ($advisoryMatch.Success) { $text.Replace($advisoryMatch.Value, $advisoryPlaceholder) } else { $text }
        $updated = Update-VersionText -Text $workingText
        if ($advisoryMatch.Success) {
            $updated = $updated.Replace($advisoryPlaceholder, $advisoryMatch.Value)
        }
        if ($htmlFile -eq "index.html") {
            $packagePrefix = if ([version]($version.Split('-')[0]) -ge [version]'0.2.52') { 'BasisTrace' } else { 'Gainz' }
            $updated = [regex]::Replace($updated, '("downloadUrl":\s*"https://github\.com/salexandert/BasisTrace/releases/latest/download/)(?:Gainz|BasisTrace)(-Windows\.zip")', {
                param($match)
                $match.Groups[1].Value + $packagePrefix + $match.Groups[2].Value
            })
        }
        if ($htmlFile -eq "download\index.html") {
            $packagePrefix = if ([version]($version.Split('-')[0]) -ge [version]'0.2.52') { 'BasisTrace' } else { 'Gainz' }
            $exeName = "$packagePrefix.exe"
            $appName = "$packagePrefix.app"
            $existingStableMatch = [regex]::Match($updated, '<label id="stable-label"[^>]*>Stable\s+([^<]+)</label>')
            $stableVersionChanged = (-not $existingStableMatch.Success) -or ($existingStableMatch.Groups[1].Value.Trim() -ne $version)
            # Keep metadata description in sync with the new stable version.
            $updated = [regex]::Replace($updated, '(Compare stable\s+)\d+\.\d+\.\d+(?:-[0-9A-Za-z.-]+)?', {
                param($match)
                $match.Groups[1].Value + $version
            })
            # Only update the stable panel. Pilot filenames and older advisories stay pinned.
            $updated = [regex]::Replace($updated, '(?s)<label id="stable-label".*?</label>|<section class="release-options stable".*?</section>', {
                param($match)
                $section = $match.Value
                $section = $section -replace '\d+\.\d+\.\d+(?:-[0-9A-Za-z.-]+)?', $version
                $section = [regex]::Replace($section, '(?:Gainz|BasisTrace)-(Windows|macOS)-v[^"<>\s]+?(\.zip(?:\.sha256)?)', {
                    param($m)
                    "$packagePrefix-$($m.Groups[1].Value)-v$version$($m.Groups[2].Value)"
                })
                $section = [regex]::Replace($section, '<code>(?:Gainz|BasisTrace)\.exe</code>', "<code>$exeName</code>")
                $section = [regex]::Replace($section, '<code>(?:Gainz|BasisTrace)\.app</code>', "<code>$appName</code>")
                if ($stableVersionChanged) {
                    # Remove any stale inline SHA-256 digest when stable version changes; the .sha256 link remains authoritative.
                    $section = [regex]::Replace($section, '\r?\n[ \t]*<p class="sha256-digest">.*?</p>', '')
                }
                $section
            })
            $updated = $updated -replace 'BasisTrace/blob/v[\d.]+/docs/user-walkthrough.md', "BasisTrace/blob/v$version/docs/user-walkthrough.md"
            $updated = [regex]::Replace($updated, '(https://github\.com/salexandert/BasisTrace/releases/download/)v[^/"]+/(?:Gainz|BasisTrace)-(Windows|macOS)-v[^"]+?(\.zip(?:\.sha256)?)"', {
                param($match)
                "$($match.Groups[1].Value)v$version/$packagePrefix-$($match.Groups[2].Value)-v$version$($match.Groups[3].Value)`""
            })
            $updated = [regex]::Replace($updated, '(https://github\.com/salexandert/BasisTrace/releases/tag/)v[^"]+"', {
                param($match)
                "$($match.Groups[1].Value)v$version`""
            })
        }
        $updated
    }
}

$sampleZipPath = Join-Path $downloadDestination "gainz-synthetic-audit-packet-sample.zip"
if (Test-Path -LiteralPath $sampleZipPath) {
    $sampleHash = (Get-FileHash -Algorithm SHA256 -LiteralPath $sampleZipPath).Hash.ToLowerInvariant()
    $sampleGeneratedDate = $null
    $sampleVersion = $version
    if (Test-Path -LiteralPath $sampleMetadataSource) {
        $sampleMetadata = Get-Content -LiteralPath $sampleMetadataSource -Raw | ConvertFrom-Json
        if ($sampleMetadata.sha256 -and $sampleMetadata.sha256.ToLowerInvariant() -ne $sampleHash) {
            throw "Synthetic sample metadata checksum does not match the ZIP."
        }
        if ($sampleMetadata.version) {
            if (-not $sampleMetadata.sha256 -or $sampleMetadata.version -notmatch '^\d+\.\d+\.\d+(-[0-9A-Za-z.-]+)?$') {
                throw "Versioned sample requires a valid version and matching checksum."
            }
            $sampleVersion = $sampleMetadata.version
        }
        if ($sampleMetadata.generated_date) {
            $sampleGeneratedDate = [datetime]::ParseExact(
                $sampleMetadata.generated_date,
                "yyyy-MM-dd",
                [System.Globalization.CultureInfo]::InvariantCulture
            ).ToString("MMMM d, yyyy", [System.Globalization.CultureInfo]::InvariantCulture)
        }
    }
    Update-WebsiteFile -RelativePath "sample-packet\index.html" -Updater {
        param($text)
        $text = $text -replace '(?:BasisTrace|Gainz) \d+\.\d+\.\d+(?:-[0-9A-Za-z.-]+)? format', "BasisTrace $sampleVersion format"
        $updated = [regex]::Replace($text, '(<span>SHA-256</span>\s*<code>)[0-9a-fA-F]{64}(</code>)', {
            param($match)
            $match.Groups[1].Value + $sampleHash + $match.Groups[2].Value
        })
        if ($sampleGeneratedDate) {
            $updated = [regex]::Replace($updated, 'Generated\s+[A-Z][a-z]+\s+\d{1,2},\s+\d{4}', "Generated $sampleGeneratedDate")
        }
        $updated
    }
}

Write-Host "Website sync complete for BasisTrace $version"
