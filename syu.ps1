& {
    $ErrorActionPreference = 'Stop'
    if (-not (Get-Command winget.exe -CommandType Application -ErrorAction SilentlyContinue)) {
        throw 'Install App Installer from Microsoft Store first.'
    }
    $bin = Join-Path $env:USERPROFILE '.local\bin'
    $file = Join-Path $bin 'pacman.cmd'
    $wrapper = @'
@echo off
rem Fastfetch Windows WinGet shortcut
if not "%~2"=="" goto usage
if /I "%~1"=="-Syu" goto upgrade
:usage
echo Usage: pacman -Syu   (upgrade eligible apps via WinGet)
exit /b 2
:upgrade
winget.exe upgrade --all --scope user --disable-interactivity
exit /b %errorlevel%
'@
    $wrapper = $wrapper.Replace("`r`n", "`n").Replace("`n", "`r`n")
    $existing = Get-Command pacman -All -ErrorAction SilentlyContinue
    foreach ($cmd in $existing) {
        if ($cmd.Path -ne $file) { throw 'Another pacman command exists. Leaving it unchanged.' }
    }
    if (Test-Path -LiteralPath $file) {
        $current = ([string](Get-Content -LiteralPath $file -Raw)).Trim()
        $old = $wrapper.Replace(' --scope user --disable-interactivity', '').Trim()
        if ($current -ceq $old -or $current -ceq $old.Replace('if /I "%~1"', 'if "%~1"').Trim()) {
            $wrapper | Out-File -LiteralPath $file -Encoding ascii
        } elseif ($current -cne $wrapper.Trim()) {
            throw 'A different pacman.cmd exists. Leaving it unchanged.'
        }
    } else {
        [void][IO.Directory]::CreateDirectory($bin)
        $wrapper | Out-File -LiteralPath $file -NoClobber -Encoding ascii
    }
    $key = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey('Environment', $true)
    try {
        $raw = [string]$key.GetValue('Path', '', [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
        if ([Environment]::ExpandEnvironmentVariables($raw).Split(';') -notcontains $bin) {
            $kind = if ($raw) { $key.GetValueKind('Path') } else { [Microsoft.Win32.RegistryValueKind]::ExpandString }
            $key.SetValue('Path', ($raw.TrimEnd(';') + ';' + $bin).TrimStart(';'), $kind)
        }
    } finally { $key.Close() }
    if ($env:Path.Split(';') -notcontains $bin) { $env:Path += ";$bin" }
    Write-Host 'Ready. Run pacman -Syu to upgrade user-scope apps with WinGet.'
}
