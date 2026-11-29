<#
  YT Guard - removes every policy that apply.ps1 wrote (needs Administrator).
  Run remove.cmd, or from an Administrator PowerShell:  .\remove.ps1
#>
$ErrorActionPreference = 'Stop'

$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
           ).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Write-Host 'Please run this as Administrator (or double-click remove.cmd).' -ForegroundColor Red
    Read-Host 'Press Enter to close' | Out-Null
    exit 1
}

$targets = @(
    @{ Key = 'HKLM:\SOFTWARE\Policies\Google\Chrome';       Values = @('IncognitoModeAvailability', 'BrowserGuestModeEnabled', 'BrowserAddPersonEnabled') },
    @{ Key = 'HKLM:\SOFTWARE\Policies\BraveSoftware\Brave'; Values = @('IncognitoModeAvailability', 'BrowserGuestModeEnabled', 'BrowserAddPersonEnabled', 'TorDisabled') },
    @{ Key = 'HKLM:\SOFTWARE\Policies\Microsoft\Edge';      Values = @('InPrivateModeAvailability', 'BrowserGuestModeEnabled', 'BrowserAddProfileEnabled') }
)

foreach ($t in $targets) {
    if (-not (Test-Path $t.Key)) { continue }
    foreach ($sub in @('URLBlocklist', 'URLAllowlist')) {
        $p = Join-Path $t.Key $sub
        if (Test-Path $p) { Remove-Item -Path $p -Recurse -Force }
    }
    foreach ($v in $t.Values) {
        Remove-ItemProperty -Path $t.Key -Name $v -ErrorAction SilentlyContinue
    }
    Write-Host "Removed YT Guard policies from $($t.Key)" -ForegroundColor Green
}

Write-Host 'Done. Restart the browser. You can now remove the YT Guard extension too.' -ForegroundColor Cyan
Read-Host 'Press Enter to close' | Out-Null
