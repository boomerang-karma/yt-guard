<#
  YT Guard - applies whitelist.txt to Chrome, Edge and Brave on Windows.

  What it does:
    1. Reads whitelist.txt (next to this script).
    2. Writes browser policies (HKLM, needs Administrator):
         - block youtube.com / youtu.be / youtube-nocookie.com
         - allow only the whitelisted videos, playlists and channels
         - disable Incognito / InPrivate, Guest mode and adding new profiles
           (so the block can't be skipped with a private window)
    3. Copies whitelist.txt into .\extension so the YT Guard extension uses
       the same list (the extension catches in-page clicks that policies miss).

  Usage (from an Administrator PowerShell, or just double-click apply.cmd):
    .\apply.ps1            apply the whitelist
    .\apply.ps1 -Lock      also block chrome://extensions and edge://extensions
                           so the extension can't be switched off on impulse
    .\apply.ps1 -DryRun    only print what would be written
#>
param(
    [switch]$Lock,
    [switch]$DryRun
)

$ErrorActionPreference = 'Stop'
$root      = $PSScriptRoot
$wlPath    = Join-Path $root 'whitelist.txt'
$extDir    = Join-Path $root 'extension'

function Finish([int]$code) {
    if (-not $DryRun) { Read-Host 'Press Enter to close' | Out-Null }
    exit $code
}

if (-not (Test-Path $wlPath)) {
    Write-Host "whitelist.txt not found at $wlPath" -ForegroundColor Red
    Finish 1
}

if (-not $DryRun) {
    $isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
               ).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    if (-not $isAdmin) {
        Write-Host 'Please run this as Administrator (or double-click apply.cmd).' -ForegroundColor Red
        Finish 1
    }
}

# ---------------------------------------------------------------- parse ----

function Get-QueryValue([string]$query, [string]$name) {
    $m = [regex]::Match($query, "(?:^|[?&])$name=([^&#]+)")
    if ($m.Success) { return [uri]::UnescapeDataString($m.Groups[1].Value) }
    return $null
}

# Returns @{ Type = 'video'|'playlist'|'channel'; Id = '...' } or $null
function ConvertTo-Entry([string]$text) {
    $u = $text
    if ($u -notmatch '^[a-zA-Z][a-zA-Z0-9+.-]*://') { $u = 'https://' + $u }
    try { $uri = [uri]$u } catch { return $null }

    $hostName = $uri.Host.ToLower()
    $parts = @($uri.AbsolutePath.Split('/') | Where-Object { $_ -ne '' })
    $query = $uri.Query

    if ($hostName -eq 'youtu.be') {
        if ($parts.Count -ge 1) { return @{ Type = 'video'; Id = $parts[0] } }
        return $null
    }
    if (-not ($hostName -eq 'youtube.com' -or $hostName.EndsWith('.youtube.com'))) { return $null }
    if ($parts.Count -eq 0) { return $null }

    $first = $parts[0].ToLower()
    if ($first -eq 'watch') {
        $v = Get-QueryValue $query 'v'
        if ($v) { return @{ Type = 'video'; Id = $v } }
        $l = Get-QueryValue $query 'list'
        if ($l) { return @{ Type = 'playlist'; Id = $l } }
        return $null
    }
    if (@('shorts', 'embed', 'live', 'v') -contains $first -and $parts.Count -ge 2) {
        return @{ Type = 'video'; Id = $parts[1] }
    }
    if ($first -eq 'playlist') {
        $l = Get-QueryValue $query 'list'
        if ($l) { return @{ Type = 'playlist'; Id = $l } }
        return $null
    }
    if ($first.StartsWith('@')) {
        return @{ Type = 'channel'; Id = [uri]::UnescapeDataString($parts[0]).ToLower() }
    }
    if ($first -eq 'channel' -and $parts.Count -ge 2) {
        return @{ Type = 'channel'; Id = 'channel/' + $parts[1] }
    }
    if (@('c', 'user') -contains $first -and $parts.Count -ge 2) {
        return @{ Type = 'channel'; Id = $first + '/' + $parts[1].ToLower() }
    }
    return $null
}

$allow   = New-Object System.Collections.Generic.List[string]
$block   = New-Object System.Collections.Generic.List[string]
$counts  = @{ video = 0; playlist = 0; channel = 0 }
$badLines = @()

foreach ($block0 in @('youtube.com', 'youtu.be', 'youtube-nocookie.com')) { $block.Add($block0) }

