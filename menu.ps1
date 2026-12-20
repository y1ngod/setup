# Меню установки программ после переустановки Windows
# Запуск одной командой:  irm <ссылка-на-этот-файл> | iex

& {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

    # ── Список программ. Чтобы добавить свою, допишите строку (ID ищется: winget search название)
    $apps = @(
        @{ Name = 'Google Chrome'; Id = 'Google.Chrome';            Desc = 'браузер'; Exe = 'chrome.exe' }
        @{ Name = 'WinRAR';        Id = 'RARLab.WinRAR';            Desc = 'архиватор' }
        @{ Name = 'Telegram';      Id = 'Telegram.TelegramDesktop'; Desc = 'мессенджер' }
        @{ Name = 'Discord';       Id = 'Discord.Discord';          Desc = 'голосовой чат' }
        @{ Name = 'Steam';         Id = 'Valve.Steam';              Desc = 'магазин игр' }
        @{ Name = 'Spotify';       Id = 'Spotify.Spotify';          Desc = 'музыка' }
        @{ Name = 'OBS Studio';    Id = 'OBSProject.OBSStudio';     Desc = 'запись экрана и стримы' }
    )

    $W          = 60     # ширина рамки внутри
    $timeoutMin = 20     # если одна программа ставится дольше - прерываем
    $C = @{ Frame = 'DarkCyan'; Accent = 'Cyan'; Key = 'Yellow'; Dim = 'DarkGray'; Text = 'White'
            Ok = 'Green'; Bad = 'Red'; Warn = 'Yellow' }

    try { $Host.UI.RawUI.WindowTitle = 'Установка программ' } catch {}

    # ── Сведения о компьютере ─────────────────────────────────────────────
    $hasWinget = [bool](Get-Command winget -ErrorAction SilentlyContinue)
    $isAdmin   = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
                    [Security.Principal.WindowsBuiltInRole]::Administrator)
    $osName    = try { ((Get-CimInstance Win32_OperatingSystem).Caption -replace '^Microsoft\s+', '') } catch { 'Windows' }

    # Папка "Загрузки" (учитывает, если её перенесли на другой диск)
    $dl = $null
    try {
        $raw = (Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders' -ErrorAction Stop).'{374DE290-123F-4565-9164-39C4925E467B}'
        if ($raw) { $dl = [Environment]::ExpandEnvironmentVariables($raw) }
    } catch {}
    if (-not $dl) { $dl = Join-Path $env:USERPROFILE 'Downloads' }
    New-Item -ItemType Directory -Force -Path $dl | Out-Null

    function Get-Gpus {
        @(Get-CimInstance Win32_VideoController -ErrorAction SilentlyContinue | ForEach-Object {
            $isNv = ($_.Name -match 'NVIDIA') -or ($_.PNPDeviceID -match 'VEN_10DE')
            $ver  = $null
            if ($isNv -and $_.DriverVersion -and $_.Name -match 'NVIDIA') {
                # 32.0.16.1074 -> 610.74 (так версию пишет сама NVIDIA)
                $d = (($_.DriverVersion -split '\.')[-2..-1] -join '')
                if ($d.Length -ge 5) { $d = $d.Substring($d.Length - 5); $ver = $d.Insert(3, '.') }
            }
            [pscustomobject]@{
                Name   = if ($_.Name -notmatch 'NVIDIA' -and $isNv) { 'NVIDIA (драйвер не установлен)' } else { $_.Name }
                IsNv   = $isNv
                NvVer  = $ver
            }
        })
    }
    $gpus  = Get-Gpus
    $nvGpu = $gpus | Where-Object IsNv | Select-Object -First 1

    # ── winget: качать без "Оптимизации доставки" (она иногда виснет на 0%) ──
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

    # ── Рисование ─────────────────────────────────────────────────────────
    function S([string]$t, [string]$c = 'White') { [pscustomobject]@{ T = $t; C = $c } }

    function Write-Box([object[]]$seg) {
        $len = 0; foreach ($s in $seg) { $len += $s.T.Length }
        Write-Host '  │' -ForegroundColor $C.Frame -NoNewline
        foreach ($s in $seg) { Write-Host $s.T -ForegroundColor $s.C -NoNewline }
        Write-Host (' ' * [Math]::Max(0, $W - $len)) -NoNewline
        Write-Host '│' -ForegroundColor $C.Frame
    }

    function Write-Sep([string]$title, [string]$l = '├', [string]$r = '┤') {
        if ($title) {
            Write-Host "  $l─ " -ForegroundColor $C.Frame -NoNewline
            Write-Host $title -ForegroundColor $C.Accent -NoNewline
            Write-Host (' ' + ('─' * ($W - $title.Length - 3)) + $r) -ForegroundColor $C.Frame
        } else {
            Write-Host ('  ' + $l + ('─' * $W) + $r) -ForegroundColor $C.Frame
        }
    }

    function Write-Center([object[]]$seg) {
        $len = 0; foreach ($s in $seg) { $len += $s.T.Length }
        $lp = [Math]::Floor(($W - $len) / 2); $rp = $W - $len - $lp
        Write-Host '  ║' -ForegroundColor $C.Accent -NoNewline
        Write-Host (' ' * $lp) -NoNewline
        foreach ($s in $seg) { Write-Host $s.T -ForegroundColor $s.C -NoNewline }
        Write-Host (' ' * $rp) -NoNewline
        Write-Host '║' -ForegroundColor $C.Accent
    }

    function Write-Banner {
        Clear-Host
        Write-Host ''
        Write-Host ('  ╔' + ('═' * $W) + '╗') -ForegroundColor $C.Accent
        Write-Center @()
        Write-Center @((S '░▒▓█ ' 'DarkCyan'), (S 'УСТАНОВКА ПРОГРАММ' 'White'), (S ' █▓▒░' 'DarkCyan'))
        Write-Center @((S 'быстрая настройка после переустановки Windows' $C.Dim))
        Write-Center @()
        Write-Host ('  ╚' + ('═' * $W) + '╝') -ForegroundColor $C.Accent
        Write-Host '   ' -NoNewline
        Write-Host '■ ' -ForegroundColor $C.Accent -NoNewline; Write-Host $osName -ForegroundColor Gray -NoNewline
        Write-Host '   ■ ' -ForegroundColor $C.Accent -NoNewline; Write-Host 'Админ: ' -ForegroundColor Gray -NoNewline
        if ($isAdmin) { Write-Host 'да' -ForegroundColor $C.Ok -NoNewline } else { Write-Host 'нет' -ForegroundColor $C.Dim -NoNewline }
        if (-not $hasWinget) { Write-Host '   ■ ' -ForegroundColor $C.Accent -NoNewline; Write-Host 'winget не найден' -ForegroundColor $C.Warn -NoNewline }
        Write-Host ''
        Write-Host ''
    }

    function Read-Choice([string]$hint) {
        Write-Host ''
        if ($hint) { Write-Host "  $hint" -ForegroundColor $C.Dim }
        Write-Host '  ► ' -ForegroundColor $C.Accent -NoNewline
        return ([string](Read-Host)).Trim()
    }

    # ── Что уже установлено (одним запросом к winget) ──────────────────────
    function Get-Installed {
        $set = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
        if (-not $hasWinget) { return ,$set }
        $tmp = Join-Path $env:TEMP ('winget-export-' + [guid]::NewGuid() + '.json')
        try {
            $p = Start-Process winget -ArgumentList "export -o `"$tmp`" --accept-source-agreements" `
                    -NoNewWindow -PassThru -RedirectStandardOutput "$tmp.log"
            [void]$p.Handle
            if (-not $p.WaitForExit(90000)) { try { $p.Kill() } catch {} }
            if (Test-Path $tmp) {
                foreach ($id in (Get-Content $tmp -Raw | ConvertFrom-Json).Sources.Packages.PackageIdentifier) { [void]$set.Add($id) }
            }
        } catch {}
        Remove-Item $tmp, "$tmp.log" -ErrorAction SilentlyContinue
        return ,$set
    }

    function Update-Installed {
        Write-Host '  Проверяю, что уже установлено...' -ForegroundColor $C.Dim
        $script:installed = Get-Installed
    }

    # ── Запуск процесса с ожиданием и защитой от зависания ─────────────────
    function Invoke-Proc([string]$file, [string]$argStr, [switch]$Elevate) {
        $sp = @{ FilePath = $file; PassThru = $true }
        if ($argStr) { $sp.ArgumentList = $argStr }
        if ($Elevate) { $sp.Verb = 'RunAs' } else { $sp.NoNewWindow = $true }
        try { $p = Start-Process @sp } catch {
            Write-Host "  Не удалось запустить: $($_.Exception.Message)" -ForegroundColor $C.Bad
            return $null
        }
        [void]$p.Handle   # нужно, чтобы потом прочитать ExitCode
        if (-not $p.WaitForExit($timeoutMin * 60 * 1000)) {
            try { $p.Kill() } catch {}
            Write-Host "  Зависло дольше $timeoutMin мин, прерываю" -ForegroundColor $C.Bad
            return 'timeout'
        }
        return $p.ExitCode
    }

    # Куда ставить программу: Загрузки\<Название>
    function Get-TargetDir($app) {
        Join-Path $dl (($app.Name -replace '[\\/:*?"<>|]', '').Trim())
    }

    # Где программа реально оказалась (по записи в "Приложения -> Установленные")
    function Find-InstallDir($app) {
        $target = Get-TargetDir $app
        if ((Test-Path $target) -and (Get-ChildItem $target -Force -ErrorAction SilentlyContinue | Select-Object -First 1)) {
            return $target
        }
        $keys = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*',
                'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*',
                'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*'
        # сначала точное совпадение названия, потом "начинается с", потом "содержит"
        $entries = @(Get-ItemProperty $keys -ErrorAction SilentlyContinue |
            Where-Object { $_.DisplayName -like "*$($app.Name)*" } |
            Sort-Object { if ($_.DisplayName -eq $app.Name) { 0 } elseif ($_.DisplayName -like "$($app.Name)*") { 1 } else { 2 } })
        foreach ($e in $entries) {
            try {
                $p = $e.InstallLocation
                if (-not $p -and $e.UninstallString -and $e.UninstallString -notmatch '(?i)msiexec') {
                    $u = if ($e.UninstallString -match '^"([^"]+)"') { $matches[1] } else { ($e.UninstallString -split '\s+/')[0] }
                    $p = Split-Path $u
                }
                if (-not $p -and $e.DisplayIcon) { $p = Split-Path ((($e.DisplayIcon -split ',')[0]).Trim().Trim('"')) }
                if ($p) { return $p.Trim('"').TrimEnd('\') }
            } catch {}
        }
        # запасной путь: где лежит exe программы (App Paths)
        if ($app.Exe) {
            foreach ($root in 'HKLM:', 'HKCU:') {
                $ap = (Get-ItemProperty "$root\SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths\$($app.Exe)" -ErrorAction SilentlyContinue).'(default)'
                if ($ap) { return Split-Path $ap.Trim('"') }
            }
        }
        return $null
    }

    function Install-ChromeDirect {
        Write-Host '  ↓ Скачиваю Chrome с сайта Google...' -ForegroundColor $C.Accent
        $dir = Join-Path $env:TEMP ('chrome-setup-' + [guid]::NewGuid())
        New-Item -ItemType Directory -Path $dir | Out-Null
        $exe = Join-Path $dir 'chrome_installer.exe'
        try {
            $ProgressPreference = 'SilentlyContinue'
            Invoke-WebRequest 'https://dl.google.com/chrome/install/latest/chrome_installer.exe' -OutFile $exe -UseBasicParsing
            $code = Invoke-Proc $exe '/silent /install'
            return ($code -eq 0)
        } catch {
            Write-Host "  $($_.Exception.Message)" -ForegroundColor $C.Bad
            return $false
        } finally {
            Remove-Item -Recurse -Force $dir -ErrorAction SilentlyContinue
        }
    }

    function Install-App($app, [int]$n, [int]$total) {
        Write-Host ''
        Write-Host '  ━━ ' -ForegroundColor $C.Accent -NoNewline
        Write-Host "[$n/$total] " -ForegroundColor $C.Key -NoNewline
        Write-Host $app.Name -ForegroundColor $C.Text -NoNewline
        Write-Host (' ' + ('━' * [Math]::Max(3, $W - $app.Name.Length - 8))) -ForegroundColor $C.Accent

        if ($script:installed.Contains($app.Id)) {
            Write-Host '  Уже установлено, пропускаю' -ForegroundColor $C.Dim
            return 'already'
        }
        if (-not $hasWinget) {
            if ($app.Id -eq 'Google.Chrome') { if (Install-ChromeDirect) { return 'ok' } else { return 'fail' } }
            return 'nowinget'
        }

        $target = Get-TargetDir $app
        Write-Host '  Папка: ' -ForegroundColor $C.Dim -NoNewline
        Write-Host $target -ForegroundColor Gray
        $base = "install --id $($app.Id) -e --silent --accept-source-agreements --accept-package-agreements"
        $code = Invoke-Proc 'winget' "$base --location `"$target`""
        if ($code -notin 0, -1978335189, -1978335212, 'timeout') {
            # некоторые установщики не умеют ставить в выбранную папку
            Write-Host '  В выбранную папку не вышло, ставлю в стандартное место...' -ForegroundColor $C.Warn
            $code = Invoke-Proc 'winget' $base
        }
        # пустую папку, если программа в неё ничего не положила, убираем
        if ((Test-Path $target) -and -not (Get-ChildItem $target -Force -ErrorAction SilentlyContinue | Select-Object -First 1)) {
            Remove-Item $target -Force -ErrorAction SilentlyContinue
        }
        $status = switch ($code) {
            0           { 'ok' }
            -1978335189 { 'already' }   # уже установлено, обновлений нет
            -1978335212 { 'notfound' }  # пакет не найден
            default     { 'fail' }
        }
        if ($app.Id -eq 'Google.Chrome' -and $status -eq 'fail') {
            if (Install-ChromeDirect) { $status = 'ok' }
        }
        return $status
    }

    # ── Экраны ────────────────────────────────────────────────────────────
    function Show-Menu {
        Write-Banner
        Write-Sep 'ПРОГРАММЫ' '┌' '┐'
        for ($i = 0; $i -lt $apps.Count; $i++) {
            $a   = $apps[$i]
            $num = "$($i + 1)"
            $seg = @((S '  [' $C.Dim), (S $num $C.Key), (S ']  ' $C.Dim),
                     (S $a.Name.PadRight(15) $C.Text), (S $a.Desc.PadRight(25 - $num.Length) $C.Dim))
            if ($script:installed.Contains($a.Id)) { $seg += S '√ установлен' $C.Ok }
            Write-Box $seg
        }
        Write-Sep 'ДРАЙВЕРЫ'
        $nvDesc = if ($nvGpu) { $nvGpu.Name -replace '^NVIDIA\s+(GeForce\s+)?', '' } else { 'сайт драйверов' }
        Write-Box @((S '  [' $C.Dim), (S 'N' $C.Key), (S ']  ' $C.Dim), (S 'NVIDIA'.PadRight(15) 'Green'), (S $nvDesc $C.Dim))
        Write-Sep 'ДЕЙСТВИЯ'
        Write-Box @((S '  [' $C.Dim), (S 'A' 'Green'), (S ']  ' $C.Dim), (S 'Установить всё' 'Green'))
        Write-Box @((S '  [' $C.Dim), (S 'D' $C.Key), (S ']  ' $C.Dim), (S 'Открыть папку "Загрузки"' $C.Text))
        Write-Box @((S '  [' $C.Dim), (S '0' 'Red'), (S ']  ' $C.Dim), (S 'Выход' 'Gray'))
        Write-Sep '' '└' '┘'
        Write-Host '   Программы ставятся в: ' -ForegroundColor $C.Dim -NoNewline
        Write-Host "$dl\<название>" -ForegroundColor Gray
    }

    function Show-Nvidia {
        while ($true) {
            Write-Banner
            Write-Sep 'ВИДЕОКАРТА' '┌' '┐'
            if (-not $gpus) { Write-Box @((S '  не удалось определить' $C.Dim)) }
            foreach ($g in $gpus) {
                $nm  = if ($g.Name.Length -gt 36) { $g.Name.Substring(0, 36) } else { $g.Name }
                $col = if ($g.IsNv) { 'Green' } else { 'Gray' }
                $seg = @((S '  ■ ' $col), (S $nm.PadRight(38) $C.Text))
                if ($g.NvVer) { $seg += S "драйвер $($g.NvVer)" $C.Dim }
                Write-Box $seg
            }
            if (-not $nvGpu) {
                Write-Box @((S '  ! Видеокарта NVIDIA не найдена' $C.Warn))
            }
            Write-Sep 'NVIDIA'
            Write-Box @((S '  [' $C.Dim), (S '1' $C.Key), (S ']  ' $C.Dim), (S 'Сайт драйверов NVIDIA' $C.Text), (S '  (поиск по модели)' $C.Dim))
            Write-Box @((S '  [' $C.Dim), (S '2' $C.Key), (S ']  ' $C.Dim), (S 'NVIDIA App' $C.Text), (S '  (сама находит и обновляет)' $C.Dim))
            Write-Box @((S '  [' $C.Dim), (S '0' 'Red'), (S ']  ' $C.Dim), (S 'Назад' 'Gray'))
            Write-Sep '' '└' '┘'

            $ch = Read-Choice ''
            switch ($ch) {
                '1' {
                    if ($nvGpu -and $nvGpu.Name -match 'NVIDIA\s') {
                        try { Set-Clipboard -Value $nvGpu.Name; Write-Host "  Название скопировано: $($nvGpu.Name) (Ctrl+V)" -ForegroundColor $C.Ok } catch {}
                    }
                    Write-Host '  Открываю сайт в браузере...' -ForegroundColor $C.Accent
                    Start-Process 'https://www.nvidia.com/ru-ru/drivers/'
                    Start-Sleep -Seconds 2
                }
                '2' {
                    Write-Host '  Открываю страницу NVIDIA App в браузере...' -ForegroundColor $C.Accent
                    Start-Process 'https://www.nvidia.com/ru-ru/software/nvidia-app/'
                    Start-Sleep -Seconds 2
                }
                default { return }
            }
        }
    }

    function Show-Summary($results, [TimeSpan]$elapsed) {
        Write-Host ''
        Write-Sep 'ИТОГ' '┌' '┐'
        foreach ($r in $results) {
            switch ($r.Status) {
                'ok'       { $mark = '√'; $sc = $C.Ok;   $msg = 'установлено' }
                'already'  { $mark = '='; $sc = 'Cyan';  $msg = 'уже было' }
                'notfound' { $mark = '?'; $sc = $C.Warn; $msg = 'не найдено' }
                'nowinget' { $mark = '-'; $sc = $C.Warn; $msg = 'нужен winget' }
                default    { $mark = '×'; $sc = $C.Bad;  $msg = 'ошибка' }
            }
            $left = "  $mark  $($r.Name)"
            $gap  = [Math]::Max(1, $W - $left.Length - $msg.Length - 2)
            Write-Box @((S "  $mark  " $sc), (S $r.Name $C.Text), (S ((' ' * $gap) + $msg) $sc))
            if ($r.Path) {
                $inDl  = $r.Path.StartsWith($dl, [StringComparison]::OrdinalIgnoreCase)
                $tag   = if ($inDl) { '' } else { '  (стандартное место)' }
                $max   = $W - 9 - $tag.Length
                $shown = if ($r.Path.Length -gt $max) { '…' + $r.Path.Substring($r.Path.Length - $max + 1) } else { $r.Path }
                $pc    = if ($inDl) { $C.Ok } else { 'Gray' }
                Write-Box @((S '     → ' $C.Dim), (S $shown $pc), (S $tag $C.Dim))
            }
        }
        Write-Sep '' '└' '┘'
        Write-Host ('   Время: {0:mm\:ss}' -f $elapsed) -ForegroundColor $C.Dim
        Write-Host ''
        Write-Host '  Enter - вернуться в меню ' -ForegroundColor $C.Dim -NoNewline
        [void](Read-Host)
    }

    # ── Главный цикл ──────────────────────────────────────────────────────
    Write-Banner
    Update-Installed

    while ($true) {
        Show-Menu
        $choice = Read-Choice 'Номера через запятую (например 1,3,5) или буква'

        if ($choice -eq '0' -or $choice -eq '') {
            Write-Host ''
            Write-Host '  Пока!' -ForegroundColor $C.Accent
            Write-Host ''
            break
        }
        # буквы принимаются и в русской раскладке (Ф = A, Т = N, В = D)
        if ($choice -match '^[NnТт]$') { Show-Nvidia; continue }
        if ($choice -match '^[DdВв]$') { Start-Process explorer.exe $dl; continue }

        if ($choice -match '^[AaАаФф]$') {
            $selected = $apps
        } else {
            $bad = @()
            $selected = @(foreach ($part in $choice -split '[,\s]+') {
                $n = 0
                if ([int]::TryParse($part, [ref]$n) -and $n -ge 1 -and $n -le $apps.Count) { $apps[$n - 1] }
                elseif ($part) { $bad += $part }
            })
            $selected = @($selected | Sort-Object { $_.Name } -Unique | Sort-Object { [array]::IndexOf($apps, $_) })
            if ($bad) { Write-Host "  Нет пунктов: $($bad -join ', ') - пропускаю" -ForegroundColor $C.Warn; Start-Sleep -Seconds 1 }
        }
        if (-not $selected) { continue }

        $sw = [Diagnostics.Stopwatch]::StartNew()
        $results = @()
        $i = 0
        foreach ($app in $selected) {
            $i++
            $st   = Install-App $app $i $selected.Count
            $path = if ($st -in 'ok', 'already') { Find-InstallDir $app } else { $null }
            $results += [pscustomobject]@{ Name = $app.Name; Status = $st; Path = $path }
        }
        Update-Installed
        Show-Summary $results $sw.Elapsed
    }
}
