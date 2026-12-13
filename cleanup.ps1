# Windows 11 user cleanup. No elevation, registry edits or external downloads.
& {
    $ErrorActionPreference = 'Stop'
    function Invoke-UserCleanup($local, $downloads, $profileDir) {
        $files = New-Object 'System.Collections.Generic.List[object]'
        $dirs = New-Object 'System.Collections.Generic.List[string]'
        $stats = @{ skipped = 0; removed = 0; bytes = 0L }
        $now = [DateTime]::UtcNow
        $protected = '(?i)shader|d3d.?cache|dx.?cache|gl.?cache|gpu.?cache|gr.?cache|vk.?cache|vulkan|pipeline.?cache|nvidia|directx|\.((dxil|dxbc|spv|cso|vcs|upipelinecache|part|crdownload|download|aria2))$'
        function SafePath([string]$path) {
            if (!$path -or $path -notmatch '^[A-Za-z]:\\' -or $path -match '(^|\\)\.\.?(\\|$)') { return $false }
            try {
                while ($path) {
                    $attr = [IO.File]::GetAttributes($path)
                    if ($attr -band [IO.FileAttributes]::ReparsePoint) { return $false }
                    $path = [IO.Path]::GetDirectoryName($path)
                }
                return $true
            } catch { return $false }
        }
        function Scan([string]$path, $kind, $days, $pattern, $deep, $owner) {
            if (!(SafePath $path)) { return }
            $cutoff = $now.AddDays(-$days)
            try { $entries = ([IO.DirectoryInfo]$path).GetFileSystemInfos() }
            catch { $stats.skipped++; return }
            foreach ($e in $entries) {
                try {
                    if (($e.Attributes -band [IO.FileAttributes]'ReparsePoint,System,Offline') -or $e.Name -match $protected) {
                        $stats.skipped++
                        continue
                    }
                    if ($e -is [IO.DirectoryInfo]) {
                        if ($deep) {
                            Scan $e.FullName $kind $days $pattern $deep $owner
                            if ($kind -eq 'Downloads') { $dirs.Add($e.FullName) }
                        }
                    } elseif ($e.Name -match $pattern -and ($days -eq 0 -or ($e.LastWriteTimeUtc -lt $cutoff -and $e.CreationTimeUtc -lt $cutoff))) {
                        $files.Add([pscustomobject]@{Path=$e.FullName; Size=$e.Length; Time=$e.LastWriteTimeUtc; Created=$e.CreationTimeUtc; Kind=$kind; Owner=$owner})
                    }
                } catch { $stats.skipped++ }
            }
        }
        function Running($name) { return [bool](Get-Process -Name $name -ErrorAction SilentlyContinue) }
        Scan "$local\Temp" 'Temp (7+ days)' 7 '\.(tmp|temp|log|etl|dmp)$' $false ''
        Scan "$local\CrashDumps" 'Crash dumps (30+ days)' 30 '\.dmp$' $false ''
        Scan "$local\Microsoft\Windows\WER\ReportArchive" 'Error reports (30+ days)' 30 '\.(wer|dmp|xml|txt|etl|cab)$' $true ''
        foreach ($b in @(
            @{name='chrome'; dir='Google\Chrome\User Data'},
            @{name='msedge'; dir='Microsoft\Edge\User Data'},
            @{name='brave'; dir='BraveSoftware\Brave-Browser\User Data'},
            @{name='firefox'; dir='Mozilla\Firefox\Profiles'}
        )) {
            $root = Join-Path $local $b.dir
            if (!(SafePath $root)) { continue }
            if (Running $b.name) { Write-Host "Skipping running browser: $($b.name)"; continue }
            foreach ($p in (Get-ChildItem -LiteralPath $root -Directory -ErrorAction SilentlyContinue)) {
                if ($b.name -eq 'firefox') {
                    Scan "$($p.FullName)\cache2\entries" 'Browser HTTP cache' 0 '^[a-f0-9]{40}$' $false $b.name
                } elseif ($p.Name -match '^(Default|Profile \d+)$') {
                    Scan "$($p.FullName)\Cache\Cache_Data" 'Browser HTTP cache' 0 '^(data_\d+|f_[a-f0-9]+|[a-f0-9]{16}_[0-9]+|index)$' $false $b.name
                }
            }
        }
        $expected = Join-Path $profileDir 'Downloads'
        if ($downloads -and $downloads.TrimEnd('\') -eq $expected -and (SafePath $expected)) {
            Scan $expected 'Downloads' 0 '.' $true ''
        } else { Write-Warning 'Downloads missing, redirected or linked. Skipping it.' }
        Write-Host 'Windows 11 cleanup preview' -ForegroundColor Cyan
        foreach ($group in ($files | Group-Object Kind)) {
            $mb = ($group.Group | Measure-Object Size -Sum).Sum / 1MB
            Write-Host ('{0}: {1} files, {2:N1} MB' -f $group.Name,$group.Count,$mb)
        }
        $hasDownloads = ($files.Kind -contains 'Downloads') -or $dirs.Count
        if (!$files.Count -and !$dirs.Count) { Write-Host 'No eligible files.'; return }
        if ($hasDownloads) { Write-Host "Downloads: $expected (includes personal files and subfolders of ANY age)" -ForegroundColor Yellow }
        Write-Host 'Permanent deletion. No Recycle Bin. Shader cache folders are excluded.' -ForegroundColor Yellow
        do {
            $answer = Read-Host 'LIST = show paths, CLEAN = skip Downloads, DELETE ALL = include Downloads, Enter = cancel'
            if ($answer -eq 'LIST') { foreach ($f in $files) { Write-Host $f.Path }; foreach ($d in $dirs) { Write-Host "$d\" } }
        } while ($answer -eq 'LIST')
        if ($answer -notin 'CLEAN','DELETE ALL') { Write-Host 'Cancelled.'; return }
        $all = $answer -eq 'DELETE ALL'
        $busy = @{}
        foreach ($b in 'chrome','msedge','brave','firefox') { $busy[$b] = Running $b }
        foreach ($f in $files) {
            if (!$all -and $f.Kind -eq 'Downloads') { continue }
            try {
                if ($busy[$f.Owner] -or !(SafePath $f.Path)) { $stats.skipped++; continue }
                $item = [IO.FileInfo]$f.Path
                if (!$item.Exists -or $item.Length -ne $f.Size -or $item.LastWriteTimeUtc -ne $f.Time -or $item.CreationTimeUtc -ne $f.Created) { $stats.skipped++; continue }
                [IO.File]::Delete($f.Path)
                $stats.removed++
                $stats.bytes += $f.Size
            } catch { $stats.skipped++ }
        }
        if ($all) {
            foreach ($d in $dirs) {
                try { if (SafePath $d) { [IO.Directory]::Delete($d, $false) } } catch { }
            }
        }
        Write-Host ('Deleted {0} files ({1:N1} MB). Skipped {2} protected, changed or unavailable items.' -f $stats.removed,($stats.bytes / 1MB),$stats.skipped)
    }
    $key = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders'
    $downloads = (Get-ItemProperty -LiteralPath $key -ErrorAction SilentlyContinue).'{374DE290-123F-4565-9164-39C4925E467B}'
    Invoke-UserCleanup ([Environment]::GetFolderPath('LocalApplicationData')) $downloads $env:USERPROFILE
}