$lineNo = 0
foreach ($raw in Get-Content -LiteralPath $wlPath -Encoding UTF8) {
    $lineNo++
    $line = $raw.Trim()
    if ($line -eq '' -or $line.StartsWith('#')) { continue }
    $url = ($line -split '\s+')[0]
    $e = ConvertTo-Entry $url
    if (-not $e) { $badLines += "  line ${lineNo}: $line"; continue }
    $counts[$e.Type]++
    switch ($e.Type) {
        'video' {
            $allow.Add("youtube.com/watch?v=$($e.Id)")
            $allow.Add("youtube.com/shorts/$($e.Id)")
            $allow.Add("youtube.com/embed/$($e.Id)")
            $allow.Add("youtube.com/live/$($e.Id)")
            $allow.Add("youtu.be/$($e.Id)")
        }
        'playlist' {
            $allow.Add("youtube.com/playlist?list=$($e.Id)")
            $allow.Add("youtube.com/watch?list=$($e.Id)")
        }
        'channel' {
            $allow.Add("youtube.com/$($e.Id)")
            # Shorts tab of an allowed channel stays blocked (longer path = more specific = wins)
            $block.Add("youtube.com/$($e.Id)/shorts")
        }
    }
}

if ($Lock) {
    $lockChrome = @('chrome://extensions', 'brave://extensions')
    $lockEdge   = @('edge://extensions')
} else {
    $lockChrome = @()
    $lockEdge   = @()
}

$allow = @($allow | Select-Object -Unique)
$block = @($block | Select-Object -Unique)

Write-Host ''
Write-Host "Whitelist: $($counts.video) video(s), $($counts.playlist) playlist(s), $($counts.channel) channel(s)" -ForegroundColor Cyan
if ($badLines.Count -gt 0) {
    Write-Host 'Skipped lines that are not recognised YouTube URLs:' -ForegroundColor Yellow
    $badLines | ForEach-Object { Write-Host $_ -ForegroundColor Yellow }
}

# ------------------------------------------------------------- policies ----

$browsers = @(
    @{ Name = 'Chrome'; Key = 'HKLM:\SOFTWARE\Policies\Google\Chrome';      Lock = $lockChrome
       Dword = @{ IncognitoModeAvailability = 1; BrowserGuestModeEnabled = 0; BrowserAddPersonEnabled = 0 } },
    @{ Name = 'Brave';  Key = 'HKLM:\SOFTWARE\Policies\BraveSoftware\Brave'; Lock = $lockChrome
       Dword = @{ IncognitoModeAvailability = 1; BrowserGuestModeEnabled = 0; BrowserAddPersonEnabled = 0; TorDisabled = 1 } },
    @{ Name = 'Edge';   Key = 'HKLM:\SOFTWARE\Policies\Microsoft\Edge';      Lock = $lockEdge
       Dword = @{ InPrivateModeAvailability = 1; BrowserGuestModeEnabled = 0; BrowserAddProfileEnabled = 0 } }
)

function Set-ListPolicy([string]$key, [string]$name, [string[]]$values) {
    $sub = Join-Path $key $name
    if (Test-Path $sub) { Remove-Item -Path $sub -Recurse -Force }
    New-Item -Path $sub -Force | Out-Null
    $i = 1
    foreach ($v in $values) {
        New-ItemProperty -Path $sub -Name "$i" -Value $v -PropertyType String -Force | Out-Null
        $i++
    }
}

foreach ($b in $browsers) {
    $bl = @($block) + @($b.Lock)
    if ($DryRun) {
        Write-Host ''
        Write-Host "[$($b.Name)] $($b.Key)" -ForegroundColor Green
        Write-Host '  URLBlocklist:'; $bl    | ForEach-Object { Write-Host "    $_" }
        Write-Host '  URLAllowlist:'; $allow | ForEach-Object { Write-Host "    $_" }
        $b.Dword.GetEnumerator() | ForEach-Object { Write-Host "  $($_.Key) = $($_.Value)" }
        continue
    }
    New-Item -Path $b.Key -Force | Out-Null
    Set-ListPolicy $b.Key 'URLBlocklist' $bl
    Set-ListPolicy $b.Key 'URLAllowlist' $allow
    foreach ($d in $b.Dword.GetEnumerator()) {
        New-ItemProperty -Path $b.Key -Name $d.Key -Value $d.Value -PropertyType DWord -Force | Out-Null
    }
    Write-Host "Applied policies for $($b.Name)" -ForegroundColor Green
}

# ------------------------------------------------------- extension copy ----

if (-not $DryRun) {
    if (Test-Path $extDir) {
        Copy-Item -LiteralPath $wlPath -Destination (Join-Path $extDir 'whitelist.txt') -Force
        Write-Host 'Copied whitelist.txt into the extension folder' -ForegroundColor Green
    } else {
        Write-Host "Extension folder not found at $extDir - skipped copying" -ForegroundColor Yellow
    }
    Write-Host ''
    Write-Host 'Done. Fully close and reopen the browser (or open chrome://policy and click "Reload policies").' -ForegroundColor Cyan
    if ($Lock) { Write-Host 'Lock is ON: the extensions page is blocked. Run apply.cmd without -Lock to unlock.' -ForegroundColor Cyan }
}

Finish 0
