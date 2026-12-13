# Windows Toolkit, adapted 2026-12-13 from https://github.com/34jp/win10
# Source revision 0f907a622446ffeb9511bb5cc1cd1d9c86755734. GPL-3.0, see LICENSE.
# Modified: inline WinGet package IDs, use official apps and settings for third-party actions.
& {
# Older Windows 10 builds may not use TLS 1.2 by default
try {
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
} catch { }

function Test-Admin {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($identity)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Test-Winget {
    return [bool](Get-Command winget -ErrorAction SilentlyContinue)
}


$Items = @(
    [pscustomobject]@{ Key = '0'; Label = 'Install Winget (App Installer in Microsoft Store)'; Package = ''; Link = 'ms-windows-store://pdp/?ProductId=9NBLGGH4NNS1' }
    [pscustomobject]@{ Key = '1'; Label = 'Remove Edge (open Installed apps)'; Package = ''; Link = 'ms-settings:appsfeatures' }
    [pscustomobject]@{ Key = '2'; Label = 'Activate Windows (open Activation settings)'; Package = ''; Link = 'ms-settings:activation' }
    [pscustomobject]@{ Key = '3'; Label = 'Optimize Windows 10 / 11 (open WinUtil website)'; Package = ''; Link = 'https://github.com/ChrisTitusTech/winutil' }
    [pscustomobject]@{ Key = '4'; Label = 'Install VLC'; Package = 'VideoLAN.VLC'; Link = '' }
    [pscustomobject]@{ Key = '5'; Label = 'Install Discord'; Package = 'Discord.Discord'; Link = '' }
    [pscustomobject]@{ Key = '6'; Label = 'Install Steam'; Package = 'Valve.Steam'; Link = '' }
    [pscustomobject]@{ Key = '7'; Label = 'Install Notepad++'; Package = 'Notepad++.Notepad++'; Link = '' }
    [pscustomobject]@{ Key = '8'; Label = 'Install Revo Uninstaller'; Package = 'RevoUninstaller.RevoUninstaller'; Link = '' }
    [pscustomobject]@{ Key = '9'; Label = 'Install Microsoft PowerToys'; Package = 'Microsoft.PowerToys'; Link = '' }
    [pscustomobject]@{ Key = '10'; Label = 'Install WingetUI'; Package = 'Devolutions.UniGetUI'; Link = '' }
    [pscustomobject]@{ Key = '11'; Label = 'Install Spotify (official)'; Package = 'Spotify.Spotify'; Link = '' }
    [pscustomobject]@{ Key = '12'; Label = 'Windows Defender (open Windows Security)'; Package = ''; Link = 'windowsdefender:' }
    [pscustomobject]@{ Key = '13'; Label = 'Install System Informer'; Package = 'WinsiderSS.SystemInformer'; Link = '' }
    [pscustomobject]@{ Key = '14'; Label = 'Install WinRAR (official trial)'; Package = 'RARLab.WinRAR'; Link = '' }
    [pscustomobject]@{ Key = '15'; Label = 'Install ExpressVPN'; Package = 'ExpressVPN.ExpressVPN'; Link = '' }
    [pscustomobject]@{ Key = '16'; Label = 'Install NordVPN'; Package = 'NordSecurity.NordVPN'; Link = '' }
    [pscustomobject]@{ Key = '17'; Label = 'Install Mullvad VPN'; Package = 'MullvadVPN.MullvadVPN'; Link = '' }
    [pscustomobject]@{ Key = '18'; Label = 'Install Malwarebytes'; Package = 'Malwarebytes.Malwarebytes'; Link = '' }
    [pscustomobject]@{ Key = '19'; Label = 'Install Malwarebytes AdwCleaner'; Package = 'Malwarebytes.AdwCleaner'; Link = '' }
)

function Show-Menu {
    Clear-Host
    Write-Host "=== Windows Toolkit ===" -ForegroundColor Cyan
    Write-Host ""

    if (Test-Admin) {
        Write-Host "Administrator: yes" -ForegroundColor Green
    } else {
        Write-Host "Administrator: no" -ForegroundColor Yellow
    }

    if (Test-Winget) {
        Write-Host "Winget: installed" -ForegroundColor Green
    } else {
        Write-Host "Winget: not found (use option 0)" -ForegroundColor Yellow
    }

    Write-Host ""
    foreach ($entry in $Items) {
        Write-Host ("{0,2}. {1}" -f $entry.Key, $entry.Label)
    }
    Write-Host ""
    Write-Host " Q. Exit" -ForegroundColor Red
    Write-Host ""
}


function Invoke-MenuItem {
    param($Item)
    try {
        if ($Item.Key -eq '0' -and (Test-Winget)) {
            Write-Host 'Winget is already installed. Nothing to do.' -ForegroundColor Green
        } elseif ($Item.Link) {
            Start-Process -FilePath $Item.Link -ErrorAction Stop
        } elseif (Test-Winget) {
            winget.exe install --exact --id $Item.Package --source winget
            if ($LASTEXITCODE -ne 0) { Write-Host "WinGet exit code: $LASTEXITCODE" -ForegroundColor Yellow }
        } else {
            Write-Host 'Install WinGet with option 0 first.' -ForegroundColor Yellow
        }
    } catch { Write-Host $_.Exception.Message -ForegroundColor Red }
}

$running = $true
while ($running) {
    Show-Menu
    $choice = "$(Read-Host 'Choose')".Trim()

    if ($choice -ieq "q") {
        $running = $false
        continue
    }

    $selected = $Items | Where-Object { $_.Key -eq $choice }

    if ($selected) {
        Invoke-MenuItem -Item $selected
        Read-Host "Press Enter to return to menu" | Out-Null
    } else {
        Write-Host "Invalid choice" -ForegroundColor Red
        Start-Sleep -Seconds 1
    }
}

Write-Host ""
Write-Host "Dev: 34jp" -ForegroundColor Cyan
Write-Host "Website: https://github.com/34jp" -ForegroundColor Cyan
Write-Host "Thanks for using https://github.com/34jp/win10" -ForegroundColor Cyan
Write-Host ""
}
