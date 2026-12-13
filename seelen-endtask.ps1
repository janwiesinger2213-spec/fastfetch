& {
    $ErrorActionPreference = 'Stop'
    $file = Join-Path $env:APPDATA 'com.seelen.seelen-ui\settings.json'
    if (!(Test-Path -LiteralPath $file)) { throw 'Start Seelen UI once before running this installer.' }
    $utf8 = New-Object System.Text.UTF8Encoding($false)
    $raw = [IO.File]::ReadAllText($file, $utf8)
    $dock = ($raw | ConvertFrom-Json).byWidget.'@seelen/weg'
    $pattern = '("showEndTask"\s*:\s*)false\b'
    if ($dock.showEndTask -eq $true) { Write-Host 'Seelen End Task is already enabled.'; return }
    if ($dock.showEndTask -isnot [bool] -or [regex]::Matches($raw, $pattern).Count -ne 1) {
        throw 'Unsupported Seelen settings. No changes made.'
    }
    $new = [regex]::Replace($raw, $pattern, '$1true')
    if (($new | ConvertFrom-Json).byWidget.'@seelen/weg'.showEndTask -ne $true) { throw 'Validation failed.' }
    $tmp = "$file.$([guid]::NewGuid()).tmp"
    $backup = "$file.$(Get-Date -Format yyyyMMdd-HHmmssfff).bak"
    if ([IO.File]::ReadAllText($file, $utf8) -cne $raw) { throw 'Settings changed. Retry.' }
    [IO.File]::WriteAllText($tmp, $new, $utf8)
    [IO.File]::Replace($tmp, $file, $backup)
    Write-Host "Enabled Seelen End Task. Backup: $backup"
    $app = Get-Process -Name seelen-ui -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($app) {
        $cli = Join-Path $env:ProgramFiles 'Seelen\Seelen UI\slu.exe'
        if ((Test-Path -LiteralPath $cli) -and $app.Path -eq (Join-Path $env:ProgramFiles 'Seelen\Seelen UI\seelen-ui.exe')) {
            & $cli restart
            if ($LASTEXITCODE -eq 0) { return }
        }
        Write-Host 'Restart Seelen UI to apply the change.'
    }
}
