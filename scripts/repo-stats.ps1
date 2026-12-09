param(
    [string]$Repo = 'yangyyc123/phigros-integrated-box',
    [switch]$Json
)

$ErrorActionPreference = 'Stop'

# Resolve gh: prefer PATH, fall back to the bundled portable copy.
$root = Split-Path -Parent $PSScriptRoot
$gh = $null
$cmd = Get-Command gh -ErrorAction SilentlyContinue
if ($cmd) {
    $gh = $cmd.Source
} else {
    $candidate = Join-Path $root '.toolchain\gh\gh.exe'
    if (Test-Path $candidate) { $gh = $candidate }
}
if (-not $gh) {
    throw 'gh CLI not found. Install GitHub CLI or add the portable copy to .toolchain\gh.'
}

# Reuse the portable gh credentials when GH_CONFIG_DIR is not set.
if (-not $env:GH_CONFIG_DIR) {
    $configDir = Join-Path $root '.toolchain\appdata\Roaming\GitHub CLI'
    if (Test-Path (Join-Path $configDir 'hosts.yml')) {
        $env:GH_CONFIG_DIR = $configDir
    }
}

function Invoke-GhJson {
    param([string[]]$CommandArgs)
    $output = & $gh @CommandArgs 2>$null
    if ($LASTEXITCODE -ne 0 -or [string]::IsNullOrWhiteSpace($output)) {
        return $null
    }
    return $output | ConvertFrom-Json
}

$repoInfo = Invoke-GhJson @('repo', 'view', $Repo, '--json', 'stargazerCount,watchers,forkCount,createdAt,pushedAt,diskUsage')
if ($null -eq $repoInfo) {
    throw "Unable to read repository $Repo (is gh logged in?)"
}

$views = Invoke-GhJson @('api', "repos/$Repo/traffic/views")
$clones = Invoke-GhJson @('api', "repos/$Repo/traffic/clones")
$releases = Invoke-GhJson @('api', "repos/$Repo/releases")

$releaseRows = @()
$totalWindows = 0
$totalApk = 0
if ($releases) {
    foreach ($release in $releases) {
        $win = 0
        $apk = 0
        foreach ($asset in $release.assets) {
            if ($asset.name -match '\.zip$') { $win += [int]$asset.download_count }
            if ($asset.name -match '\.apk$') { $apk += [int]$asset.download_count }
        }
        $totalWindows += $win
        $totalApk += $apk
        $releaseRows += [pscustomobject]@{
            tag = $release.tag_name
            windows = $win
            apk = $apk
            released = $release.published_at
        }
    }
}

$dailyViews = @()
if ($views) {
    foreach ($day in $views.views) {
        if ($day.count -gt 0) {
            $dailyViews += [pscustomobject]@{
                date = ([datetime]$day.timestamp).ToString('MM-dd')
                count = [int]$day.count
                unique = [int]$day.uniques
            }
        }
    }
}

$result = [pscustomobject]@{
    repo = $Repo
    stars = [int]$repoInfo.stargazerCount
    watchers = if ($repoInfo.watchers) { [int]$repoInfo.watchers.totalCount } else { 0 }
    forks = [int]$repoInfo.forkCount
    sizeKb = [int]$repoInfo.diskUsage
    createdAt = $repoInfo.createdAt
    pushedAt = $repoInfo.pushedAt
    views = [pscustomobject]@{
        count = if ($views) { [int]$views.count } else { 0 }
        unique = if ($views) { [int]$views.uniques } else { 0 }
        daily = $dailyViews
    }
    clones = [pscustomobject]@{
        count = if ($clones) { [int]$clones.count } else { 0 }
        unique = if ($clones) { [int]$clones.uniques } else { 0 }
    }
    releases = $releaseRows
    totalWindows = $totalWindows
    totalApk = $totalApk
}

if ($Json) {
    $result | ConvertTo-Json -Depth 6
    return
}

Write-Output "=============================================="
Write-Output " Repo: $($result.repo)"
Write-Output "=============================================="
Write-Output " Stars:      $($result.stars)"
Write-Output " Watchers:   $($result.watchers)"
Write-Output " Forks:      $($result.forks)"
Write-Output " Size:       $($result.sizeKb) KB"
Write-Output " Created:    $($result.createdAt)"
Write-Output " Last push:  $($result.pushedAt)"
Write-Output ""
Write-Output " Traffic (last 14 days)"
Write-Output "   Views:    $($result.views.count) (unique $($result.views.unique))"
Write-Output "   Clones:   $($result.clones.count) (unique $($result.clones.unique))"
if ($dailyViews.Count -gt 0) {
    Write-Output "   Daily views:"
    foreach ($day in $dailyViews) {
        Write-Output "     $($day.date): $($day.count) (unique $($day.unique))"
    }
}
Write-Output ""
Write-Output " Releases"
if ($releaseRows.Count -eq 0) {
    Write-Output "   (none)"
} else {
    foreach ($row in $releaseRows) {
        Write-Output ("   {0,-10} windows={1,-3} apk={2,-3} ({3})" -f $row.tag, $row.windows, $row.apk, $row.released)
    }
}
Write-Output "   Total downloads: windows=$totalWindows, apk=$totalApk"
Write-Output "=============================================="

