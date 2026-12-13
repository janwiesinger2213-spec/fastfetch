# Windows 11 Pro USB setup launcher. Does not erase or select any partition.
& {
    $ErrorActionPreference = 'Stop'
    $source = '& {' + $MyInvocation.MyCommand.Definition + '}'
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    if (!(New-Object Security.Principal.WindowsPrincipal($identity)).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
        throw 'Open 64-bit PowerShell as administrator.'
    }
    if (![Environment]::Is64BitProcess -or $env:SystemDrive -ne 'C:') { throw 'Expected 64-bit PowerShell on C:.' }
    $os = Get-Partition -DriveLetter C
    $disk = Get-Disk -Number $os.DiskNumber
    if (!$os.IsBoot -or !$disk.IsSystem -or $disk.PartitionStyle -ne 'GPT' -or
        $disk.FriendlyName -ne 'Lexar SSD NQ790 1TB' -or $os.Size -ne 999193313280) {
        throw 'Unexpected Windows disk layout. Nothing changed.'
    }
    $usb = @(Get-Volume | Where-Object { $_.DriveLetter -and $_.DriveLetter -ne 'C' -and $_.DriveType -eq 'Removable' -and $_.FileSystemLabel -eq 'DVD_ROM' })
    if ($usb.Count -ne 1) { throw 'Connect only the original DVD_ROM setup USB.' }
    $drive = "$($usb[0].DriveLetter):"
    $external = Get-Partition -DriveLetter $usb[0].DriveLetter | Get-Disk
    if ($external.BusType -ne 'USB' -or $external.IsBoot -or $external.IsSystem -or $external.Number -eq $disk.Number) { throw 'Invalid installer disk.' }
    foreach ($v in (Get-Volume | Where-Object { $_.DriveLetter -and $_.DriveType -eq 'Removable' -and $_.DriveLetter -ne $usb[0].DriveLetter })) {
        if (Test-Path -LiteralPath "$($v.DriveLetter):\autounattend.xml") { throw 'Remove other Windows installation media.' }
    }
    $hashes = @{
        'sources\boot.wim'='C6126EA029042319CDB9B1BE2112B4E5BCC00AE09B352C47EE3A673C0F982B86'
        'boot\boot.sdi'='CD2C00CE027687CE4A8BDC967F26A8AB82F651C9BECD703658BA282EC49702BD'
        'autounattend.xml'='1C44ADA5B7B200F242FF902734812F199915C171906096B4439DE79EBDE1487A'
        'sources\$OEM$\$$\Panther\unattend.xml'='56521C2EE7E65EA4C03CD06DD90022A2F9424E7182F254273D63B48EC8CF5AE0'
        'sources\install.esd'='AA03F446C5AE248053489910F69AD00F3AF30CB63B4745C3EFD436B835D22CD9'
    }
    Write-Host "Checking Windows 11 Pro (de-DE) on $drive. This can take several minutes."
    foreach ($rel in $hashes.Keys) {
        if ((Get-FileHash -LiteralPath "$drive\$rel" -Algorithm SHA256).Hash -ne $hashes[$rel]) { throw "USB changed: $rel" }
    }
    $bcd = "$env:SystemRoot\System32\bcdedit.exe"
    function Run-Bcd {
        $out = & $bcd @args 2>&1
        if ($LASTEXITCODE -ne 0) { throw ($out -join ' ') }
        $out -join [Environment]::NewLine
    }
    $manager = Run-Bcd /enum '{bootmgr}'
    if ($manager -match 'bootsequence') { throw 'Another one-time boot is pending.' }
    if ((Run-Bcd /enum '{current}') -notmatch 'winload\.efi') { throw 'UEFI Windows required.' }
    Write-Host "Current Windows: $($disk.FriendlyName), 930.57 GiB partition. Disk numbers may change in Setup."
    Write-Host 'Keep the USB connected. Back up files and save your BitLocker recovery key first.' -ForegroundColor Yellow
    Write-Host 'This will restart into Setup once. No automatic formatting. Never erase the SanDisk.' -ForegroundColor Yellow
    if ((Read-Host 'Save work, then type RESTART to proceed. Enter cancels') -cne 'RESTART') { return }
    $copy = "$drive\Start-WindowsSetup-$([guid]::NewGuid().ToString('N')).ps1"
    $source | Out-File -LiteralPath $copy -NoClobber -Encoding ascii
    $options = [guid]::NewGuid().ToString('B')
    $loader = [guid]::NewGuid().ToString('B')
    $device = "ramdisk=[$drive]\sources\boot.wim,$options"
    $madeOptions = $madeLoader = $scheduled = $false
    try {
        $null = Run-Bcd /create $options /d 'Windows Setup USB SDI' /device
        $madeOptions = $true
        $null = Run-Bcd /set $options ramdisksdidevice "partition=$drive"
        $null = Run-Bcd /set $options ramdisksdipath '\boot\boot.sdi'
        $null = Run-Bcd /create $loader /d 'Windows 11 Pro Setup USB' /application osloader
        $madeLoader = $true
        $null = Run-Bcd /set $loader device $device
        $null = Run-Bcd /set $loader osdevice $device
        $null = Run-Bcd /set $loader path '\windows\system32\boot\winload.efi'
        $null = Run-Bcd /set $loader systemroot '\windows'
        $null = Run-Bcd /set $loader winpe yes
        $null = Run-Bcd /set $loader detecthal yes
        $null = Run-Bcd /bootsequence $loader /addfirst
        $scheduled = $true
        if (!(Run-Bcd /enum '{bootmgr}' /v).Contains($loader)) { throw 'Boot sequence could not be verified.' }
        & "$env:SystemRoot\System32\shutdown.exe" /r /t 0
        if ($LASTEXITCODE -ne 0) { throw 'Restart failed.' }
    } catch {
        if ($scheduled) { & $bcd /bootsequence $loader /remove }
        if ($madeLoader) { & $bcd /delete $loader /cleanup }
        if ($madeOptions) { & $bcd /delete $options }
        throw
    }
}
