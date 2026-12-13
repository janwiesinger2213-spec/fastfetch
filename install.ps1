& {
    function Find-Fastfetch {
        if (Get-Command fastfetch.exe -CommandType Application -ErrorAction SilentlyContinue) { return $true }
        foreach ($scope in 'Machine','User') {
            foreach ($dir in ([Environment]::GetEnvironmentVariable('Path', $scope) -split ';')) {
                $dir = $dir.Trim().Trim('"')
                if ($dir -and (Test-Path -LiteralPath "$dir\fastfetch.exe" -PathType Leaf)) {
                    $env:Path += ";$dir"
                    return $true
                }
            }
        }
        return $false
    }
    if (-not (Find-Fastfetch)) {
        if (-not (Get-Command winget.exe -ErrorAction SilentlyContinue)) {
            throw 'Install App Installer from Microsoft Store, then try again.'
        }
        winget.exe install --id Fastfetch-cli.Fastfetch --exact --source winget --accept-source-agreements --accept-package-agreements
        if ($LASTEXITCODE -ne 0) { throw "WinGet failed ($LASTEXITCODE)." }
        if (-not (Find-Fastfetch)) { throw 'Fastfetch was not found. Restart your terminal and try fastfetch.' }
    }
    fastfetch.exe
}
