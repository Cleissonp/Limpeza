# Limpeza de cache e manutenção de computadores escolares
# Executar em PowerShell como Administrador.
# Não remove contas Windows nem apaga o perfil inteiro.

Function Remove-CacheFiles {
    param([Parameter(Mandatory=$true)][string]$path)
    if (-not (Test-Path -LiteralPath $path)) { return }
    if ([System.IO.Directory]::Exists($path)) {
        Get-ChildItem -LiteralPath $path -Force -ErrorAction SilentlyContinue |
            Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
    } else {
        Remove-Item -LiteralPath $path -Force -ErrorAction SilentlyContinue
    }
}

Function Clear-GlobalWindowsCache {
    Remove-CacheFiles "$env:SystemRoot\Temp"
    Remove-CacheFiles "$env:SystemRoot\Prefetch"
    & "$env:SystemRoot\System32\rundll32.exe" InetCpl.cpl,ClearMyTracksByProcess 255
    & "$env:SystemRoot\System32\rundll32.exe" InetCpl.cpl,ClearMyTracksByProcess 4351
}

Function Clear-WindowsUpdateCache {
    Write-Host "Limpando arquivos baixados do Windows Update..."
    $services = @('wuauserv','bits','DoSvc')
    foreach ($service in $services) {
        try { Stop-Service -Name $service -Force -ErrorAction SilentlyContinue } catch {}
    }
    Remove-CacheFiles "$env:SystemRoot\SoftwareDistribution\Download"
    Remove-CacheFiles "$env:SystemRoot\SoftwareDistribution\DeliveryOptimization"
    Remove-CacheFiles "$env:SystemRoot\ServiceProfiles\NetworkService\AppData\Local\Microsoft\Windows\DeliveryOptimization\Cache"
    foreach ($service in $services) {
        try { Start-Service -Name $service -ErrorAction SilentlyContinue } catch {}
    }
}

Function Clear-ChromeCache {
    param([string]$user)
    $root = "C:\Users\$user\AppData\Local\Google\Chrome\User Data"
    if (-not (Test-Path -LiteralPath $root)) { return }
    Get-ChildItem -LiteralPath $root -Directory -ErrorAction SilentlyContinue | ForEach-Object {
        foreach ($item in @('Cache','Code Cache','GPUCache','Service Worker\CacheStorage','DawnCache')) {
            Remove-CacheFiles (Join-Path $_.FullName $item)
        }
    }
    Remove-CacheFiles (Join-Path $root 'OptGuideOnDeviceModel')
}

Function Clear-EdgeCache {
    param([string]$user)
    $root = "C:\Users\$user\AppData\Local\Microsoft\Edge\User Data"
    if (-not (Test-Path -LiteralPath $root)) { return }
    Get-ChildItem -LiteralPath $root -Directory -ErrorAction SilentlyContinue | ForEach-Object {
        foreach ($item in @('Cache','Code Cache','GPUCache','Service Worker\CacheStorage','DawnCache')) {
            Remove-CacheFiles (Join-Path $_.FullName $item)
        }
    }
}

Function Clear-FirefoxCacheFiles {
    param([string]$user)
    $root = "C:\Users\$user\AppData\Local\Mozilla\Firefox\Profiles"
    if (-not (Test-Path -LiteralPath $root)) { return }
    Get-ChildItem -LiteralPath $root -Directory -ErrorAction SilentlyContinue | ForEach-Object {
        foreach ($item in @('cache','cache2','thumbnails','startupCache')) {
            Remove-CacheFiles (Join-Path $_.FullName $item)
        }
    }
}

Function Clear-WindowsUserCacheFiles {
    param([string]$user)
    $base = "C:\Users\$user\AppData\Local"
    foreach ($relative in @(
        'Temp','Microsoft\Windows\WER','Microsoft\Windows\INetCache',
        'Microsoft\Windows\INetCookies','Microsoft\Windows\IECompatCache',
        'Microsoft\Windows\IECompatUaCache','Microsoft\Windows\IEDownloadHistory',
        'Microsoft\Windows\Temporary Internet Files'
    )) { Remove-CacheFiles (Join-Path $base $relative) }
}

