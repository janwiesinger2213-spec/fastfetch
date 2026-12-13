& {
    if (-not (Get-Command fastfetch.exe -ErrorAction SilentlyContinue)) {
        if (-not (Get-Command winget.exe -ErrorAction SilentlyContinue)) {
            throw 'Install App Installer from Microsoft Store, then try again.'
        }
        winget.exe install --id Fastfetch-cli.Fastfetch --exact --source winget --accept-source-agreements --accept-package-agreements
        if ($LASTEXITCODE -ne 0) { throw "WinGet failed ($LASTEXITCODE)." }
    }
    if (Get-Command fastfetch.exe -ErrorAction SilentlyContinue) { fastfetch.exe }
    else { Write-Host 'Open a new terminal and run fastfetch.' }
}
