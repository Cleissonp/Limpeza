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

# INTERFACE TUI
function Show-Header {
    Clear-Host
    Write-Host ""
    Write-Host "  ================================================" -ForegroundColor DarkCyan
    Write-Host "       LIMPEZA E MANUTENCAO DO WINDOWS" -ForegroundColor Cyan
    Write-Host "  ================================================" -ForegroundColor DarkCyan
    Write-Host "  Computador : $env:COMPUTERNAME" -ForegroundColor Gray
    Write-Host "  Usuario    : $env:USERNAME" -ForegroundColor Gray
    Write-Host "  Data       : $(Get-Date -Format 'dd/MM/yyyy HH:mm:ss')" -ForegroundColor Gray
    Write-Host ""
}

function Pause-Menu {
    Write-Host ""
    [void](Read-Host "Pressione ENTER para voltar ao menu")
}

function Invoke-Module {
    param(
        [Parameter(Mandatory=$true)][string]$Title,
        [Parameter(Mandatory=$true)][scriptblock]$Action
    )
    Show-Header
    Write-Host "  >> $Title" -ForegroundColor Yellow
    Write-Host ""
    $start = Get-Date
    try {
        & $Action
        Write-Host ""
        Write-Host "  Modulo finalizado." -ForegroundColor Green
    }
    catch {
        Write-Host ""
        Write-Host "  ERRO: $($_.Exception.Message)" -ForegroundColor Red
    }
    Write-Host ("  Tempo: {0}" -f ((Get-Date) - $start))
    Pause-Menu
}

function Confirm-Operation {
    param([string]$Message)
    $answer = Read-Host "$Message (S/N)"
    return ($answer -match '^(s|sim)$')
}

function Show-MainMenu {
    while ($true) {
        Show-Header
        Write-Host "  MODULOS DISPONIVEIS" -ForegroundColor White
        Write-Host ""
        Write-Host "  [1] Diagnostico de armazenamento"
        Write-Host "  [2] Limpar cache do Windows Update"
        Write-Host "  [3] Limpar cache de navegadores e aplicativos"
        Write-Host "  [4] Limpar cache temporario do Windows"
        Write-Host "  [5] Limpar perfil do aluno (APAGA ARQUIVOS PESSOAIS)" -ForegroundColor Yellow
        Write-Host ""
        Write-Host "  [6] Executar manutencao completa (sem apagar arquivos pessoais)" -ForegroundColor Cyan
        Write-Host "  [0] Sair"
        Write-Host ""
        $choice = Read-Host "  Escolha um modulo"

        switch ($choice) {
            '1' {
                Invoke-Module -Title "Diagnostico de armazenamento" -Action {
                    Write-Host "Espaco em disco:"
                    Get-StorageSize
                }
            }
            '2' {
                Invoke-Module -Title "Cache do Windows Update" -Action {
                    Clear-WindowsUpdateCache
                }
            }
            '3' {
                Invoke-Module -Title "Cache de navegadores e aplicativos" -Action {
                    Write-Host "Limpando caches dos perfis locais..."
                    Clear-UserCacheFiles
                }
            }
            '4' {
                Invoke-Module -Title "Cache temporario do Windows" -Action {
                    Clear-GlobalWindowsCache
                }
            }
            '5' {
                Show-Header
                Write-Host "ATENCAO: este modulo remove arquivos das pastas Desktop," -ForegroundColor Red
                Write-Host "Downloads, Documentos, Imagens, Videos e Musica do perfil escolhido." -ForegroundColor Red
                Write-Host "A conta Windows sera mantida, mas os arquivos pessoais serao apagados." -ForegroundColor Red
                Write-Host ""
                $student = Read-Host "Nome do perfil (ENTER para aluno)"
                if ([string]::IsNullOrWhiteSpace($student)) { $student = 'aluno' }
                if (Confirm-Operation "Confirma apagar os arquivos pessoais de '$student'?") {
                    Invoke-Module -Title "Limpeza do perfil $student" -Action {
                        Clear-StudentProfileData -user $student
                    }
                } else {
                    Write-Host "Operacao cancelada." -ForegroundColor Yellow
                    Pause-Menu
                }
            }
            '6' {
                if (Confirm-Operation "Executar limpeza de caches do Windows, Update, navegadores e aplicativos?") {
                    Invoke-Module -Title "Manutencao completa" -Action {
                        Write-Host "1/3 - Caches de navegadores e aplicativos"
                        Clear-UserCacheFiles
                        Write-Host "2/3 - Cache temporario do Windows"
                        Clear-GlobalWindowsCache
                        Write-Host "3/3 - Cache do Windows Update"
                        Clear-WindowsUpdateCache
                        Write-Host ""
                        Write-Host "Armazenamento apos a manutencao:"
                        Get-StorageSize
                    }
                } else {
                    Write-Host "Operacao cancelada." -ForegroundColor Yellow
                    Pause-Menu
                }
            }
            '0' {
                Show-Header
                Write-Host "Saindo..." -ForegroundColor Cyan
                return
            }
            default {
                Write-Host ""
                Write-Host "Opcao invalida." -ForegroundColor Red
                Start-Sleep -Seconds 1
            }
        }
    }
}

# INICIO
Show-MainMenu