Function Clear-TeamsCacheFiles {
    param([string]$user)
    $root = "C:\Users\$user\AppData\Roaming\Microsoft\Teams"
    foreach ($item in @('Cache','blob_storage','databases','GPUCache','IndexedDB','Local Storage','application cache')) {
        Remove-CacheFiles (Join-Path $root $item)
    }
}

Function Clear-StudentProfileData {
    param([string]$user = 'aluno')
    $profile = "C:\Users\$user"
    if (-not (Test-Path -LiteralPath $profile)) {
        Write-Warning "Perfil $profile não encontrado. Nada foi apagado."
        return
    }

    Write-Warning "Limpando arquivos pessoais e histórico do perfil '$user'; a conta e o perfil do Windows serão mantidos."
    foreach ($process in @('chrome','msedge','firefox')) {
        Get-Process -Name $process -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
    }

    foreach ($folder in @('Desktop','Downloads','Documents','Documentos','Pictures','Imagens','Videos','Vídeos','Music','Música','Favorites','Favoritos')) {
        Remove-CacheFiles (Join-Path $profile $folder)
    }

    foreach ($root in @(
        "$profile\AppData\Local\Google\Chrome\User Data",
        "$profile\AppData\Local\Microsoft\Edge\User Data"
    )) {
        if (Test-Path -LiteralPath $root) {
            Get-ChildItem -LiteralPath $root -Directory -ErrorAction SilentlyContinue | ForEach-Object {
                foreach ($db in @('History','History-journal','History-wal','Visited Links','Top Sites','Top Sites-journal')) {
                    Remove-CacheFiles (Join-Path $_.FullName $db)
                }
            }
        }
    }

    $ff = "$profile\AppData\Roaming\Mozilla\Firefox\Profiles"
    if (Test-Path -LiteralPath $ff) {
        Get-ChildItem -LiteralPath $ff -Directory -ErrorAction SilentlyContinue | ForEach-Object {
            foreach ($db in @('places.sqlite','places.sqlite-wal','places.sqlite-shm')) {
                Remove-CacheFiles (Join-Path $_.FullName $db)
            }
        }
    }
    try { Clear-RecycleBin -DriveLetter C -Force -ErrorAction SilentlyContinue } catch {}
}

Function Clear-UserCacheFiles {
    Get-ChildItem 'C:\Users' -Directory -ErrorAction SilentlyContinue | ForEach-Object {
        $user = $_.Name
        if ($user -notin @('Public','Default','Default User','All Users')) {
            Clear-ChromeCache $user
            Clear-EdgeCache $user
            Clear-FirefoxCacheFiles $user
            Clear-WindowsUserCacheFiles $user
            Clear-TeamsCacheFiles $user
        }
    }
}

Function Get-StorageSize {
    Get-CimInstance Win32_LogicalDisk -Filter "DriveType=3" |
        Select-Object SystemName, DeviceID,
        @{Name='Size (GB)';Expression={'{0:N1}' -f ($_.Size/1GB)}},
        @{Name='FreeSpace (GB)';Expression={'{0:N1}' -f ($_.FreeSpace/1GB)}},
        @{Name='PercentFree';Expression={'{0:P1}' -f ($_.FreeSpace/$_.Size)}} |
        Format-Table -AutoSize
}

# MAIN
$StartTime = Get-Date
Write-Host "Espaço antes:"
Get-StorageSize
Clear-UserCacheFiles
Clear-GlobalWindowsCache
Clear-WindowsUpdateCache
Clear-StudentProfileData -user 'aluno'
Write-Host "Espaço depois:"
Get-StorageSize
Write-Host "Concluído em $((Get-Date) - $StartTime)"
