# Windows 11 Pro de-DE 26200.6584. For this Lexar/SanDisk PC only.
# No diskpart, partition deletion, unattended answer files or changes to boot order.
& {
    $ErrorActionPreference = 'Stop'
    $repo = 'janwiesinger2213-spec/win11-media'
    $tag = 'v26200.6584'
    $partHash = @(
        'A303727594CC62ADD14AB43584A56AE6D60D7511D5F403FEBAC68A50F816E7DE'
        '2726DF155AEDD4C1D922744F1C956F1ACEC5B524AC66FBC93D75370461080D44'
        'ECA31E2DDE5314595D1528EE2923F6C5FDCB6AD1FA2A86F5496967C50D825B7F'
        '0A7EDA8C3EE46EE0ABD9729B57BB26C4223C13D880323B777DEC2DF692E97F43'
    )
    function Check-DiskLayout {
        $system = Get-Partition -DriveLetter C
        $data = Get-Partition -DriveLetter W
        $os = Get-Disk -Number $system.DiskNumber
        $ssd = Get-Disk -Number $data.DiskNumber
        if ($env:SystemDrive -ne 'C:' -or !$system.IsBoot -or !$os.IsSystem -or
            $os.FriendlyName -ne 'Lexar SSD NQ790 1TB' -or $system.Size -ne 999193313280 -or
            $ssd.Number -eq $os.Number -or $ssd.IsBoot -or $ssd.IsSystem -or
            $ssd.FriendlyName -ne 'SanDisk SSD PLUS 480GB' -or (Get-Volume -DriveLetter W).FileSystem -ne 'NTFS') {
            throw 'Unexpected disks. Expected Windows on the 1 TB Lexar and W: on the 480 GB SanDisk.'
        }
        foreach ($v in (Get-Volume | Where-Object { $_.DriveLetter -and $_.DriveType -eq 'Removable' })) {
            if (Test-Path -LiteralPath "$($v.DriveLetter):\autounattend.xml") { throw 'Unplug the Windows USB before continuing.' }
        }
    }
    function Check-File($path,$hash) {
        if ((Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash -ne $hash) { throw "SHA-256 mismatch: $path" }
    }
    function Expand-Media($dir) {
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        $combined = Join-Path $dir 'image.zip'
        $out = [IO.File]::Open($combined,'CreateNew','Write','None')
        try {
            for ($i=1; $i -le 4; $i++) {
                $part = Join-Path $dir "Win11.zip.00$i"
                Check-File $part $partHash[$i-1]
                $stream = [IO.File]::OpenRead($part)
                try { $stream.CopyTo($out) } finally { $stream.Dispose() }
            }
        } finally { $out.Dispose() }
        Check-File $combined 'F458ADD4D9C02E2FCCF4AE84AE46C9609670C0A197F94B733C0E3F301329C9E5'
        $dest = Join-Path $dir 'Media'
        $null = New-Item -ItemType Directory -Path $dest
        $archive = [IO.Compression.ZipFile]::OpenRead($combined)
        try {
            foreach ($entry in $archive.Entries) {
                $name = $entry.FullName.Replace('\','/')
                if ($name -match '^(autounattend\.xml|setup\.exe|sources/\$OEM\$(/|$))') { continue }
                # This USB's original Microsoft SETUP.EXE was renamed to setup.dll by its creator.
                if ($name -eq 'setup.dll') { $name = 'setup.exe' }
                $path = [IO.Path]::GetFullPath([IO.Path]::Combine($dest,$name))
                if (!$path.StartsWith("$dest\",[StringComparison]::OrdinalIgnoreCase)) { throw 'Invalid archive path.' }
                if ($name.EndsWith('/')) { continue }
                $null = [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($path))
                [IO.Compression.ZipFileExtensions]::ExtractToFile($entry,$path,$false)
            }
        } finally { $archive.Dispose() }
        Check-File "$dest\sources\install.esd" 'AA03F446C5AE248053489910F69AD00F3AF30CB63B4745C3EFD436B835D22CD9'
        Check-File "$dest\setup.exe" '72A0BCAC2D4DE630AD094BFC312BD4431AA5C286C683DE7E0650C1675E5FC7C5'
        $sig = Get-AuthenticodeSignature "$dest\setup.exe"
        if ($sig.Status -ne 'Valid' -or $sig.SignerCertificate.Subject -notmatch 'O=Microsoft Corporation') { throw 'Windows Setup signature check failed.' }
        return $dest
    }
    $me = [Security.Principal.WindowsIdentity]::GetCurrent()
    if (![Environment]::Is64BitProcess -or !(New-Object Security.Principal.WindowsPrincipal($me)).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
        throw 'Use 64-bit PowerShell as administrator.'
    }
    Check-DiskLayout
    if ((Get-Volume -DriveLetter W).SizeRemaining -lt 16GB) { throw 'Need 16 GiB free on W:.' }
    $dir = 'W:\Win11-' + [guid]::NewGuid().ToString('N')
    $null = New-Item -ItemType Directory -Path $dir
    & "$env:SystemRoot\System32\icacls.exe" $dir /inheritance:r /grant:r '*S-1-5-32-544:(OI)(CI)F' '*S-1-5-18:(OI)(CI)F' | Out-Null
    if ($LASTEXITCODE) { throw 'Cannot secure staging folder.' }
    Write-Host "Staging Windows Setup in $dir"
    $ProgressPreference = 'SilentlyContinue'
    $ghZip = "$dir\cli.zip"
    Invoke-WebRequest -UseBasicParsing -Uri 'https://github.com/cli/cli/releases/download/v2.107.0/gh_2.107.0_windows_amd64.zip' -OutFile $ghZip
    Check-File $ghZip 'C3614688F33174151507C695FECDCF6CB66455106A6C6BCD765D6B1EF71C2135'
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    [IO.Compression.ZipFile]::ExtractToDirectory($ghZip,"$dir\cli")
    $gh = "$dir\cli\bin\gh.exe"
    $authenticated = & {
        $ErrorActionPreference = 'Continue'
        & $gh auth status --hostname github.com *> $null
        $LASTEXITCODE -eq 0
    }
    if (!$authenticated) {
        Write-Host 'Sign in to GitHub for access to your private media.'
        & $gh auth login --hostname github.com --web --git-protocol https --skip-ssh-key
        if ($LASTEXITCODE) { throw 'Sign-in failed.' }
    }
    for ($i=1; $i -le 4; $i++) {
        Write-Host "Downloading media part $i of 4"
        & $gh release download $tag --repo $repo --pattern "Win11.zip.00$i" --dir $dir
        if ($LASTEXITCODE) { throw "Part $i failed to download. Setup has not started." }
    }
    Write-Host 'Checking archive, extracting files and verifying Windows Setup...'
    $media = Expand-Media $dir
    Write-Host "Windows 11 Pro DE ready in $media"
    Write-Warning 'Clean install removes your apps, accounts, settings and personal files from Windows on C: (Lexar 1 TB). Save backups and recovery keys first.'
    Write-Host 'Setup controls reboots. This is not a secure erase. If Setup asks you to choose a different disk, cancel.'
    if ((Read-Host 'Type REINSTALL C to launch Microsoft Setup, or press Enter to stop') -cne 'REINSTALL C') { return }
    Check-DiskLayout
    Start-Process -FilePath "$media\setup.exe" -WorkingDirectory $media -ArgumentList '/Auto Clean /DynamicUpdate Disable'
}
