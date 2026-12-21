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

# INSTALACAO DE FERRAMENTAS PARA TODOS OS USUARIOS
function Install-LabDevelopmentTools {
    if (-not (Test-IsAdministrator)) {
        throw "Execute o PowerShell como Administrador para instalar aplicativos para todos os usuarios."
    }

    $wingetCommand = Get-Command winget.exe -ErrorAction SilentlyContinue
    if (-not $wingetCommand) {
        $wingetCommand = Get-Command winget -ErrorAction SilentlyContinue
    }
    if (-not $wingetCommand) {
        throw "winget nao foi encontrado. Instale ou atualize o Aplicativo Instalador de Aplicativos (App Installer) da Microsoft Store e tente novamente."
    }

    $winget = $wingetCommand.Source
    if ([string]::IsNullOrWhiteSpace($winget)) { $winget = $wingetCommand.Definition }

    $packages = @(
        [pscustomobject]@{ Name='Visual Studio Code'; Id='Microsoft.VisualStudioCode' },
        [pscustomobject]@{ Name='Python 3.14'; Id='Python.Python.3.14' }
    )

    for ($i = 0; $i -lt $packages.Count; $i++) {
        $package = $packages[$i]
        $percent = [int](($i / $packages.Count) * 100)
        Write-Progress -Id 2 -Activity "Preparando laboratorio" -Status ("Instalando {0} em nivel de maquina..." -f $package.Name) -PercentComplete $percent
        Write-Host ""
        Write-Host ("[{0}/{1}] Instalando {2} para todos os usuarios..." -f ($i + 1),$packages.Count,$package.Name) -ForegroundColor Cyan

        & $winget install --id $package.Id --exact --source winget --scope machine --silent --accept-package-agreements --accept-source-agreements --disable-interactivity
        $exitCode = $LASTEXITCODE

        if ($exitCode -ne 0) {
            Write-Progress -Id 2 -Activity "Preparando laboratorio" -Completed
            throw ("Falha ao instalar {0}. Codigo retornado pelo winget: {1}" -f $package.Name,$exitCode)
        }

        Write-Host ("[OK] {0}: comando de instalacao concluido." -f $package.Name) -ForegroundColor Green
    }

    Write-Progress -Id 2 -Activity "Preparando laboratorio" -Completed
    Write-Host ""
    Write-Host "Verificacao dos caminhos de instalacao:" -ForegroundColor Cyan

    $checks = @(
        [pscustomobject]@{ Name='Visual Studio Code'; Path=(Join-Path $env:ProgramFiles 'Microsoft VS Code\Code.exe') },
        [pscustomobject]@{ Name='Python 3.14'; Path=(Join-Path $env:ProgramFiles 'Python314\python.exe') }
    )

    foreach ($check in $checks) {
        if (Test-Path -LiteralPath $check.Path) {
            Write-Host ("[OK] {0}: {1}" -f $check.Name,$check.Path) -ForegroundColor Green
        } else {
            Write-Warning ("Nao localizei o executavel no caminho padrao de {0}. Verifique em Aplicativos instalados." -f $check.Name)
        }
    }

    Write-Host ""
    Write-Host "As instalacoes em escopo de maquina ficam disponiveis para as contas deste computador." -ForegroundColor Green
    Write-Host "Observacao: extensoes do VS Code e ambientes virtuais Python continuam sendo configuracoes por usuario/projeto." -ForegroundColor Yellow
}

