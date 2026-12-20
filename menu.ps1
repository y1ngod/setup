# Меню установки программ после переустановки Windows
# Запуск одной командой:  irm <ссылка-на-этот-файл> | iex

& {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

    # Название = ID пакета в winget. Добавляйте свои строки сюда.
    $apps = [ordered]@{
        'Google Chrome'      = 'Google.Chrome'
        'WinRAR'             = 'RARLab.WinRAR'
        'Telegram'           = 'Telegram.TelegramDesktop'
        'Discord'            = 'Discord.Discord'
        'Steam'              = 'Valve.Steam'
        'Spotify'            = 'Spotify.Spotify'
        'OBS Studio'         = 'OBSProject.OBSStudio'
    }
    $names = @($apps.Keys)
    $hasWinget = [bool](Get-Command winget -ErrorAction SilentlyContinue)

    $W      = 46            # ширина рамки внутри
    $frame  = 'DarkCyan'
    $accent = 'Cyan'

    try { $Host.UI.RawUI.WindowTitle = 'Установка программ' } catch {}

    # winget по умолчанию качает через "Оптимизацию доставки" Windows, которая иногда
    # зависает на 0%. Переключаем его на обычную загрузку (WinINet).
    function Set-WingetDownloader {
        $f = "$env:LOCALAPPDATA\Packages\Microsoft.DesktopAppInstaller_8wekyb3d8bbwe\LocalState\settings.json"
        try {
            $cfg = $null
            if (Test-Path $f) {
                $raw = (Get-Content $f -Raw -Encoding UTF8) -replace '(?m)^\s*//.*$', ''
                if ($raw.Trim()) { $cfg = $raw | ConvertFrom-Json }
            }
            if (-not $cfg) { $cfg = [pscustomobject]@{} }
            if (-not $cfg.PSObject.Properties['network']) {
                $cfg | Add-Member -NotePropertyName network -NotePropertyValue ([pscustomobject]@{})
            }
            if ($cfg.network.downloader -eq 'wininet') { return }
            $cfg.network | Add-Member -NotePropertyName downloader -NotePropertyValue 'wininet' -Force
            New-Item -ItemType Directory -Force -Path (Split-Path $f) | Out-Null
            [IO.File]::WriteAllText($f, ($cfg | ConvertTo-Json -Depth 10), (New-Object Text.UTF8Encoding $false))
        } catch {}
    }
    if ($hasWinget) { Set-WingetDownloader }
    $timeoutMin = 20    # если одна программа ставится дольше - прерываем

    function Write-Row([string]$key, [string]$text, [string]$keyColor = 'Yellow', [string]$textColor = 'White') {
        $body = if ($key) { "  [$key]  $text" } else { "  $text" }
        $pad  = [Math]::Max(0, $W - $body.Length)
        Write-Host '  │' -ForegroundColor $frame -NoNewline
        if ($key) {
            Write-Host '  [' -ForegroundColor DarkGray -NoNewline
            Write-Host $key -ForegroundColor $keyColor -NoNewline
            Write-Host ']  ' -ForegroundColor DarkGray -NoNewline
            Write-Host $text -ForegroundColor $textColor -NoNewline
        } else {
            Write-Host "  $text" -ForegroundColor $textColor -NoNewline
        }
        Write-Host (' ' * $pad) -NoNewline
        Write-Host '│' -ForegroundColor $frame
    }

    function Write-Line([string]$left, [string]$right) {
        Write-Host ('  ' + $left + ('─' * $W) + $right) -ForegroundColor $frame
    }

    function Write-Banner {
        Clear-Host
        Write-Host ''
        Write-Host ('  ╔' + ('═' * $W) + '╗') -ForegroundColor $accent
        $t = 'УСТАНОВКА ПРОГРАММ'
        $s = 'настройка после переустановки Windows'
        foreach ($pair in @(@($t, 'White'), @($s, 'DarkGray'))) {
            $txt = $pair[0]
            $l = [Math]::Floor(($W - $txt.Length) / 2)
            $r = $W - $txt.Length - $l
            Write-Host '  ║' -ForegroundColor $accent -NoNewline
            Write-Host ((' ' * $l) + $txt + (' ' * $r)) -ForegroundColor $pair[1] -NoNewline
            Write-Host '║' -ForegroundColor $accent
        }
        Write-Host ('  ╚' + ('═' * $W) + '╝') -ForegroundColor $accent
        Write-Host ''
    }

    function Show-Menu {
        Write-Banner
        Write-Line '┌' '┐'
        for ($i = 0; $i -lt $names.Count; $i++) {
            Write-Row ($i + 1) $names[$i]
        }
        Write-Line '├' '┤'
        Write-Row 'A' 'Установить всё' 'Green' 'Green'
        Write-Row '0' 'Выход' 'Red' 'Gray'
        Write-Line '└' '┘'
        if (-not $hasWinget) {
            Write-Host ''
            Write-Host '  ! winget не найден: сейчас можно поставить только Chrome' -ForegroundColor Yellow
        }
        Write-Host ''
        Write-Host '  Номера через запятую, например ' -ForegroundColor Gray -NoNewline
        Write-Host '1,3,5' -ForegroundColor Yellow
    }

    function Install-ChromeDirect {
        $dir = Join-Path $env:TEMP ('chrome-setup-' + [guid]::NewGuid())
        New-Item -ItemType Directory -Path $dir | Out-Null
        $exe = Join-Path $dir 'chrome_installer.exe'
        $ProgressPreference = 'SilentlyContinue'
        Invoke-WebRequest 'https://dl.google.com/chrome/install/latest/chrome_installer.exe' -OutFile $exe -UseBasicParsing
        $p = Start-Process $exe -ArgumentList '/silent', '/install' -Wait -PassThru
        Remove-Item -Recurse -Force $dir -ErrorAction SilentlyContinue
        return ($p.ExitCode -eq 0)
    }

    function Install-App([string]$name, [int]$n, [int]$total) {
        $id = $apps[$name]
        Write-Host ''
        Write-Host '  ━━ ' -ForegroundColor $accent -NoNewline
        Write-Host "[$n/$total] " -ForegroundColor Yellow -NoNewline
        Write-Host $name -ForegroundColor White -NoNewline
        Write-Host (' ' + ('━' * [Math]::Max(3, $W - $name.Length - 8))) -ForegroundColor $accent
        try {
            if ($hasWinget) {
                $wargs = "install --id $id -e --silent --accept-source-agreements --accept-package-agreements"
                $proc = Start-Process winget -ArgumentList $wargs -NoNewWindow -PassThru
                [void]$proc.Handle   # нужно, чтобы потом прочитать ExitCode
                if (-not $proc.WaitForExit($timeoutMin * 60 * 1000)) {
                    try { $proc.Kill() } catch {}
                    Write-Host "  Зависло дольше $timeoutMin мин, прерываю" -ForegroundColor Red
                    $code = 'timeout'
                } else {
                    $code = $proc.ExitCode
                }
                $status = switch ($code) {
                    0           { 'ok' }
                    -1978335189 { 'already' }   # уже установлено, обновлений нет
                    -1978335212 { 'notfound' }  # пакет не найден
                    default     { 'fail' }
                }
                # Для Chrome есть запасной путь - прямо с сайта Google
                if ($id -eq 'Google.Chrome' -and $status -eq 'fail') {
                    Write-Host '  Пробую скачать Chrome напрямую с сайта Google...' -ForegroundColor Yellow
                    if (Install-ChromeDirect) { $status = 'ok' }
                }
                return $status
            } elseif ($id -eq 'Google.Chrome') {
                if (Install-ChromeDirect) { return 'ok' } else { return 'fail' }
            } else {
                return 'nowinget'
            }
        } catch {
            Write-Host "  $($_.Exception.Message)" -ForegroundColor Red
            return 'fail'
        }
    }

    function Show-Summary($results, [TimeSpan]$elapsed) {
        Write-Host ''
        Write-Line '┌' '┐'
        Write-Row '' 'ИТОГ' '' 'White'
        Write-Line '├' '┤'
        foreach ($r in $results) {
            switch ($r.Status) {
                'ok'       { $mark = '+'; $c = 'Green';  $msg = 'установлено' }
                'already'  { $mark = '='; $c = 'Cyan';   $msg = 'уже было' }
                'notfound' { $mark = '?'; $c = 'Yellow'; $msg = 'не найдено' }
                'nowinget' { $mark = '-'; $c = 'Yellow'; $msg = 'нужен winget' }
                default    { $mark = 'x'; $c = 'Red';    $msg = 'ошибка' }
            }
            $left  = "  $mark  $($r.Name)"
            $right = "$msg  "
            $gap   = [Math]::Max(1, $W - $left.Length - $right.Length)
            Write-Host '  │' -ForegroundColor $frame -NoNewline
            Write-Host "  $mark  " -ForegroundColor $c -NoNewline
            Write-Host $r.Name -ForegroundColor White -NoNewline
            Write-Host ((' ' * $gap) + $right) -ForegroundColor $c -NoNewline
            Write-Host '│' -ForegroundColor $frame
        }
        Write-Line '└' '┘'
        Write-Host ('  Время: {0:mm\:ss}' -f $elapsed) -ForegroundColor DarkGray
        Write-Host ''
        [void](Read-Host '  Enter - вернуться в меню')
    }

    while ($true) {
        Show-Menu
        $choice = (Read-Host '  >').Trim()

        if ($choice -eq '0' -or $choice -eq '') {
            Write-Host ''
            Write-Host '  Пока!' -ForegroundColor $accent
            Write-Host ''
            break
        }

        if ($choice -match '^[AaАа]$') {
            $selected = $names
        } else {
            $selected = @(foreach ($part in $choice -split '[,\s]+') {
                $n = 0
                if ([int]::TryParse($part, [ref]$n) -and $n -ge 1 -and $n -le $names.Count) { $names[$n - 1] }
                elseif ($part) { Write-Host "  Нет пункта '$part', пропускаю" -ForegroundColor Yellow }
            }) | Select-Object -Unique
        }
        if (-not $selected) { Start-Sleep -Seconds 2; continue }

        $sw = [Diagnostics.Stopwatch]::StartNew()
        $results = @()
        $i = 0
        foreach ($name in $selected) {
            $i++
            $results += [pscustomobject]@{ Name = $name; Status = (Install-App $name $i @($selected).Count) }
        }
        Show-Summary $results $sw.Elapsed
    }
}
