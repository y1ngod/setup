# Меню установки программ после переустановки Windows
# Запуск одной командой:  irm <ссылка-на-этот-файл> | iex

& {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

    # Название = ID пакета в winget. Добавляйте свои строки сюда.
    $apps = [ordered]@{
        'Google Chrome'      = 'Google.Chrome'
        'Mozilla Firefox'    = 'Mozilla.Firefox'
        '7-Zip'              = '7zip.7zip'
        'WinRAR'             = 'RARLab.WinRAR'
        'VLC (видеоплеер)'   = 'VideoLAN.VLC'
        'Telegram'           = 'Telegram.TelegramDesktop'
        'Discord'            = 'Discord.Discord'
        'Steam'              = 'Valve.Steam'
        'Spotify'            = 'Spotify.Spotify'
        'Zoom'               = 'Zoom.Zoom'
        'OBS Studio'         = 'OBSProject.OBSStudio'
        'qBittorrent'        = 'qBittorrent.qBittorrent'
        'Notepad++'          = 'Notepad++.Notepad++'
        'Visual Studio Code' = 'Microsoft.VisualStudioCode'
        'Python 3'           = 'Python.Python.3.12'
        'Git'                = 'Git.Git'
    }
    $names = @($apps.Keys)
    $hasWinget = [bool](Get-Command winget -ErrorAction SilentlyContinue)

    function Install-ChromeDirect {
        Write-Host 'Скачиваю Chrome с сайта Google...' -ForegroundColor Cyan
        $dir = Join-Path $env:TEMP ('chrome-setup-' + [guid]::NewGuid())
        New-Item -ItemType Directory -Path $dir | Out-Null
        $exe = Join-Path $dir 'chrome_installer.exe'
        $ProgressPreference = 'SilentlyContinue'
        Invoke-WebRequest 'https://dl.google.com/chrome/install/latest/chrome_installer.exe' -OutFile $exe -UseBasicParsing
        Start-Process $exe -ArgumentList '/silent', '/install' -Wait
        Remove-Item -Recurse -Force $dir -ErrorAction SilentlyContinue
    }

    function Install-App($name) {
        $id = $apps[$name]
        Write-Host ''
        Write-Host "=== $name ===" -ForegroundColor Cyan
        if ($hasWinget) {
            winget install --id $id -e --silent --accept-source-agreements --accept-package-agreements
            if ($LASTEXITCODE -eq 0) { Write-Host "$name - готово" -ForegroundColor Green }
            else { Write-Host "$name - не удалось или уже установлено (код $LASTEXITCODE)" -ForegroundColor Yellow }
        } elseif ($id -eq 'Google.Chrome') {
            Install-ChromeDirect
        } else {
            Write-Host 'winget не найден. Обновите "Установщик приложений" (App Installer) в Microsoft Store.' -ForegroundColor Red
        }
    }

    while ($true) {
        Write-Host ''
        Write-Host '========== УСТАНОВКА ПРОГРАММ ==========' -ForegroundColor Magenta
        for ($i = 0; $i -lt $names.Count; $i++) {
            Write-Host ('  {0,2}. {1}' -f ($i + 1), $names[$i])
        }
        Write-Host '   A. Установить всё'
        Write-Host '   0. Выход'
        if (-not $hasWinget) {
            Write-Host '  (winget не найден: сейчас можно поставить только Chrome)' -ForegroundColor Yellow
        }
        $choice = (Read-Host 'Номера через запятую (например 1,3,6)').Trim()

        if ($choice -eq '0' -or $choice -eq '') { Write-Host 'Пока!'; break }

        if ($choice -match '^[AaАа]$') {
            $selected = $names
        } else {
            $selected = foreach ($part in $choice -split '[,\s]+') {
                $n = 0
                if ([int]::TryParse($part, [ref]$n) -and $n -ge 1 -and $n -le $names.Count) { $names[$n - 1] }
                elseif ($part) { Write-Host "Нет пункта '$part', пропускаю" -ForegroundColor Yellow }
            }
        }

        foreach ($name in $selected) { Install-App $name }
    }
}