# INSTALACAO NODE.JS + NPM + OPENCODE (BASEADA NO REPOSITORIO Cleissonp/nodejs)
function Install-LabNodeJS {
    if (-not (Test-IsAdministrator)) {
        throw "Execute o PowerShell como Administrador para instalar Node.js para todos os usuarios."
    }

    $wingetCommand = Get-Command winget.exe -ErrorAction SilentlyContinue
    if (-not $wingetCommand) { $wingetCommand = Get-Command winget -ErrorAction SilentlyContinue }
    if (-not $wingetCommand) {
        throw "winget nao foi encontrado. Instale ou atualize o Aplicativo Instalador de Aplicativos (App Installer)."
    }
    $winget = $wingetCommand.Source
    if ([string]::IsNullOrWhiteSpace($winget)) { $winget = $wingetCommand.Definition }

    Write-Host "[1/7] Instalando Node.js LTS em escopo de maquina..." -ForegroundColor Cyan
    & $winget install --id OpenJS.NodeJS.LTS --exact --source winget --scope machine --silent --accept-package-agreements --accept-source-agreements --disable-interactivity
    $nodeExit = $LASTEXITCODE
    if ($nodeExit -ne 0) {
        Write-Warning ("winget retornou {0}; vou verificar se Node.js/npm ja estao disponiveis." -f $nodeExit)
    }

    $machinePath = [Environment]::GetEnvironmentVariable("Path","Machine")
    $userPath = [Environment]::GetEnvironmentVariable("Path","User")
    $env:Path = "$machinePath;$userPath"

    $npmCmd = "C:\Program Files\nodejs\npm.cmd"
    if (-not (Test-Path -LiteralPath $npmCmd)) {
        $npmCommand = Get-Command "npm.cmd" -ErrorAction SilentlyContinue
        if ($npmCommand) { $npmCmd = $npmCommand.Source }
        else { throw "npm.cmd nao foi encontrado. A instalacao do Node.js LTS pode ter falhado." }
    }

    Write-Host "[2/7] Criando diretorios globais do NPM..." -ForegroundColor Cyan
    New-Item -ItemType Directory -Force -Path "C:\NodeJS\npm-global","C:\NodeJS\npm-cache" -ErrorAction Stop | Out-Null

    Write-Host "[3/7] Configurando permissao de leitura/execucao..." -ForegroundColor Cyan
    & icacls.exe "C:\NodeJS" /grant "*S-1-5-32-545:(OI)(CI)RX" /T /C /Q
    if ($LASTEXITCODE -ne 0) { Write-Warning "icacls encontrou avisos ao configurar C:\NodeJS." }

    Write-Host "[4/7] Configurando NPM para uso compartilhado..." -ForegroundColor Cyan
    & $npmCmd config --global set prefix "C:\NodeJS\npm-global"
    if ($LASTEXITCODE -ne 0) { throw "Falha ao configurar o prefixo global do NPM." }
    & $npmCmd config --global set cache "C:\NodeJS\npm-cache"
    if ($LASTEXITCODE -ne 0) { throw "Falha ao configurar o cache global do NPM." }

    $machineNpmrcDir = "C:\Program Files\nodejs\etc"
    New-Item -ItemType Directory -Force -Path $machineNpmrcDir -ErrorAction Stop | Out-Null
    $machineNpmrc = Join-Path $machineNpmrcDir "npmrc"
    $newline = [Environment]::NewLine
    Set-Content -LiteralPath $machineNpmrc -Value ("prefix=C:\NodeJS\npm-global" + $newline + "cache=C:\NodeJS\npm-cache" + $newline) -Encoding Ascii -Force

    Write-Host "[5/7] Atualizando PATH da maquina..." -ForegroundColor Cyan
    $target = [EnvironmentVariableTarget]::Machine
    $oldPath = [Environment]::GetEnvironmentVariable("Path",$target)
    $npmGlobal = "C:\NodeJS\npm-global"
    $pathEntries = @($oldPath -split ";" | Where-Object { $_.TrimEnd("\") -ine $npmGlobal.TrimEnd("\") })
    $newPath = (@($pathEntries) + $npmGlobal) -join ";"
    if ($newPath -ne $oldPath) {
        [Environment]::SetEnvironmentVariable("Path",$newPath,$target)
    }
    $env:Path = [Environment]::GetEnvironmentVariable("Path","Machine") + ";" + [Environment]::GetEnvironmentVariable("Path","User")

    Write-Host "[6/7] Instalando OpenCode globalmente..." -ForegroundColor Cyan
    $env:npm_config_prefix = "C:\NodeJS\npm-global"
    $env:npm_config_cache = "C:\NodeJS\npm-cache"
    & $npmCmd install -g opencode-ai
    if ($LASTEXITCODE -ne 0) { throw "Falha ao instalar opencode-ai via NPM." }

    Write-Host "[7/7] Aplicando permissoes e verificando..." -ForegroundColor Cyan
    & icacls.exe "C:\NodeJS\npm-global" /grant "*S-1-5-32-545:(OI)(CI)RX" /T /C /Q
    if ($LASTEXITCODE -ne 0) { Write-Warning "icacls encontrou avisos em npm-global." }

    $nodeExe = "C:\Program Files\nodejs\node.exe"
    if (Test-Path -LiteralPath $nodeExe) {
        & $nodeExe --version
    } else {
        throw "node.exe nao foi encontrado em C:\Program Files\nodejs."
    }

    & $npmCmd --version
    $openCodeCmd = "C:\NodeJS\npm-global\opencode.cmd"
    if (Test-Path -LiteralPath $openCodeCmd) {
        & $openCodeCmd --version
        if ($LASTEXITCODE -ne 0) { throw "OpenCode foi instalado, mas a verificacao de versao falhou." }
    } else {
        throw "opencode.cmd nao foi encontrado em C:\NodeJS\npm-global."
    }

    Write-Host "Node.js, NPM e OpenCode configurados para uso compartilhado." -ForegroundColor Green
    Write-Host "Usuarios comuns recebem leitura/execucao; instalacoes globais devem ser atualizadas pelo Administrador." -ForegroundColor Yellow
}

# INTERFACE TUI - MENU INTERATIVO
$script:LogPath = $null
$script:TranscriptStarted = $false

function Test-IsAdministrator {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($identity)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Start-MaintenanceLog {
    try {
        $logDirectory = Join-Path $env:ProgramData 'LimpezaWindows\Logs'
        New-Item -Path $logDirectory -ItemType Directory -Force -ErrorAction Stop | Out-Null
        $script:LogPath = Join-Path $logDirectory ("Limpeza_{0}_{1}.log" -f $env:COMPUTERNAME,(Get-Date -Format 'yyyyMMdd_HHmmss'))
        Start-Transcript -Path $script:LogPath -Append -ErrorAction Stop | Out-Null
        $script:TranscriptStarted = $true
    }
    catch {
        $script:TranscriptStarted = $false
    }
}

function Stop-MaintenanceLog {
    if ($script:TranscriptStarted) {
        try { Stop-Transcript | Out-Null } catch {}
        $script:TranscriptStarted = $false
    }
}

function Show-Header {
    Clear-Host
    Write-Host ""
    Write-Host "  +------------------------------------------------------+" -ForegroundColor DarkCyan
    Write-Host "  |             LIMPEZA E MANUTENCAO WINDOWS             |" -ForegroundColor Cyan
    Write-Host "  +------------------------------------------------------+" -ForegroundColor DarkCyan
    Write-Host ("  Computador : {0}" -f $env:COMPUTERNAME) -ForegroundColor Gray
    Write-Host ("  Usuario    : {0}" -f $env:USERNAME) -ForegroundColor Gray
    if (Test-IsAdministrator) {
        Write-Host "  Permissao  : Administrador" -ForegroundColor Green
    } else {
        Write-Host "  Permissao  : Usuario comum (algumas limpezas podem falhar)" -ForegroundColor Yellow
    }
    Write-Host ("  Data       : {0}" -f (Get-Date -Format 'dd/MM/yyyy HH:mm:ss')) -ForegroundColor Gray
    if ($script:LogPath) {
        Write-Host ("  Log        : {0}" -f $script:LogPath) -ForegroundColor DarkGray
    }
    Write-Host ""
}

function Pause-Menu {
    Write-Host ""
    [void](Read-Host "Pressione ENTER para continuar")
}

function Show-ProgressStep {
    param(
        [Parameter(Mandatory=$true)][int]$ActivityId,
        [Parameter(Mandatory=$true)][string]$Activity,
        [Parameter(Mandatory=$true)][string]$Status,
        [Parameter(Mandatory=$true)][int]$Percent
    )
    Write-Progress -Id $ActivityId -Activity $Activity -Status $Status -PercentComplete $Percent
}

function Invoke-Module {
    param(
        [Parameter(Mandatory=$true)][string]$Title,
        [Parameter(Mandatory=$true)][scriptblock]$Action
    )
    Show-Header
    Write-Host ("  >> {0}" -f $Title) -ForegroundColor Yellow
    Write-Host ""
    $start = Get-Date
    try {
        & $Action
        Write-Progress -Id 1 -Activity $Title -Completed
        Write-Host ""
        Write-Host "  [OK] Modulo finalizado." -ForegroundColor Green
    }
    catch {
        Write-Progress -Id 1 -Activity $Title -Completed
        Write-Host ""
        Write-Host ("  [ERRO] {0}" -f $_.Exception.Message) -ForegroundColor Red
        Write-Error $_
    }
    Write-Host ("  Tempo decorrido: {0}" -f ((Get-Date) - $start).ToString("hh\:mm\:ss")) -ForegroundColor Gray
    Pause-Menu
}

function Confirm-Operation {
    param([Parameter(Mandatory=$true)][string]$Message)
    $answer = Read-Host ("{0} (S/N)" -f $Message)
    return ($answer -match '^(s|sim)$')
}

function Read-MenuChoice {
    param(
        [Parameter(Mandatory=$true)][array]$Options,
        [int]$InitialSelection = 0
    )

    # Fallback para hosts sem leitura interativa de teclas (ex.: ISE ou entrada redirecionada).
    if ($Host.Name -match 'ISE' -or [Console]::IsInputRedirected) {
        return (Read-Host "Digite o numero da opcao")
    }

    $selected = [Math]::Max(0,[Math]::Min($InitialSelection,$Options.Count - 1))
    $menuTop = [Console]::CursorTop
    while ($true) {
        # Limpa apenas a area do menu e redesenha as opcoes.
        for ($line = 0; $line -lt ($Options.Count + 2); $line++) {
            [Console]::SetCursorPosition(0,$menuTop + $line)
            [Console]::Write((" " * [Math]::Max(1,[Console]::WindowWidth - 1)))
        }
        [Console]::SetCursorPosition(0,$menuTop)

        for ($i = 0; $i -lt $Options.Count; $i++) {
            if ($i -eq $selected) {
                Write-Host ("  > {0}" -f $Options[$i].Label) -ForegroundColor Black -BackgroundColor Cyan
            } else {
                Write-Host ("    {0}" -f $Options[$i].Label) -ForegroundColor Gray
            }
        }
        Write-Host ""
        Write-Host "  Use as setas para navegar, ENTER para selecionar ou ESC para sair." -ForegroundColor DarkGray

        $key = [Console]::ReadKey($true)
        switch ($key.Key) {
            'UpArrow'   { $selected = ($selected - 1 + $Options.Count) % $Options.Count }
            'DownArrow' { $selected = ($selected + 1) % $Options.Count }
            'Enter'     { return $Options[$selected].Value }
            'Escape'    { return '0' }
            default {
                if ($key.KeyChar -match '^[0-9]$') {
                    return [string]$key.KeyChar
                }
            }
        }
    }
}
function Show-MainMenu {
    $options = @(
        [pscustomobject]@{ Value='1'; Label='[1] Diagnostico de armazenamento' },
        [pscustomobject]@{ Value='2'; Label='[2] Limpar cache do Windows Update' },
        [pscustomobject]@{ Value='3'; Label='[3] Limpar cache de navegadores e aplicativos' },
        [pscustomobject]@{ Value='4'; Label='[4] Limpar cache temporario do Windows' },
        [pscustomobject]@{ Value='5'; Label='[5] Limpar perfil do aluno - APAGA ARQUIVOS PESSOAIS' },
        [pscustomobject]@{ Value='6'; Label='[6] Manutencao completa - sem apagar arquivos pessoais' },
        [pscustomobject]@{ Value='7'; Label='[7] Instalar VS Code + Python para todos os usuarios' },
        [pscustomobject]@{ Value='8'; Label='[8] Instalar Node.js + NPM + OpenCode para todos' },
        [pscustomobject]@{ Value='0'; Label='[0] Sair' }
    )

    while ($true) {
        Show-Header
        Write-Host "  MODULOS DISPONIVEIS" -ForegroundColor White
        Write-Host "  ------------------------------------------------------" -ForegroundColor DarkGray
        $choice = Read-MenuChoice -Options $options

        switch ($choice) {
            '1' {
                Invoke-Module -Title "Diagnostico de armazenamento" -Action {
                    Write-Host "Espaco em disco:" -ForegroundColor Cyan
                    Get-StorageSize
                }
            }
            '2' {
                if (-not (Test-IsAdministrator)) {
                    Write-Warning "Recomendado executar como Administrador para limpar o Windows Update."
                }
                if (Confirm-Operation "Limpar os arquivos baixados do Windows Update?") {
                    Invoke-Module -Title "Cache do Windows Update" -Action {
                        Clear-WindowsUpdateCache
                    }
                }
            }
            '3' {
                if (-not (Test-IsAdministrator)) {
                    Write-Warning "Execute como Administrador para acessar caches de todos os perfis."
                }
                if (Confirm-Operation "Limpar caches de navegadores e aplicativos em todos os perfis locais?") {
                    Invoke-Module -Title "Cache de navegadores e aplicativos" -Action {
                        Clear-UserCacheFiles
                    }
                }
            }
            '4' {
                if (-not (Test-IsAdministrator)) {
                    Write-Warning "Execute como Administrador para limpar todos os diretorios do sistema."
                }
                if (Confirm-Operation "Limpar temporarios globais do Windows e Prefetch?") {
                    Invoke-Module -Title "Cache temporario do Windows" -Action {
                        Clear-GlobalWindowsCache
                    }
                }
            }
            '5' {
                Show-Header
                Write-Host "  ATENCAO - OPERACAO DESTRUTIVA" -ForegroundColor Red
                Write-Host "  Este modulo apaga o conteudo de Desktop, Downloads," -ForegroundColor Red
                Write-Host "  Documentos, Imagens, Videos, Musica e historicos." -ForegroundColor Red
                Write-Host "  A conta Windows sera mantida, mas os arquivos serao removidos." -ForegroundColor Red
                Write-Host ""
                $student = Read-Host "Nome do perfil (ENTER para aluno)"
                if ([string]::IsNullOrWhiteSpace($student)) { $student = 'aluno' }
                $confirmation = Read-Host "Para confirmar, digite APAGAR"
                if ($confirmation -ceq 'APAGAR') {
                    Invoke-Module -Title ("Limpeza do perfil {0}" -f $student) -Action {
                        Clear-StudentProfileData -user $student
                    }
                } else {
                    Write-Host "Operacao cancelada: confirmacao nao corresponde." -ForegroundColor Yellow
                    Pause-Menu
                }
            }
            '6' {
                if (-not (Test-IsAdministrator)) {
                    Write-Warning "A manutencao completa deve ser executada como Administrador."
                }
                if (Confirm-Operation "Executar a manutencao completa de caches?") {
                    Invoke-Module -Title "Manutencao completa" -Action {
                        Write-Host "[1/4] Caches de navegadores e aplicativos" -ForegroundColor Cyan
                        Show-ProgressStep -ActivityId 1 -Activity "Manutencao completa" -Status "Caches de navegadores e aplicativos" -Percent 25
                        Clear-UserCacheFiles
                        Write-Host "[2/4] Cache temporario do Windows" -ForegroundColor Cyan
                        Show-ProgressStep -ActivityId 1 -Activity "Manutencao completa" -Status "Cache temporario do Windows" -Percent 50
                        Clear-GlobalWindowsCache
                        Write-Host "[3/4] Cache do Windows Update" -ForegroundColor Cyan
                        Show-ProgressStep -ActivityId 1 -Activity "Manutencao completa" -Status "Cache do Windows Update" -Percent 75
                        Clear-WindowsUpdateCache
                        Write-Host "[4/4] Diagnostico final" -ForegroundColor Cyan
                        Show-ProgressStep -ActivityId 1 -Activity "Manutencao completa" -Status "Calculando espaco disponivel" -Percent 100
                        Get-StorageSize
                    }
                }
            }
            '7' {
                Show-Header
                Write-Host "  INSTALACAO PARA TODO O LABORATORIO" -ForegroundColor Cyan
                Write-Host "  Visual Studio Code (instalacao de sistema)" -ForegroundColor Gray
                Write-Host "  Python 3.14 (instalacao para todos os usuarios)" -ForegroundColor Gray
                Write-Host ""
                Write-Host "  Requer internet, winget e permissao de Administrador." -ForegroundColor Yellow
                if (Confirm-Operation "Instalar os dois aplicativos neste computador?") {
                    Invoke-Module -Title "Instalacao de VS Code e Python para todos os usuarios" -Action {
                        Install-LabDevelopmentTools
                    }
                } else {
                    Write-Host "Instalacao cancelada." -ForegroundColor Yellow
                    Pause-Menu
                }
            }
            '8' {
                Show-Header
                Write-Host "  NODE.JS LTS + NPM + OPENCODE" -ForegroundColor Cyan
                Write-Host "  Node.js LTS em escopo de maquina" -ForegroundColor Gray
                Write-Host "  NPM global compartilhado em C:\NodeJS" -ForegroundColor Gray
                Write-Host "  OpenCode instalado globalmente" -ForegroundColor Gray
                Write-Host ""
                Write-Host "  Requer internet, winget e permissao de Administrador." -ForegroundColor Yellow
                Write-Host "  Usuarios padrao terao leitura/execucao; atualizacoes globais exigem Administrador." -ForegroundColor Yellow
                if (Confirm-Operation "Instalar Node.js LTS, configurar NPM e instalar OpenCode?") {
                    Invoke-Module -Title "Instalacao Node.js, NPM e OpenCode" -Action {
                        Install-LabNodeJS
                    }
                } else {
                    Write-Host "Instalacao cancelada." -ForegroundColor Yellow
                    Pause-Menu
                }
            }
            '0' {
                Show-Header
                Write-Host "Encerrando a ferramenta..." -ForegroundColor Cyan
                return
            }
            default {
                Write-Host "Opcao invalida. Use as setas ou digite um numero de 0 a 8." -ForegroundColor Red
                Start-Sleep -Milliseconds 900
            }
        }
    }
}

# INICIO
Start-MaintenanceLog
try {
    Show-MainMenu
}
finally {
    Stop-MaintenanceLog
}
