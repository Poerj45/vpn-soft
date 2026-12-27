# VPN Soft: выбранные программы и их сайты выходят в интернет только через ваш сервер, остальной компьютер - как обычно.
#   программа -> ProxiFyre -> клиент sg-client.exe (127.0.0.1:10818) -> сервер выхода.
# Запрет Windows (WFP): программы из списка выходят в интернет, только пока ProxiFyre их ведёт, иначе они без связи.
# Страж проверяет это каждые 0,5 с и выключает клиент, если выход не через ваш сервер. IPv6 программ из списка блокирует клиент.
# Наоборот: программа прямого выхода ($DirectApp) идёт мимо VPN, через клиент vpnsoft-direct.exe (127.0.0.1:10819).
# Сайты из списка: в Chrome, Edge и Яндекс Браузере - политика браузера, во всех остальных программах - правило имён Windows (NRPT)
# и свой клиент vpnsoft-sites.exe (127.10.81.53 - имена, 127.10.81.1 - сами сайты). Остальные адреса компьютера они не трогают.
# Адреса серверов и ключи в этом файле не хранятся: они в папке sg-client рядом и в настройках клиента на компьютере.
# Запуск: «Запустить VPN Soft.cmd» на уровень выше этой папки.

param([switch]$Rollback, [switch]$Install)      # -Rollback: «Вернуть прежнюю версию.cmd»; -Install: установка сразу после скачанного обновления

if ($ExecutionContext.SessionState.LanguageMode -ne 'FullLanguage') {
    Write-Host 'Windows на этом компьютере не даёт запускать такие программы (ограничен PowerShell). VPN Soft здесь не поставить. Ничего не изменено.'
    [void](Read-Host 'Enter - закрыть'); exit
}
$me = [Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
if (-not $me.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Start-Process powershell.exe -Verb RunAs -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`"$(if ($Rollback) { ' -Rollback' } elseif ($Install) { ' -Install' })"
    exit
}

$Root      = $PSScriptRoot
# sg-client\local.json - то, что есть только у этого владельца: exitIp и exitName (сервер выхода, пишет первая установка), oldName (прежнее имя программы,
# если она стояла раньше), directMask. Файл не публикуется, обновление его не трогает.
$LocalFile = Join-Path $Root 'sg-client\local.json'
$Here      = $null
try { if (Test-Path -LiteralPath $LocalFile) { $Here = Get-Content -LiteralPath $LocalFile -Raw -Encoding UTF8 | ConvertFrom-Json } } catch {}
$StdName   = if ($Here.exitName) { [string]$Here.exitName } else { 'VPN' }
$StdIp     = if ("$($Here.exitIp)" -match '^\d{1,3}(\.\d{1,3}){3}$') { [string]$Here.exitIp } else { '' }
$Port      = 10818
$SgcProg   = 'C:\Program Files\SG-Client'
$SgcData   = 'C:\ProgramData\SG-Client'
$SgcTask   = 'SG-Client ChatGPT'
$Num       = 15
$Build     = "сборка $Num"
$PfSvc     = 'ProxiFyreService'
$GuardDir  = 'C:\ProgramData\ChatGPT-Guard'
$GuardTask = 'ChatGPT-Guard'
$PrevDir   = Join-Path $GuardDir 'previous'      # копия версии, которая стояла до VPN Soft: из неё делается откат
# Откат на прежнюю сборку: её установщик берётся из копии в $BuildsDir, а для сборок без такой копии - из архива рядом с этим файлом,
# и тогда его контрольная сумма должна быть в этом списке.
$BackSha   = @{ 5 = '34A66EFC3EBB39E7B83ED6EFC7B430ACCEF53616BF94DE94CDF68ECF9EC8B3BA'; 8 = '1600D8C90233D69D3A3EAC3AEA285302474F4C291E77C40453DB52D5EAFEB94F' }
$BuildsDir  = Join-Path $GuardDir 'builds'
$BeforeFile = Join-Path $GuardDir 'before.txt'       # что стояло до этой сборки: её номер, old или none
$BackMark   = Join-Path $GuardDir 'rollback.txt'     # откат начат и не закончен, внутри номер сборки
$BackDir    = Join-Path $GuardDir 'rollback-build'   # распакованный установщик на время отката, только для администраторов
$OffFile    = Join-Path $GuardDir 'off.txt'          # выключено в меню: Страж не даёт разрешения, клиент остановлен
# Обновление: страница на GitHub, ветка main. Пустой адрес или ключ - проверки новой версии нет.
$Repo       = 'Poerj45/vpn-soft'      # владелец/репозиторий
$UpdateKey  = '<RSAKeyValue><Modulus>rXkXGAGy9pGeEM6HhF+iYzbKiFz5VoRicbW/n9CbS81gur3X1axtg8aVIOKfk5G9R1tMS+idICgu4poW8SgGI4HUYdjpNoP5itZNKSI44X9tooENI0qpQG7CzpdSnoinsWy50fdkQjv/y4ZEkpfrbF1Whm6a9kJUL5J/97Rkguc0/mmUmz/B7387quRCp8KolIGrvC7FdZE7iM1M2Wxxx60Dv08V1uKNtkzlL+89Tn83l/QfzvydOveGfBDjcBfZtGfICdhE2cH/Yz+dfliiMIzolaZTpQx/w/73TQ5T8o3cQLaAKcWSvVXB2gKCIucfVgSTLtV3CShhtr93i9j9hAZ8O1Wxi5+xYZ+3fQmTHkBIXm9uV/C+jf72gMv/8YC0bYjKuF2WPTlor6GHpbiEZ1mh9JCWTJBcuSogxpxIv2VAImFetHfPcEzjZKfg2327l6V5tJe1rWPOxdK4VdFCNzBWMFG8BCRX5UN3zaVYRij6civ7WZZsaeUoScjFKbTx</Modulus><Exponent>AQAB</Exponent></RSAKeyValue>'      # открытый ключ подписи, <RSAKeyValue>...
$TrayDir   = Join-Path $env:LOCALAPPDATA 'VPN-Soft'
$TrayLnk   = Join-Path ([Environment]::GetFolderPath('Startup')) 'VPN Soft - значок.lnk'
$Probe     = 'vpnsoft-test'
$NewProbe  = $Probe
# Прежнее имя программы нужно, только чтобы убрать её значок и узнать её правило. Нет имени - пути ведут в никуда.
$OldName    = [string]$Here.oldName
$OldProbe   = if ($OldName) { $OldName.ToLower().Replace(' ', '') + '-test' } else { 'vpnsoft-none' }
$OldTrayDir = Join-Path $env:LOCALAPPDATA $(if ($OldName) { $OldName.Replace(' ', '-') } else { 'VPN-Soft.none' })
$OldTrayLnk = Join-Path ([Environment]::GetFolderPath('Startup')) "$(if ($OldName) { $OldName } else { 'VPN Soft.none' }) - значок.lnk"
$AppGroups = @(
    ,@('ChatGPT','Codex')
    ,@('Gemini','Antigravity')
    ,@('Claude')
    ,@('Kimi')
    ,@('Devin')
    ,@('Chaty')      # программа чатов: cloudflared.exe и node.exe в %LOCALAPPDATA%\Chaty
    ,@('Discord')
    ,@('Blizzard')   # Battle.net, World of Warcraft и всё, что они запускают
    ,@('Manus')      # вместе с Cue
    ,@('Telegram')
    ,@('Microsoft Store')      # только окно Store: загрузку и установку ведут службы Windows, они идут как раньше
    ,@('RuTracker')      # только сайт
)
$DefaultApps = @($AppGroups | ForEach-Object { $_ })
$BaseApps    = $DefaultApps      # записанные здесь; остальные приходят со страницы (Import-List)
# Только сайт, программы нет. Имя не ищется в путях ($siteNames в $MatchCode): папку могут звать так же.
$SiteOnly    = @('RuTracker')
$CodexHelpers = @('codex-computer-use-swift','codex-windows-sandbox-server','codex-windows-sandbox-service')
# Старые общие маски перекрывают оба приложения. Сохраняем их только при выборе обоих.
$SharedMasks = @('C:\Program Files\WindowsApps\OpenAI.', '\OpenAI\')
# Имя без косой черты ProxiFyre сравнивает с именем exe, а с косой чертой - с полным путём. У чатов exe называются
# cloudflared и node, поэтому правило пишется на папку: другие node.exe на компьютере оно не трогает.
$ChatMask = '\Chaty\'
$DiscordMask = '\Discord\'
# Страж и запрет Windows ищут имя программы во всём пути («Kimi» находит и «Kimi Code.exe»), а ProxiFyre имя без косой
# черты сравнивает с именем exe целиком. Это была бы дыра: разрешение Windows общее, и часть программы с другим именем могла бы
# выйти мимо VPN. Поэтому к каждому имени добавляются папки «\имя» и «\.имя» (\Kimi Code\, \.codex\plugins\), ниже - особые
# случаи, а остальные файлы программы Write-PfConfig вписывает полным путём. Чего правило всё равно не знает, тому Страж ставит
# запрет сильнее разрешения (Test-Routed в $MatchCode).
$AppMasks = [ordered]@{
    'ChatGPT' = @('\OpenAI.ChatGPT', '\openai.exe')
    'Codex'   = @('\OpenAI.Codex', '\openai.exe')      # openai.exe - команда из пакета Python
    'Claude'  = @('\AnthropicClaude\')
    'Devin'   = @('\windsurf', '\.windsurf', '\.codeium')      # прежние имена Devin, вместе с установщиком
    'Chaty'   = @($ChatMask)
    'Discord' = @($DiscordMask)
    # Коротких имён «Wow», «Agent» и «Cue» здесь быть не должно: «wow» есть в пути C:\Windows\SysWOW64, «cue» - в iCUE и rescue.
    'Blizzard' = @('\Battle.net', '\World of Warcraft\')
    'Manus'   = @('\ManusAI.', '\Manus\', '\.manus\', '\.manus-', '\manus-', '\ManusSandbox', '\.cue\')
    # обычная установка, переносная и из Microsoft Store. Папку «\Telegram Desktop\» целиком не брать: в такую же Telegram складывает скачанное
    'Telegram' = @('\Telegram.exe', '\Roaming\Telegram Desktop\', '\TelegramMessengerLLP.')
    'Microsoft Store' = @('\Microsoft.WindowsStore_', '\Microsoft.StorePurchaseApp_', '\Microsoft.DesktopAppInstaller_')
}
# Для этих имён папка «\имя» без продолжения не пишется: «\Manus» поймала бы чужую программу Manuskript. Их папки - в $AppMasks.
# Имя «Telegram» Страж и запрет Windows не ищут в пути совсем (Test-Match, Find-ProgramExe): только маски.
$PlainApps = @('Manus', 'Telegram', 'Microsoft Store') + $SiteOnly
$AllMasks = @($AppMasks.Values | ForEach-Object { $_ } | Select-Object -Unique)
# Прямой выход. Правило - по имени WorkDesk.exe и всему, что он запустил: сам WorkDesk работает в pythonw.exe,
# и так другие программы на Python не задеваются. Вторая строка - папка пробного браузера WorkDesk.
# Программа из списка, запущенная из WorkDesk, остаётся на VPN: её собственное правило стоит раньше.
$DirectApp   = 'WorkDesk'
$DirectMask  = [string]$Here.directMask
$DirectId    = 'vpnsoft-direct'
$DirectPort  = 10819
$DirectExe   = "$SgcProg\vpnsoft-direct.exe"      # тот же Xray под другим именем: остановка sg-client его не трогает
$DirectCfg   = "$SgcData\direct-config.json"
$DirectTask  = 'VPN Soft direct'
$DirectProbe = 'vpnsoft-direct-test'
# Сайты из списка в любой программе. Windows спрашивает имена только этих сайтов у $WebDns, ответ всегда $WebIp, а там клиент по имени
# сайта ведёт соединение в основной клиент (выход). Списка сайтов в его настройках нет, поэтому новый сайт его не перезапускает.
$WebId   = 'vpnsoft-sites'
$WebExe  = "$SgcProg\$WebId.exe"
$WebCfg  = "$SgcData\sites-config.json"
$WebTask = 'VPN Soft sites'
$WebDns  = '127.10.81.53'
$WebIp   = '127.10.81.1'
$WebNote = 'VPN Soft'      # по этой пометке узнаём свои правила имён
$WebList = "$SgcData\sites-names.txt"      # какие правила имён нужны: по нему Страж убирает их, пока клиент сайтов не отвечает, и возвращает
$WebBusy = Join-Path $GuardDir 'sites.busy'      # меню само занято сайтами, Страж в них не вмешивается (не дольше 2 минут)
# Только в браузере: здесь программам нужны другие порты (игры Blizzard, голос) или это нужно самой VPN Soft (обновление, проверка адреса).
$WebOnly = @('battle.net', 'blizzard.com', 'worldofwarcraft.com', 'discord.media', 'livekit.cloud', 'github.com', 'githubusercontent.com', 'ipify.org', 'amazonaws.com')
# Сайт, который добавил пользователь, лежит в правиле ProxiFyre с этой приставкой: такого имени файла в Windows не бывает
$OwnMark = 'site:'
# Новые программы: обновление добавляет их в уже существующий список один раз. Убрали в меню - больше не вернутся.
$NewApps     = @('Discord', 'Blizzard', 'Manus', 'Chaty', 'Telegram', 'Microsoft Store', 'RuTracker')
$OfferedFile = Join-Path $GuardDir 'offered-apps.txt'
# Новое в списке приходит со страницы файлом list.json, сама программа при этом не меняется. Проверенная копия и выписка для Стража:
$ListFile    = Join-Path $GuardDir 'list.json'
$ListGuard   = Join-Path $GuardDir 'list-guard.txt'
$ListNum     = 0
$newList     = $null
# Сайты по доменам: YouTube и сайты выбранных сервисов. Политика ProxySettings в Chrome, Edge и Яндекс
# Браузере: сайты из списка идут в клиент (VPN), остальные - как раньше. Запасного пути нет: клиент не работает - сайт не
# открывается. Свою запись узнаём по метке в начале; метка одна для всех сборок, чтобы они понимали записи друг друга.
$PolicyRoot = 'HKLM:\SOFTWARE\Policies'
$PolicyUser = 'HKCU:\SOFTWARE\Policies'
$YtFile     = Join-Path $GuardDir 'youtube.json'
$YtMark     = '/*VPN Soft YouTube*/'
$YtKeys     = [ordered]@{ 'Chrome' = 'Google\Chrome'; 'Edge' = 'Microsoft\Edge'; 'Яндекс Браузер' = 'YandexBrowser' }
$YtDomains  = @('youtube.com', 'youtu.be', 'youtube-nocookie.com', 'youtubekids.com', 'googlevideo.com', 'ytimg.com', 'ggpht.com', 'yt.be',
                'yt3.googleusercontent.com', 'youtubei.googleapis.com', 'youtube.googleapis.com', 'youtubeembeddedplayer.googleapis.com',
                'jnn-pa.googleapis.com')
# Сервис -> его сайты. Совпадает сам домен и всё под ним. Общие домены Google, Cloudflare и Microsoft сюда не вносить:
# через них ходят чужие сайты. accounts.google.com общий для всех, поэтому его здесь нет.
$OpenAiSites = @('chatgpt.com', 'chat.com', 'openai.com', 'openai.org', 'sora.com', 'chatgpt.site', 'oaistatic.com', 'oaiusercontent.com',
                 'oaistatsig.com', 'chatgpt.livekit.cloud', 'host.livekit.cloud', 'turn.livekit.cloud',
                 'openaiassets.blob.core.windows.net', 'oaisidekickupdates.blob.core.windows.net')
$SiteDomains = [ordered]@{
    'Claude'      = @('claude.ai', 'claude.com', 'claude.site', 'claude.dev', 'claude.app', 'clau.de', 'anthropic.com',
                      'claudeusercontent.com', 'claudemcpcontent.com')
    'ChatGPT'     = $OpenAiSites
    'Codex'       = $OpenAiSites
    'Kimi'        = @('kimi.com', 'kimi.ai', 'moonshot.cn', 'moonshot.ai')
    'Devin'       = @('devin.ai', 'cognition.ai', 'cognition.com', 'devinenterprise.com', 'devinapps.com', 'devinusercontent.com',
                      'devinstatus.com', 'watchdevinwork.com', 'windsurf.com', 'windsurf.build', 'codeium.com', 'codeiumdata.com')
    'Discord'     = @('discord.com', 'discord.gg', 'discord.media', 'discord.co', 'discord.dev', 'discord.gift', 'discord.gifts',
                      'discord.new', 'discordapp.com', 'discordapp.net', 'discordcdn.com', 'discordactivities.com',
                      'discord-activities.com', 'discordsays.com', 'discordstatus.com', 'dis.gd',
                      'discord-attachments-uploads-prd.storage.googleapis.com')
    'Gemini'      = @('gemini.google.com', 'gemini.google', 'bard.google.com', 'gemini.gstatic.com', 'aistudio.google.com', 'ai.google.dev',
                      'geminiweb-pa.clients.google.com', 'geminiweb-pa.clients6.google.com', 'generativelanguage.googleapis.com',
                      'alkalimakersuite-pa.clients6.google.com')
    'Antigravity' = @('antigravity.google', 'antigravity.google.com', 'antigravity-unleash.goog', 'cloudcode-pa.googleapis.com',
                      'daily-cloudcode-pa.googleapis.com', 'antigravity-hub-auto-updater-974169037036.us-central1.run.app',
                      'antigravity-ide-auto-updater-974169037036.us-central1.run.app')
    # раздача игр Blizzard (akamaihd.net, llnwd.net) не вписана: домены общие, а лаунчер и так идёт через выход целиком
    'Blizzard'    = @('battle.net', 'blizzard.com', 'worldofwarcraft.com')
    'Manus'       = @('manus.im', 'manus.ai', 'manus.space', 'manuscdn.com', 'manususercontent.com', 'butterfly-effect.dev', 'cue.im',
                      'manus.go.link', 'cue-app.go.link')
    'Telegram'    = @('telegram.org', 't.me', 'telegram.me', 'telegram.dog', 'telegram.space', 'tg.dev', 'tx.me', 'telesco.pe', 'telegra.ph',
                      'graph.org', 'tdesktop.com', 'cdn-telegram.org', 'telegram-cdn.org', 'comments.app', 'contest.com', 'fragment.com',
                      'quiz.directory', 'usercontent.dev')
    'RuTracker'   = @('rutracker.org', 'rutracker.net', 'rutracker.nl', 'rutracker.cc', 'rutracker.wiki', 't-ru.org')
}
# Страница «вы человек»: без неё вход на эти сайты может не пройти.
$HumanSites  = @('challenges.cloudflare.com', 'hcaptcha.com')
$HumanApps   = @('Claude', 'ChatGPT', 'Codex', 'Kimi', 'Devin', 'Discord', 'Manus', 'RuTracker')
# Страницы, где бывает голос: политика WebRtcIPHandlingUrl запрещает на них UDP мимо прокси. Голос по TCP идёт на голый IP,
# его ловит правило ipLit в Get-YtPac.
$VoicePages = [ordered]@{
    'Claude'      = @('claude.ai', 'claude.com')
    'ChatGPT'     = @('chatgpt.com', 'chat.com', 'openai.com', 'sora.com')
    'Codex'       = @('chatgpt.com', 'chat.com', 'openai.com', 'sora.com')
    'Kimi'        = @('kimi.com', 'kimi.ai')
    'Devin'       = @('devin.ai', 'windsurf.com')
    'Discord'     = @('discord.com', 'discordapp.com', 'discordsays.com', 'discordactivities.com')
    'Gemini'      = @('gemini.google.com', 'aistudio.google.com')
    'Antigravity' = @('antigravity.google')
    'Manus'       = @('manus.im', 'cue.im')
    'Telegram'    = @('telegram.org')
}
$DefaultsFile = Join-Path $GuardDir 'default-apps.txt'        # файл старых сборок, удаляется
# Сервер выхода: стандартный - из sg-client\config.json. Свой (ссылка vless://): настройки клиента -
# custom-config.json (папка клиента, только для администраторов), IP и имя выхода - exit.json (читают меню, Страж, значок).
$ExitFile  = Join-Path $GuardDir 'exit.json'
$CustomCfg = Join-Path $SgcData 'custom-config.json'
if (!$StdIp -and !(Test-Path $ExitFile)) {      # local.json нет: адрес выхода уже знает установленный Страж
    try { if ((Get-Content "$GuardDir\guard.ps1" -Raw -ErrorAction Stop) -match "(?m)^\`$exitIp\s+= '(\d{1,3}(\.\d{1,3}){3})'") { $StdIp = $Matches[1] } } catch {}
}
$ExitIp = $StdIp; $ExitName = $StdName
if (Test-Path $ExitFile) {
    try {
        $e = Get-Content $ExitFile -Raw -Encoding UTF8 | ConvertFrom-Json
        if ($e.ip -match '^\d{1,3}(\.\d{1,3}){3}$') { $ExitIp = [string]$e.ip; if ($e.name) { $ExitName = [string]$e.name } }
    } catch {}
}
$Forbidden = @('happ', 'happd', 'xray', 'sing-box', 'sg-client', 'sg-xray', 'proxifyre', 'proxifyreui', 'explorer',
               'svchost', 'system', 'lsass', 'csrss', 'winlogon', 'services', 'dwm', 'powershell', 'cmd', 'conhost',
               'googledrivefs', $Probe, $OldProbe, $DirectId, $DirectProbe, $WebId)
$Browsers  = @('chrome', 'msedge', 'firefox', 'opera', 'browser', 'brave', 'vivaldi')

# ---------------------------------------------------------------- журнал: что программа сделала и что случилось
# Всё, что видно в окне, ответы на вопросы, ошибки с местом в коде. Ссылка доступа и ключи вырезаются до записи. Сбой записи работе не мешает.
$LogDir  = Join-Path $env:ProgramData 'VPN Soft'
$LogFile = Join-Path $LogDir 'install.log'
$secrets = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
$errSeen = $null
function Add-Secrets($x, [string]$key = '') {      # значения из настроек клиента, которых в журнале быть не должно
    if ($null -eq $x) { return }
    if ($x -is [string]) { if ($key -in 'address', 'id', 'pass', 'password', 'publicKey', 'shortId', 'serverName', 'spiderX', 'path', 'host', 'serviceName' -and $x.Length -ge 5) { [void]$secrets.Add($x) }; return }
    if ($x -is [array]) { foreach ($i in $x) { Add-Secrets $i $key }; return }
    if ($x -is [Management.Automation.PSCustomObject]) { foreach ($p in $x.PSObject.Properties) { Add-Secrets $p.Value $p.Name } }
}
function Add-FileSecrets {
    foreach ($f in "$Root\sg-client\config.json", "$SgcData\config.json", $CustomCfg, $DirectCfg) {
        try { if (Test-Path -LiteralPath $f -ErrorAction SilentlyContinue) { Add-Secrets ([IO.File]::ReadAllText($f) | ConvertFrom-Json) } } catch {}
    }
}
function Add-LinkSecrets([string]$s) {
    try {
    if ($s.Length -ge 5) { [void]$secrets.Add($s) }
    foreach ($m in [regex]::Matches($s, '(?<=//|@|[?&](pbk|sid|sni|spx|path|host|serviceName|password)=)[^@?&#]{5,}')) {
        foreach ($v in $m.Value, ($m.Value -replace ':\d+/?$', ''), [Uri]::UnescapeDataString($m.Value)) { if ($v.Length -ge 5) { [void]$secrets.Add($v) } }
    }
    } catch {}
}
function Hide-Secrets([string]$t, $list) {
    $t = $t -replace '(?i)\b(vless|vmess|trojan|ss)://\S+', '[ссылка]' -replace '(client server route: ).*?( via )', '$1[адрес]$2'
    foreach ($x in @($list | Sort-Object Length -Descending)) { $t = [regex]::Replace($t, [regex]::Escape($x), '[скрыто]', 'IgnoreCase') }
    return ($t -replace '(?i)\b[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}\b', '[id]')
}
function Write-Journal([string]$t) {
    try {
        $rows = @()
        $new = @(); foreach ($e in $global:Error) { if ([object]::ReferenceEquals($e, $script:errSeen) -or $new.Count -ge 5) { break }; $new = @($e) + $new }
        foreach ($e in $new) {
            $i = $e.InvocationInfo; $msg = if ($e.Exception) { $e.Exception.Message } else { "$e" }
            $rows += "      ошибка внутри: $msg$(if ($i) { " | строка $($i.ScriptLineNumber): $("$($i.Line)".Trim())" })"
        }
        if ($t.Trim()) { $rows += $t.Trim() }
        if ($rows.Count) {
            if (!(Test-Path -LiteralPath $LogDir)) { [void](New-Item -ItemType Directory -Path $LogDir -Force) }
            if ((Test-Path -LiteralPath $LogFile) -and (Get-Item -LiteralPath $LogFile).Length -gt 1MB) { Move-Item -LiteralPath $LogFile "$LogFile.old" -Force }
            $at = Get-Date -Format 'dd.MM.yyyy HH:mm:ss'
            [IO.File]::AppendAllText($LogFile, (($rows | ForEach-Object { $x = (Hide-Secrets $_ $secrets) -replace '\s*[\r\n]+\s*', ' '; "$at  $($x.Substring(0, [Math]::Min(600, $x.Length)))`r`n" }) -join ''), (New-Object Text.UTF8Encoding $true))
        }
    } catch {}
    if ($global:Error.Count) { $script:errSeen = $global:Error[0] }
}
function Write-Host { param([Parameter(Position = 0)]$Object, $ForegroundColor, [switch]$NoNewline)
    Write-Journal "$Object"
    Microsoft.PowerShell.Utility\Write-Host @PSBoundParameters
}
function Read-Host { param([Parameter(Position = 0)]$Prompt, [switch]$AsSecureString)
    $a = Microsoft.PowerShell.Utility\Read-Host @PSBoundParameters
    Write-Journal "$Prompt -> $(if ($AsSecureString) { '(скрыто)' } elseif ($a) { $a } else { 'Enter' })"
    return $a
}
function Get-SacState { return (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\CI\Policy' -ErrorAction SilentlyContinue).VerifiedAndReputablePolicyState }      # 1 - Windows 11 пускает только известные ей программы
function Write-JournalStart {
    Add-FileSecrets
    $w = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction SilentlyContinue
    $net = (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\NET Framework Setup\NDP\v4\Full' -ErrorAction SilentlyContinue).Release
    Write-Journal "======== запуск: $Build$(if ($Install) { ', после обновления' } elseif ($Rollback) { ', откат' }); стоит: $(try { Get-InstalledBuild } catch { '?' }) (0 - ничего)"
    Write-Journal "Windows $($w.CurrentBuild).$($w.UBR) $($w.DisplayVersion) $($w.EditionID), $env:PROCESSOR_ARCHITECTURE, .NET $net, PowerShell $($PSVersionTable.PSVersion), контроль приложений: $(Get-SacState); папка: $Root"
}
# Сбор журналов в files\Журналы\<компьютер>.zip. Работает в фоне, никуда не отправляет, ключи вырезаны. Нельзя записать - молча пропускает.
function Read-Shared([string]$path, [int]$max) {      # конец файла, даже если его держит другая программа
    $fs = [IO.File]::Open($path, 'Open', 'Read', [IO.FileShare]'ReadWrite, Delete')
    try {
        $head = New-Object byte[] 2; $n = $fs.Read($head, 0, 2)
        $wide = $n -eq 2 -and $head[0] -eq 255 -and $head[1] -eq 254
        $from = [Math]::Max([long]0, $fs.Length - $max); $from -= $from % 2
        [void]$fs.Seek($from, 'Begin')
        $m = New-Object IO.MemoryStream; $fs.CopyTo($m); $b = $m.ToArray()
    } finally { $fs.Dispose() }
    if ($wide) { $t = [Text.Encoding]::Unicode.GetString($b) }
    else {
        $skip = 0; if ($from) { $skip = [Array]::IndexOf($b, [byte]10) + 1 }
        try { $t = (New-Object Text.UTF8Encoding $false, $true).GetString($b, $skip, $b.Length - $skip) } catch { $t = [Text.Encoding]::Default.GetString($b, $skip, $b.Length - $skip) }
    }
    return $t.TrimStart([char]0xFEFF)
}
function Get-StateText($a) {      # короткое состояние компьютера; каждая строка сама по себе, ошибка в одной не мешает другим
    $say = { param($name, $do) try { "== $name"; & $do | ForEach-Object { "   $_" } } catch { "   не прочиталось: $($_.Exception.Message)" } }
    "Собрано $(Get-Date -Format 'dd.MM.yyyy HH:mm:ss'), $($a.Head)"
    & $say 'меню' { $a.Facts }
    & $say 'включён с' { (Get-CimInstance Win32_OperatingSystem -ErrorAction Stop).LastBootUpTime }
    & $say 'служба' { foreach ($n in $a.Svc, 'ndisrd', 'BFE', 'WinDefend') { $s = Get-Service $n -ErrorAction SilentlyContinue; "$n $(if ($s) { "$($s.Status) $($s.StartType)" } else { 'нет' })" } }
    & $say 'задачи' { foreach ($n in $a.Tasks) { $t = Get-ScheduledTask -TaskName $n -ErrorAction SilentlyContinue; if ($t) { $i = $t | Get-ScheduledTaskInfo; "$n $($t.State), запуск $($i.LastRunTime), код $($i.LastTaskResult)" } else { "$n нет" } } }
    & $say 'файлы' { foreach ($f in $a.Files) { $i = Get-Item -LiteralPath $f -ErrorAction SilentlyContinue; "$f $(if ($i) { "$($i.Length) от $($i.LastWriteTime)" } else { 'нет' })" } }
    & $say 'политики браузеров' { foreach ($k in $a.Policies) { $i = Get-Item -LiteralPath $k -ErrorAction SilentlyContinue; "$k : $(if ($i) { @($i.GetValueNames()) -join ', ' } else { 'нет' })" } }
    & $say 'программы из списка' { "в списке: $($a.Apps -join ', ')"
        foreach ($r in 'HKLM:\SOFTWARE', 'HKLM:\SOFTWARE\WOW6432Node', 'HKCU:\SOFTWARE') { Get-ChildItem "$r\Microsoft\Windows\CurrentVersion\Uninstall" -ErrorAction SilentlyContinue | ForEach-Object { $n = [string]$_.GetValue('DisplayName'); if ($n -and @($a.Apps | Where-Object { $n -like "*$_*" }).Count) { "стоит: $n $($_.GetValue('DisplayVersion'))" } } }
        Get-ChildItem 'HKCU:\Software\Classes\Local Settings\Software\Microsoft\Windows\CurrentVersion\AppModel\Repository\Packages' -ErrorAction SilentlyContinue | ForEach-Object { $n = $_.PSChildName; if (@($a.Apps | Where-Object { $n -like "*$_*" }).Count) { "стоит: $n" } } }
    & $say 'сеть' { Get-NetAdapter -ErrorAction Stop | ForEach-Object { "$($_.Name) | $($_.InterfaceDescription) | $($_.Status)" }
        Get-NetRoute -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue | ForEach-Object { "маршрут: $($_.InterfaceAlias) через $($_.NextHop), метрика $($_.RouteMetric)" }
        $p = Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings' -ErrorAction SilentlyContinue; "прокси Windows: $([int]$p.ProxyEnable), сценарий: $([bool]$p.AutoConfigURL)" }
    & $say 'имена сайтов' { $r = @(Get-DnsClientNrptRule -ErrorAction Stop | Where-Object { $_.Comment -eq $a.Note }); "правил: $($r.Count), имён: $(@($r | ForEach-Object { $_.Namespace }).Count)" }
    & $say 'процессы' { Get-Process sg-client, vpnsoft-direct, vpnsoft-sites, ProxiFyre, GoogleDriveFS, Happ, happd, chrome, msedge -ErrorAction SilentlyContinue | Group-Object Name | ForEach-Object { "$($_.Name) $($_.Count)" } }
    & $say 'Защитник' { $m = Get-MpComputerStatus -ErrorAction Stop; "включён: $($m.AntivirusEnabled), постоянная защита: $($m.RealTimeProtectionEnabled)"
        Get-MpThreatDetection -ErrorAction SilentlyContinue | Where-Object { "$($_.Resources)" -match 'sg-client|xray|proxifyre|VPN Soft|ChatGPT-Guard|vpnsoft' } | Select-Object -Last 10 | ForEach-Object { "$($_.InitialDetectionTime) $($_.Resources -join '; ')" } }
}
function Save-LogPack($a) {
    try {
        Add-Type -AssemblyName System.IO.Compression
        $m = New-Object IO.MemoryStream
        $z = New-Object IO.Compression.ZipArchive $m, ([IO.Compression.ZipArchiveMode]::Create), $true
        $put = { param($name, $text) $st = $z.CreateEntry($name).Open(); $b = (New-Object Text.UTF8Encoding $true).GetPreamble() + [Text.Encoding]::UTF8.GetBytes((Hide-Secrets $text $a.Secrets)); $st.Write($b, 0, $b.Length); $st.Dispose() }
        & $put 'состояние.txt' ((Get-StateText $a) -join "`r`n")
        $used = @{}
        foreach ($mask in $a.Logs) {
            foreach ($f in @(Get-ChildItem -Path $mask -File -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 6)) {
                if ($used[$f.Name]) { continue }; $used[$f.Name] = $true
                try { & $put $f.Name (Read-Shared $f.FullName 400000) } catch { & $put "$($f.Name).нет.txt" $_.Exception.Message }
            }
        }
        $z.Dispose()
        [void](New-Item -ItemType Directory -Force -Path (Split-Path $a.To -Parent) -ErrorAction Stop)
        [IO.File]::WriteAllBytes("$($a.To).new", $m.ToArray())
        Move-Item -LiteralPath "$($a.To).new" $a.To -Force -ErrorAction Stop
    } catch {}
}
function Start-LogPack($facts) {      # в фоне: меню не ждёт
    try {
        $apps = @(try { Get-SelectedApps | ForEach-Object { $_ } } catch {})
        if ($pack -and !$pack.Ar.IsCompleted) { return $pack }
        if ($pack) { $pack.Ps.Dispose() }
        Add-FileSecrets
        $a = @{ To = (Join-Path $Root "Журналы\$env:COMPUTERNAME.zip"); Head = "$Build, список $ListNum, стоит $(try { Get-InstalledBuild } catch { '?' }), выход $ExitName"; Secrets = @($secrets)
            Facts = @($(if ($facts) { $facts.Keys | Sort-Object | ForEach-Object { "$_ = $($facts[$_])" } })); Svc = $PfSvc; Tasks = @($SgcTask, $GuardTask, $DirectTask, $WebTask); Note = $WebNote; Apps = $apps
            Files = @("$SgcProg\sg-client.exe", "$SgcData\config.json", "$GuardDir\guard.ps1", "$GuardDir\guard.alive", $OffFile, (Get-PfConfigPath), $TrayLnk)
            Policies = @(foreach ($r in $PolicyRoot, $PolicyUser) { foreach ($k in $YtKeys.Values) { "$r\$k" } })
            Logs = @("$LogFile*", "$GuardDir\guard.log*", "$TrayDir\*.log", "$TrayDir\tray-state.txt", (Join-Path (Split-Path (Get-PfConfigPath) -Parent) 'logs\*.txt'), "$env:TEMP\ProxiFyre_*.log") }
        $code = (@('Hide-Secrets', 'Read-Shared', 'Get-StateText', 'Save-LogPack') | ForEach-Object { "function $_ {" + (Get-Item "function:$_").Definition + '}' }) -join "`n"
        $ps = [powershell]::Create()
        [void]$ps.AddScript('param($a)' + "`n$code`nSave-LogPack `$a").AddArgument($a)
        return @{ Ps = $ps; Ar = $ps.BeginInvoke() }
    } catch { return $null }
}
function Wait-LogPack([int]$ms) { try { if ($pack) { [void]$pack.Ar.AsyncWaitHandle.WaitOne($ms) } } catch {} }

function Ok($t)    { Write-Host "  [OK] $t" -ForegroundColor Green }
function Bad($t)   { Write-Host "  [!!] $t" -ForegroundColor Red }
function Info($t)  { Write-Host "  [i]  $t" -ForegroundColor Yellow }
function Title($t) { Write-Host ''; Write-Host "=== $t ===" -ForegroundColor Cyan }
function Wait-Menu { Write-Host ''; [void](Read-Host 'Enter - вернуться в меню') }
function Show-Page([string]$title, [string[]]$about) {      # новый экран: заголовок и пояснение
    Clear-Host
    Title $title
    foreach ($x in $about) { Write-Host "  $x" -ForegroundColor Gray }
    Write-Host ''
}
function Show-Item([string]$key, [string]$name, [string]$note = '', [string]$color = 'White') {      # строка меню: цифра, что это, пояснение серым
    Write-Host ('  {0,2}  {1,-24}' -f $key, $name) -NoNewline -ForegroundColor $color
    Write-Host "  $note" -ForegroundColor DarkGray
}
function Ask-Yes($q) { $a = (Read-Host "$q  (Enter = да, н = нет)").Trim().ToLower(); return ($a -eq '' -or $a -eq 'д' -or $a -eq 'да' -or $a -eq 'y') }

# ---------------------------------------------------------------- ProxiFyre config
function Get-PfConfigPath {
    $w = Get-CimInstance Win32_Service -Filter "Name='$PfSvc'" -ErrorAction SilentlyContinue
    if ($w -and $w.PathName) {
        $exe = ($w.PathName -replace '^"([^"]+)".*$', '$1') -replace '^(\S+\.exe).*$', '$1'
        return (Join-Path (Split-Path $exe -Parent) 'app-config.json')
    }
    return 'C:\Program Files\ProxiFyre\app-config.json'
}
function Expand-AppRules($apps) {
    $apps
    if ($apps -contains 'Codex') { $CodexHelpers }
    if ($apps -contains 'Codex' -and $apps -contains 'ChatGPT') { $SharedMasks }
    foreach ($a in $apps) { if ($a -and $a -notin $PlainApps) { "\$a"; "\.$a" } }
    foreach ($a in $AppMasks.Keys) { if ($apps -contains $a) { $AppMasks[$a] } }
}
# Chaty в правиле всегда: поставят её позже - она сразу пойдёт через выход. А показывается, только если она есть на компьютере.
function Test-AppHere([string]$app) { return ($app -ne 'Chaty' -or (Test-Path -LiteralPath (Join-Path $env:LOCALAPPDATA 'Chaty'))) }
function Test-DirectHere { return [bool]((Test-Path -LiteralPath (Join-Path $env:LOCALAPPDATA "Programs\$DirectApp")) -or (Get-DirectState) -ne 'none') }
function Get-InstallApps {
    $selected = Get-SelectedApps
    if ($null -eq $selected) { return ,@($DefaultApps) }
    $offered = @(Get-OfferedApps)
    foreach ($n in $NewApps) { if ($n -notin $offered -and $n -notin $selected) { [void]$selected.Add($n) } }
    return ,$selected
}
function Get-OfferedApps { if (Test-Path -LiteralPath $OfferedFile) { Get-Content -LiteralPath $OfferedFile -Encoding UTF8 -ErrorAction SilentlyContinue | Where-Object { $_ } } }
function Save-OfferedApps($names) {      # запоминает, что программу уже добавляли (или убрали руками)
    try {
        $all = @(@(Get-OfferedApps) + @($names | Where-Object { $_ -in $NewApps }) | Where-Object { $_ } | Sort-Object -Unique)
        if (!$all.Count) { return }
        New-Item -ItemType Directory -Force -Path (Split-Path $OfferedFile -Parent) | Out-Null
        [IO.File]::WriteAllLines($OfferedFile, [string[]]$all, (New-Object Text.UTF8Encoding $false))
    } catch { Info "не записалась отметка о новых программах: $(Get-ErrText $_)" }
}
function Get-SelectedApps {
    $cfg = Get-PfConfigPath
    if (-not (Test-Path -LiteralPath $cfg -ErrorAction Stop)) { return $null }
    $j = Get-Content -LiteralPath $cfg -Raw -Encoding UTF8 -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop
    if (!(Find-ManagedProxy $j)) { return $null }
    $skip = $CodexHelpers + $SharedMasks + $AllMasks + $Probe + $OldProbe
    $out = New-Object System.Collections.ArrayList
    foreach ($n in @((Find-ManagedProxy $j).appNames)) {
        if (-not $n -or $n.Contains('\') -or $skip -contains $n.ToLower()) { continue }      # с косой чертой - папки и файлы, не программы
        if ($n -in $DefaultApps) { $n = $DefaultApps -eq $n | Select-Object -First 1 }
        if ($n -notin $out) { [void]$out.Add($n) }
    }
    return ,$out
}
function Write-PfConfig($extra, $files = @()) {      # $files - файлы программ на диске: что не покрыто именами и папками, пишется полным путём
    $script:Probe = $NewProbe
    $names = New-Object System.Collections.ArrayList
    $rules = @($Probe) + @(Expand-AppRules $extra)
    foreach ($n in ($rules + @($files | Where-Object { $_ -and !(Test-Routed $_ $rules) }))) {
        foreach ($v in @($n, $n.ToLower())) { if (-not $names.Contains($v)) { [void]$names.Add($v) } }
    }
    $cfg = [ordered]@{
        logLevel = 'Info'; bypassLan = $true
        proxies = @([ordered]@{
            appNames = @($names); includeChildren = $true
            socks5ProxyEndpoint = "127.0.0.1:$Port"; socks5Transport = 'TCP'
            supportedProtocols = @('TCP', 'UDP'); supportedAddressFamilies = @('IPv4', 'IPv6')
        })
        excludes = @()
    }
    $path = Get-PfConfigPath
    if (Test-Path -LiteralPath $path -ErrorAction Stop) {
        $existing = Get-Content -LiteralPath $path -Encoding UTF8 -Raw -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop
        $managed = Find-ManagedProxy $existing
        if ($managed) {
            $managed.appNames = @($names)
            # обе семьи адресов: IPv6 программ из списка тоже уходит в клиент, а клиент его блокирует - мимо выхода не уйдёт
            $managed | Add-Member -NotePropertyName supportedAddressFamilies -NotePropertyValue @('IPv4', 'IPv6') -Force
            # правило узнаётся по адресу клиента, метка не нужна (без неё его понимает и прежняя версия)
            if ($managed.id -and !$existing.dns) { $managed.PSObject.Properties.Remove('id') }
        } else {
            $existing.proxies = @($existing.proxies | Where-Object { $_ }) + $cfg.proxies
        }
        $cfg = $existing
    }
    $json = $cfg | ConvertTo-Json -Depth 100 -ErrorAction Stop
    [void]($json | ConvertFrom-Json -ErrorAction Stop)
    [IO.File]::WriteAllText($path, $json, (New-Object Text.UTF8Encoding $false))
    Ok "правило ProxiFyre записано: $path"
}
function Edit-RuleNames($add, $drop) {      # только для сайтов: правило лишь помнит выбор, поэтому ProxiFyre не перезапускается и ничего не закрывается
    $path = Get-PfConfigPath
    $j = Get-Content -LiteralPath $path -Encoding UTF8 -Raw -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop
    $m = Find-ManagedProxy $j
    if (!$m) { throw 'нет правила VPN Soft' }
    $m.appNames = @(@(@($m.appNames) + @($add)) | Where-Object { $_ -and $_ -notin $drop } | Select-Object -Unique)
    $json = $j | ConvertTo-Json -Depth 100 -ErrorAction Stop
    [void]($json | ConvertFrom-Json -ErrorAction Stop)
    [IO.File]::WriteAllText($path, $json, (New-Object Text.UTF8Encoding $false))
}
function Test-SiteOnly($names) { return !@($names | Where-Object { $_ -notin $SiteOnly }).Count }
function Set-Apps($apps, $added) {      # новый список программ: правило, запрет, сайты. $true - ProxiFyre работает
    $old = @(Get-RuleNames)
    $close = @(Expand-AppRules $apps | Where-Object { $_ -notin $old -and $_ -notin $SiteOnly })
    if (!$close.Count) {      # прибавились только сайты
        Edit-RuleNames @($added) @()
        Save-OfferedApps $added
        return [bool](Update-Sites)
    }
    $block = @(Get-BlockPaths (Expand-AppRules $apps))
    Add-WfpBlocksFor $block      # до правила: пока ProxiFyre перезапускается, новая программа тоже под запретом
    $started = Switch-Pf $close $apps $block
    Save-OfferedApps $added
    [void](Update-Sites)
    return [bool]$started
}
# Прямое правило в настройках ProxiFyre: 'on' - включено, 'off' - выключено в меню, 'none' - ещё не ставилось
function Get-DirectState {
    $path = Get-PfConfigPath
    if (!(Test-Path -LiteralPath $path -ErrorAction Stop)) { return 'none' }
    $j = Get-Content -LiteralPath $path -Encoding UTF8 -Raw -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop
    $r = @($j.proxies | Where-Object { $_.id -eq $DirectId })
    if (!$r.Count) { return 'none' }
    if ($r[0].enabled -eq $false) { return 'off' }
    return 'on'
}
function Write-DirectRule([string]$state) {
    $path = Get-PfConfigPath
    $j = Get-Content -LiteralPath $path -Encoding UTF8 -Raw -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop
    $list = @($j.proxies | Where-Object { $_ -and $_.id -ne $DirectId })
    if ($state -ne 'none') {
        $rule = [ordered]@{
            id = $DirectId; enabled = ($state -eq 'on')
            appNames = @(@($DirectApp, $DirectMask, $DirectProbe) | Where-Object { $_ }); includeChildren = $true
            socks5ProxyEndpoint = "127.0.0.1:$DirectPort"; socks5Transport = 'TCP'
            supportedProtocols = @('TCP', 'UDP'); supportedAddressFamilies = @('IPv4', 'IPv6')
        }
        if ($state -eq 'on') {
            $pass = Get-DirectPassword
            if (!$pass) { throw 'нет настроек клиента прямого выхода' }
            $rule.username = 'vpnsoft'; $rule.password = $pass
        }
        $list += [pscustomobject]$rule      # последним: совпало с двумя правилами - действует список
    }
    $j.proxies = @($list)
    $json = $j | ConvertTo-Json -Depth 100 -ErrorAction Stop
    [void]($json | ConvertFrom-Json -ErrorAction Stop)
    [IO.File]::WriteAllText($path, $json, (New-Object Text.UTF8Encoding $false))
}
function Get-RuleNames {
    $path = Get-PfConfigPath
    if (!(Test-Path -LiteralPath $path -ErrorAction Stop)) { return @() }
    $config = Get-Content -LiteralPath $path -Encoding UTF8 -Raw -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop
    return @((Find-ManagedProxy $config).appNames | Where-Object { $_ -and $_.Length -ge 4 } | Sort-Object -Unique)
}
function Get-PfRouterStart([datetime]$since) {   # время строки «Local Router instance started successfully» в журнале ProxiFyre после $since
    $fs = $null
    try {
        $fs = [IO.File]::Open((Join-Path (Split-Path (Get-PfConfigPath) -Parent) 'logs\logfile.txt'), [IO.FileMode]::Open,
            [IO.FileAccess]::Read, [IO.FileShare]'ReadWrite, Delete')
        $n = [int][Math]::Min($fs.Length, 256KB)
        [void]$fs.Seek(-$n, [IO.SeekOrigin]::End)
        $buf = New-Object byte[] $n
        $got = 0
        while ($got -lt $n) { $r = $fs.Read($buf, $got, $n - $got); if ($r -le 0) { break }; $got += $r }
        foreach ($l in ([Text.Encoding]::UTF8.GetString($buf, 0, $got) -split "`n")) {
            if ($l -notlike '*Local Router instance started successfully*' -or $l.Length -lt 24) { continue }
            $t = [datetime]::MinValue
            if ([datetime]::TryParseExact($l.Substring(0, 24), 'yyyy-MM-dd HH:mm:ss.ffff', [Globalization.CultureInfo]::InvariantCulture,
                    [Globalization.DateTimeStyles]::None, [ref]$t) -and $t -ge $since) { return $t }
        }
    } catch {
    } finally { if ($fs) { $fs.Dispose() } }
    return $null
}
# Служба ProxiFyre не запускается, если у группы «Прошедшие проверку» (Authenticated Users, S-1-5-11) нет права
# «Изменение» (M) на корень системного диска. Проверяет и пишет понятную подсказку с командой; сама права не меняет.
# $true - права в порядке, $false - права нет (подсказка выведена), $null - права прочитать не удалось.
function Test-RootAcl {
    $root = "$env:SystemDrive\"
    try { $rules = @((Get-Acl -LiteralPath $root -ErrorAction Stop).GetAccessRules($true, $true, [Security.Principal.SecurityIdentifier])) }
    catch { Info "права на $root прочитать не удалось: $(Get-ErrText $_)"; return $null }
    $ok = $false
    foreach ($r in $rules) {
        if ($r.IdentityReference.Value -ne 'S-1-5-11' -or $r.AccessControlType -ne 'Allow') { continue }
        # на корне диска Windows хранит права в «общем» виде (Get-Acl показывает -536805376) - переводим в обычные
        $m = [int64][int]$r.FileSystemRights
        if ($m -lt 0) { $m += 4294967296 }
        if ($m -band 268435456)  { $m = $m -bor 2032127 }     # GENERIC_ALL     -> полный доступ
        if ($m -band 2147483648) { $m = $m -bor 1179785 }     # GENERIC_READ    -> чтение
        if ($m -band 1073741824) { $m = $m -bor 1179926 }     # GENERIC_WRITE   -> запись
        if ($m -band 536870912)  { $m = $m -bor 1179808 }     # GENERIC_EXECUTE -> выполнение
        $inh = [int]$r.InheritanceFlags                       # 1 = папки (CI), 2 = файлы (OI)
        if ((($m -band 197055) -eq 197055) -and (($inh -band 3) -eq 3)) { $ok = $true }   # 197055 = Modify (M)
    }
    if ($ok) { Info "права на $root в порядке (у «Прошедших проверку» есть «Изменение») - причина не в них"; return $true }
    Bad "НАЙДЕНА ПРИЧИНА: на корне диска $root у группы «Прошедшие проверку» (Authenticated Users) нет права «Изменение» (M)."
    Bad 'Из-за этого служба ProxiFyre не запускается. Права на диск кто-то урезал (чистильщик, «твикер» или ручная настройка).'
    Write-Host '  Исправление (возвращает права Windows по умолчанию): откройте PowerShell или командную строку' -ForegroundColor Yellow
    Write-Host '  ОТ ИМЕНИ АДМИНИСТРАТОРА и выполните одну строку:' -ForegroundColor Yellow
    Write-Host ''
    Write-Host "      icacls $root /grant `"*S-1-5-11:(OI)(CI)(IO)M`" `"*S-1-5-11:(AD)`"" -ForegroundColor White
    Write-Host ''
    Write-Host '  Должно быть «Успешно обработано файлов: 1». Потом поставьте VPN Soft снова.' -ForegroundColor Yellow
    return $false
}
function Set-GuardPause([bool]$on) {   # меню само останавливает ProxiFyre: Страж пока не должен его запускать
    $f = Join-Path $GuardDir 'guard.pause'
    try {
        if ($on) { if (Test-Path $GuardDir) { [IO.File]::WriteAllText($f, '') } }
        else { [IO.File]::Delete($f) }
    } catch {}
}
function Restart-Pf {
    Set-GuardPause $true
    try { Restart-PfCore @(Get-RuleNames) } finally { Set-GuardPause $false }
}
# Переключение одной программы. ProxiFyre читает список только при запуске, поэтому перезапускается, но закрывается одна $close.
# Остальные остаются открытыми: по файлу guard.keep Страж снимает разрешение Windows (и держит то, что они запустили), так что мимо
# выхода они не идут. Когда ProxiFyre снова ведёт программы, Страж сбрасывает их старые соединения и возвращает разрешение.
function Switch-Pf($close, $apps, $files = @(), [string]$direct = '') {      # $true - ProxiFyre работает
    $keep = Join-Path $GuardDir 'guard.keep'
    $held = Join-Path $GuardDir 'guard.held'      # ответ Стража: всё удержано
    $names = @($close | Where-Object { $_ -and $_.Length -ge 4 })
    $script:closedAll = $false
    Set-GuardPause $true
    try {
        [IO.File]::Delete($held)
        [IO.File]::WriteAllText($keep, '')
        $until = (Get-Date).AddSeconds(12)
        do { Start-Sleep -Milliseconds 200 } while (!(Test-Path -LiteralPath $held) -and (Get-Date) -lt $until)
        $w = Get-WfpState
        if (!(Test-Path -LiteralPath $held) -or !$w.Ok -or $w.Permit) {      # Страж не ответил: держать программы открытыми без него нельзя
            [IO.File]::Delete($keep)
            $script:closedAll = $true
            Info 'Страж не ответил, поэтому закрываю все программы из списка.'
            $names += @(Get-RuleNames)
        }
        if ($null -ne $apps) { Write-PfConfig $apps $files }
        if ($direct) { Write-DirectRule $direct }
        if ($script:closedAll) { $names = @(@($names) + @(Get-RuleNames) | Sort-Object -Unique) }
        $ok = Restart-PfCore $names
    } finally { try { [IO.File]::Delete($keep) } catch {}; Set-GuardPause $false }
    if ($ok -and !(Test-Off)) {
        $until = (Get-Date).AddSeconds(20)
        do { Start-Sleep -Milliseconds 300; $w = Get-WfpState } while ($w.Ok -and !$w.Permit -and (Get-Date) -lt $until)
        if ($w.Ok -and !$w.Permit) { Info 'Страж ещё не вернул программам связь, подождите минуту.' }
    }
    return [bool]$ok
}
function Get-SwitchText([string]$label, $names) {      # что закроется при переключении
    $open = @(Get-Process -ErrorAction SilentlyContinue | Where-Object { $_.Path -and ($never -notcontains $_.Name) -and (Test-Match $_.Path $names) }).Count
    $first = if ($open) { "Закроется только ${label}, сохраните работу. У остальных программ" } else { 'Ничего не закроется. У программ из списка' }
    return "$first связь пропадёт на 5-10 секунд."
}
function Get-SwitchDone { if (Test-Off) { 'VPN Soft сейчас выключен.' } elseif ($script:closedAll) { 'Можно открывать программы.' } else { 'Остальные программы снова на связи.' } }
function Restart-PfCore($names) {      # $names - что держать закрытым, пока ProxiFyre не ведёт программы
    # Без работающего ProxiFyre программы пошли бы мимо VPN. Поэтому они закрываются ДО остановки ProxiFyre и закрываются снова
    # каждые доли секунды, пока ProxiFyre не запустит маршрутизатор (строка в его журнале).
    if (-not (Get-Service $PfSvc -ErrorAction SilentlyContinue)) { Bad 'служба ProxiFyre не установлена'; return $false }
    $k = @(Close-Listed $names)
    if ($k.Count) { Info "закрыто: $(($k | Sort-Object -Unique) -join ', ')" }
    $svcPid = (Get-CimInstance Win32_Service -Filter "Name='$PfSvc'").ProcessId
    Get-Process ProxiFyre -ErrorAction SilentlyContinue | Where-Object { $_.Id -ne $svcPid } | Stop-Process -Force
    & sc.exe config $PfSvc start= auto | Out-Null
    & sc.exe failure $PfSvc reset= 86400 actions= restart/5000/restart/5000/restart/5000 | Out-Null
    & sc.exe failureflag $PfSvc 1 | Out-Null
    if ((Get-Service $PfSvc).Status -ne 'Stopped') { & sc.exe stop $PfSvc | Out-Null }
    $until = (Get-Date).AddSeconds(30)
    while ((Get-Service $PfSvc).Status -ne 'Stopped' -and (Get-Date) -lt $until) { [void](Close-Listed $names); Start-Sleep -Milliseconds 200 }
    if ((Get-Service $PfSvc).Status -ne 'Stopped') {
        $sp = (Get-CimInstance Win32_Service -Filter "Name='$PfSvc'").ProcessId
        if ($sp) { Stop-Process -Id $sp -Force -ErrorAction SilentlyContinue }
        Start-Sleep -Seconds 2
    }
    [void](Close-Listed $names)
    $t0 = (Get-Date).AddSeconds(-1)
    & sc.exe start $PfSvc | Out-Null
    $up = $null
    $until = (Get-Date).AddSeconds(30)
    while (-not $up -and (Get-Date) -lt $until) {
        [void](Close-Listed $names)
        $up = Get-PfRouterStart $t0
        if (-not $up) { Start-Sleep -Milliseconds 200 }
    }
    [void](Close-Listed $names)
    $st = (Get-Service $PfSvc).Status
    if ($st -eq 'Running' -and $up) { Ok 'служба ProxiFyre работает, автозапуск включён'; return $true }
    if ($st -eq 'Running') { Bad 'ProxiFyre запущен, но маршрутизатор не стартовал за 30 с - программы из списка без связи. Пришлите скриншот.' }
    else { Bad "служба ProxiFyre не запустилась ($st) - программы из списка без связи" }
    [void](Test-RootAcl)
    return $false
}

# ---------------------------------------------------------------- закрыть программы первым шагом обновления или отката
# Порядок: запрет Windows на файлы программ старого и нового списка -> Страж остановлен, его разрешения нет -> программы закрыты.
# С этого места и до нового Стража открытая программа остаётся без связи, а меню на каждом этапе закрывает её снова.
# Запрет ставится до закрытия, потому что новой программы в старом правиле нет: иначе она вышла бы через Happ.
function Close-Listed($names) { if (@($names).Count) { Stop-Matched $names $null $true } }      # $true: обычные окна браузеров не закрываются
function Get-UpdateNames($apps) {      # программы из нынешнего правила и из нового списка
    try { $old = @(Get-RuleNames) } catch { $old = @(Expand-AppRules $DefaultApps) }      # правило могло быть испорчено
    return @(@($old) + @(Expand-AppRules $apps) | Where-Object { $_ -and $_.Length -ge 4 } | Sort-Object -Unique)
}
function Get-GuardProcess { Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" -ErrorAction SilentlyContinue | Where-Object { $_.CommandLine -like '*-File*ChatGPT-Guard\guard.ps1*' } }
function Suspend-Guard {      # $true - Страж остановлен и разрешения Windows нет
    Stop-ScheduledTask -TaskName $GuardTask -ErrorAction SilentlyContinue
    $u = (Get-Date).AddSeconds(15)
    while (@(Get-GuardProcess).Count -and (Get-Date) -lt $u) { Start-Sleep -Milliseconds 300 }
    foreach ($g in @(Get-GuardProcess)) { Stop-Process -Id $g.ProcessId -Force -ErrorAction SilentlyContinue }
    $u = (Get-Date).AddSeconds(10)
    do { if (!(Get-WfpState).Permit) { return $true }; Start-Sleep -Milliseconds 300 } while ((Get-Date) -lt $u)
    return $false
}
function Get-ClosedText($killed, $names) {
    $all = @($killed | Where-Object { $_ })
    if (!$all.Count) { return 'Программы из списка не были открыты.' }
    $main = @($all | Where-Object { Test-Match $_ $names } | Sort-Object -Unique)
    $rest = @($all | Where-Object { $_ -notin $main }).Count
    $text = if ($main.Count) { $main -join ', ' } else { 'части программ из списка' }
    return "Закрыты программы: $text$(if ($rest -and $main.Count) { " и запущенное ими (процессов: $rest)" })."
}
function Enter-Update($names) {      # $false - начинать нельзя, всё осталось как было
    Info 'ищу файлы программ из списка на диске (до минуты)...'
    Add-WfpBlocksFor (Get-BlockPaths $names)
    if (!(Suspend-Guard)) {
        Start-ScheduledTask -TaskName $GuardTask -ErrorAction SilentlyContinue
        Bad 'Страж не остановился, его разрешение Windows ещё действует. Ничего не изменено: перезагрузите компьютер и повторите.'
        return $false
    }
    Ok (Get-ClosedText @(Close-Listed $names) $names)
    Info 'Не открывайте их, пока в конце не будет написано «Можно открывать программы».'
    return $true
}
function Undo-Update([bool]$hadGuard) {      # обновление не дошло до нового Стража
    if ($hadGuard) { Start-ScheduledTask -TaskName $GuardTask -ErrorAction SilentlyContinue; Info 'Страж снова запущен.' }
    else { Remove-WfpAll }      # Стража не было и до этого: без него запрет оставил бы программы без связи
}

# ---------------------------------------------------------------- сайты через VPN (политика браузеров)
function Get-SiteApps { $s = Get-SelectedApps; return @($SiteDomains.Keys | Where-Object { $null -ne $s -and $_ -in $s }) }      # выбранные сервисы, у которых есть сайты
function Get-SiteList($apps, [bool]$yt) {
    $all = @(if ($yt) { $YtDomains }; foreach ($a in $apps) { $SiteDomains[$a] }; if (@($apps | Where-Object { $_ -in $HumanApps }).Count) { $HumanSites })
    return @($all | Select-Object -Unique)
}
function Get-ServerIps {      # наши серверы: их панели по IP открываются и тогда, когда выход не работает. Из настроек клиента берётся только адрес
    $ips = @($StdIp, $ExitIp)
    try {
        $c = Get-Content -LiteralPath "$SgcData\config.json" -Raw -Encoding UTF8 -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop
        $ips += @($c.outbounds | ForEach-Object { $_.settings.vnext } | ForEach-Object { $_.address })
    } catch {}
    return @($ips | Where-Object { $_ -match '^\d{1,3}(\.\d{1,3}){3}$' } | Sort-Object -Unique)
}
# Голос по TCP браузер ведёт на голый IP, и PAC спрашивают про этот IP. Поэтому, пока выбран хоть один сервис с сайтом, адреса вида
# https://<публичный IP> тоже идут в клиент. Домашняя сеть и наши серверы - как раньше.
$IpLitJs = 'function ipLit(url,host){if(url.substring(0,6)!="https:"&&url.substring(0,4)!="wss:")return false;' +
    'if(host.indexOf(":")>=0){var h=host.replace(/^\[|\]$/g,"");return !(h=="::1"||/^f[cd]/.test(h)||/^fe[89ab]/.test(h));}' +
    'if(!/^\d+\.\d+\.\d+\.\d+$/.test(host))return false;' +
    'var s=[__OWN__];for(var i=0;i<s.length;i++)if(host==s[i])return false;' +
    'return !(/^(0|10|127)\./.test(host)||/^192\.168\./.test(host)||/^169\.254\./.test(host)||/^172\.(1[6-9]|2\d|3[01])\./.test(host)||' +
    '/^100\.(6[4-9]|[7-9]\d|1[01]\d|12[0-7])\./.test(host)||/^(22[4-9]|2[3-5]\d)\./.test(host));}'
function Get-YtPac($apps, [bool]$yt) {
    $list = (Get-SiteList $apps $yt | ForEach-Object { '"' + $_ + '"' }) -join ','
    $go = 'return"SOCKS5 127.0.0.1:' + $Port + '";'
    $ip = ''; $fn = ''
    if (@($apps | Where-Object { $_ }).Count) {
        $fn = $IpLitJs.Replace('__OWN__', ((Get-ServerIps | ForEach-Object { '"' + $_ + '"' }) -join ','))
        $ip = 'if(ipLit(url,host))' + $go
    }
    return $YtMark + $fn + 'function FindProxyForURL(url,host){host=host.toLowerCase().replace(/\.$/,"");var d=[' + $list + '];for(var i=0;i<d.length;i++)if(host==d[i]||dnsDomainIs(host,"."+d[i]))' + $go + $ip + 'return"DIRECT";}'
}
function Get-YtPolicy($apps, [bool]$yt) {
    $url = 'data:application/x-ns-proxy-autoconfig;base64,' + [Convert]::ToBase64String([Text.Encoding]::ASCII.GetBytes((Get-YtPac $apps $yt)))
    return ([ordered]@{ ProxyMode = 'pac_script'; ProxyPacUrl = $url } | ConvertTo-Json -Compress)
}
function Get-VoicePolicy($apps) {      # пустая строка - голос настраивать не для чего
    $list = @(foreach ($a in $apps) { $VoicePages[$a] }) | Where-Object { $_ } | Select-Object -Unique
    if (!$list) { return '' }
    return '[' + ((@($list) | ForEach-Object { '{"url":"https://[*.]' + $_ + '","handling":"disable_non_proxied_udp"}' }) -join ',') + ']'
}
function Test-YtOwn($value) {
    try {
        $u = [string]([string]$value | ConvertFrom-Json -ErrorAction Stop).ProxyPacUrl
        if ($u -notmatch '^data:[^,]*;base64,(.+)$') { return $false }
        return [Text.Encoding]::ASCII.GetString([Convert]::FromBase64String($Matches[1])).StartsWith($YtMark, [StringComparison]::Ordinal)
    } catch { return $false }
}
function Get-YtKeyState([string]$key) {      # none - настройки прокси нет, own - наша, foreign - чужая (её не трогаем)
    $own = $false
    foreach ($root in $PolicyRoot, $PolicyUser) {
        $k = Get-Item -LiteralPath "$root\$key" -ErrorAction SilentlyContinue
        if (!$k) { continue }
        foreach ($n in 'ProxyMode', 'ProxyServer', 'ProxyServerMode', 'ProxyPacUrl', 'ProxyBypassList') { if ($null -ne $k.GetValue($n)) { return 'foreign' } }
        if (Test-Path -LiteralPath "$root\$key\ProxySettings") { return 'foreign' }
        $v = $k.GetValue('ProxySettings')
        if ($null -eq $v) { continue }
        if ($root -eq $PolicyRoot -and (Test-YtOwn $v)) { $own = $true } else { return 'foreign' }
    }
    if ($own) { return 'own' }
    return 'none'
}
function Get-VoiceKeyState([string]$key, $known) {      # то же для голоса; своя - только строка, которую мы записали в память
    $own = $false
    foreach ($root in $PolicyRoot, $PolicyUser) {
        if (Test-Path -LiteralPath "$root\$key\WebRtcIPHandlingUrl") { return 'foreign' }
        $k = Get-Item -LiteralPath "$root\$key" -ErrorAction SilentlyContinue
        $v = if ($k) { $k.GetValue('WebRtcIPHandlingUrl') }
        if ($null -eq $v) { continue }
        if ($root -eq $PolicyRoot -and @($known) -ccontains [string]$v) { $own = $true } else { return 'foreign' }
    }
    if ($own) { return 'own' }
    return 'none'
}
function Test-YandexInstalled {
    foreach ($d in $env:LOCALAPPDATA, $env:ProgramFiles, ${env:ProgramFiles(x86)}) { if ($d -and (Test-Path -LiteralPath (Join-Path $d 'Yandex\YandexBrowser\Application\browser.exe'))) { return $true } }
    return $false
}
function Read-YtFile {      # память: включён ли YouTube, какие разделы реестра создали мы и что записали про голос (в старых записях этого поля нет)
    $r = @{ on = $true; created = @(); rtc = @() }
    if (Test-Path -LiteralPath $YtFile) {
        try {
            $j = Get-Content -LiteralPath $YtFile -Raw -Encoding UTF8 -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop
            $r.on = [bool]$j.on; $r.created = @($j.created | Where-Object { $_ }); $r.rtc = @($j.rtc | Where-Object { $_ })
        } catch {}
    }
    return $r
}
function Write-YtFile([bool]$on, $created, $rtc) {
    New-Item -ItemType Directory -Force -Path (Split-Path $YtFile -Parent) | Out-Null
    $o = @{ on = $on; created = @($created | Where-Object { $_ } | Sort-Object -Unique); rtc = @($rtc | Where-Object { $_ } | Sort-Object -Unique) }
    [IO.File]::WriteAllText($YtFile, ($o | ConvertTo-Json -Compress), (New-Object Text.UTF8Encoding $false))
}
function Get-SiteBrowsers { @($YtKeys.Keys | Where-Object { $YtKeys[$_] -ne 'YandexBrowser' -or (Test-YandexInstalled) }) }
function Get-YtState {      # YouTube: on, off или foreign - для меню и строки состояния
    $foreign = $false
    foreach ($n in Get-SiteBrowsers) {
        $state = Get-YtKeyState $YtKeys[$n]
        if ($state -eq 'foreign') { $foreign = $true }
        if ($state -ne 'own') { continue }
        $u = [string]((Get-Item -LiteralPath "$PolicyRoot\$($YtKeys[$n])").GetValue('ProxySettings') | ConvertFrom-Json).ProxyPacUrl
        if ([Text.Encoding]::ASCII.GetString([Convert]::FromBase64String(($u -split 'base64,')[1])).Contains('"youtube.com"')) { return 'on' }
    }
    if ($foreign) { return 'foreign' }
    return 'off'
}
function Get-SiteState {      # сайты сервисов: none - нет выбранных, on - всё записано, foreign - мешает чужая настройка, old - нужна установка
    $apps = @(Get-SiteApps)
    if (!$apps.Count) { return @{ State = 'none'; Apps = @() } }
    $mem = Read-YtFile
    $want = Get-YtPolicy $apps $mem.on; $voice = Get-VoicePolicy $apps
    $state = 'on'
    foreach ($n in Get-SiteBrowsers) {
        $key = $YtKeys[$n]
        if ((Get-YtKeyState $key) -eq 'foreign' -or (Get-VoiceKeyState $key $mem.rtc) -eq 'foreign') { $state = 'foreign'; break }
        $k = Get-Item -LiteralPath "$PolicyRoot\$key" -ErrorAction SilentlyContinue
        if (!$k -or $k.GetValue('ProxySettings') -cne $want -or $k.GetValue('WebRtcIPHandlingUrl') -cne $voice) { $state = 'old' }
    }
    return @{ State = $state; Apps = $apps }
}
function Update-Browsers {      # приводит браузеры к списку программ и выключателю YouTube; $false - нигде не записано
    try {
        $mem = Read-YtFile; $apps = @(Get-SiteApps)
        if (!$mem.on -and !$apps.Count) { return (Remove-Browsers) }
        $policy = Get-YtPolicy $apps $mem.on; $voice = Get-VoicePolicy $apps
        $created = @($mem.created); $done = @(); $changed = $false; $foreign = @(); $noVoice = @(); $plan = @()
        foreach ($name in Get-SiteBrowsers) {
            $key = $YtKeys[$name]
            $p = Get-YtKeyState $key; $v = Get-VoiceKeyState $key $mem.rtc
            if ($p -eq 'foreign') { $foreign += $name } else { $done += $name }
            if ($voice -and $v -eq 'foreign') { $noVoice += $name }
            $plan += ,@($key, $p, $v)
            if ($p -eq 'foreign') { continue }
            $rel = ''
            foreach ($part in $key.Split('\')) {
                $rel = if ($rel) { "$rel\$part" } else { $part }
                if (!(Test-Path -LiteralPath "$PolicyRoot\$rel")) { $created += $rel }
            }
        }
        Write-YtFile $mem.on $created @(@($mem.rtc) + $voice)      # память раньше реестра: обрыв посередине не оставит ничьих записей
        foreach ($x in $plan) {
            $key, $p, $v = $x
            $path = "$PolicyRoot\$key"
            if ($p -ne 'foreign') {
                $rel = ''
                foreach ($part in $key.Split('\')) {
                    $rel = if ($rel) { "$rel\$part" } else { $part }
                    if (!(Test-Path -LiteralPath "$PolicyRoot\$rel")) { New-Item -Path "$PolicyRoot\$rel" -ErrorAction Stop | Out-Null }
                }
                if ((Get-Item -LiteralPath $path).GetValue('ProxySettings') -cne $policy) {
                    New-ItemProperty -LiteralPath $path -Name 'ProxySettings' -Value $policy -PropertyType String -Force -ErrorAction Stop | Out-Null
                    $changed = $true
                }
            }
            if ($v -eq 'foreign') { continue }
            if ($p -ne 'foreign' -and $voice) {
                if ((Get-Item -LiteralPath $path).GetValue('WebRtcIPHandlingUrl') -cne $voice) {
                    New-ItemProperty -LiteralPath $path -Name 'WebRtcIPHandlingUrl' -Value $voice -PropertyType String -Force -ErrorAction Stop | Out-Null
                    $changed = $true
                }
            } elseif ($v -eq 'own') { Remove-ItemProperty -LiteralPath $path -Name 'WebRtcIPHandlingUrl' -ErrorAction Stop; $changed = $true }
        }
        $wrote = @($plan | Where-Object { $_[1] -ne 'foreign' -and $_[2] -ne 'foreign' }).Count
        Write-YtFile $mem.on $created $(if ($wrote) { $voice })
        $told = $changed -and (Send-PolicyChange)
        if ($changed -and $done.Count) {
            $what = (@($apps | ForEach-Object { Get-Label $_ }) + $(if ($mem.on) { 'YouTube' })) -join ', '
            Ok "Сайты в браузере ($($done -join ', ')) идут через VPN: $what. $(if ($told) { 'Открытые страницы обновите.' } else { 'Браузер узнает об этом в течение 15 минут или когда вы его перезапустите.' })"
        }
        if ($foreign.Count) { Info "Сайты: в $($foreign -join ', ') уже стоит чужая настройка прокси. Её не трогаю, сайты там идут как раньше." }
        if ($noVoice.Count) { Info "Голос на сайтах: в $($noVoice -join ', ') уже стоит чужая настройка WebRTC. Её не трогаю, голос там может идти мимо VPN." }
        return [bool]$done.Count
    } catch { Bad "Сайты: настройка браузера не записана. $(Get-ErrText $_)"; return $false }
}
function Send-PolicyChange {      # $true - браузеры уже знают. Сами они перечитывают настройку раз в 15 минут, а по событию «политика Windows обновлена» - сразу
    try { Import-Wfp; return [VkWfp]::RefreshPolicy(4000) } catch { Write-Journal "      обновление политики: $(Get-ErrText $_)"; return $false }
}
function Remove-Browsers {      # убирает только своё; выбор YouTube остаётся в памяти
    try {
        $mem = Read-YtFile; $changed = $false
        foreach ($key in $YtKeys.Values) {      # только своя запись, даже если рядом появилась чужая
            $k = Get-Item -LiteralPath "$PolicyRoot\$key" -ErrorAction SilentlyContinue
            if (!$k) { continue }
            if (Test-YtOwn $k.GetValue('ProxySettings')) { Remove-ItemProperty -LiteralPath "$PolicyRoot\$key" -Name 'ProxySettings' -ErrorAction Stop; $changed = $true }
            $v = $k.GetValue('WebRtcIPHandlingUrl')
            if ($null -ne $v -and $mem.rtc -ccontains [string]$v) { Remove-ItemProperty -LiteralPath "$PolicyRoot\$key" -Name 'WebRtcIPHandlingUrl' -ErrorAction Stop }
        }
        foreach ($rel in @($mem.created | Sort-Object Length -Descending)) {      # пустые разделы, которые создали мы
            $k = Get-Item -LiteralPath "$PolicyRoot\$rel" -ErrorAction SilentlyContinue
            if ($k -and !$k.ValueCount -and !$k.SubKeyCount) { $k.Close(); Remove-Item -LiteralPath "$PolicyRoot\$rel" -ErrorAction Stop }
        }
        if (Test-Path -LiteralPath $YtFile) { Write-YtFile $mem.on @() @() }
        if ($changed -and !(Send-PolicyChange)) { Info 'Браузер узнает об этом в течение 15 минут или когда вы его перезапустите.' }
        return $true
    } catch { Bad "Сайты: настройка браузера не убралась. $(Get-ErrText $_)"; return $false }
}
function Update-Sites { $a = Update-Browsers; $b = Update-Web; return [bool]($a -or $b) }      # всё сразу; $false - нигде не записано
function Remove-Sites { $a = Remove-Browsers; $b = Remove-Web; return [bool]($a -and $b) }

# ---- те же сайты в остальных программах
$WebJson = '{"log":{"loglevel":"warning","access":"none","dnsLog":false},"policy":{"levels":{"0":{"connIdle":3600}}},
    "dns":{"hosts":{"regexp:.":"__IP__"},"servers":[],"queryStrategy":"UseIPv4"},
    "inbounds":[
        {"tag":"names","listen":"__DNS__","port":53,"protocol":"dokodemo-door","settings":{"address":"__DNS__","port":53,"network":"tcp,udp"}},
        {"tag":"tls","listen":"__IP__","port":443,"protocol":"dokodemo-door","settings":{"address":"__IP__","port":443,"network":"tcp"},"sniffing":{"enabled":true,"destOverride":["tls"]}},
        {"tag":"http","listen":"__IP__","port":80,"protocol":"dokodemo-door","settings":{"address":"__IP__","port":80,"network":"tcp"},"sniffing":{"enabled":true,"destOverride":["http"]}}],
    "outbounds":[
        {"tag":"block","protocol":"blackhole"},
        {"tag":"exit","protocol":"socks","settings":{"servers":[{"address":"127.0.0.1","port":__PORT__}]}},
        {"tag":"answer","protocol":"dns","settings":{"nonIPQuery":"reject"}}],
    "routing":{"domainStrategy":"AsIs","rules":[
        {"type":"field","inboundTag":["names"],"outboundTag":"answer"},
        {"type":"field","inboundTag":["tls","http"],"domain":["regexp:."],"outboundTag":"exit"}]}}'
function Get-WebConfig { return $WebJson.Replace('__IP__', $WebIp).Replace('__DNS__', $WebDns).Replace('__PORT__', "$Port") }
function Test-WebOnly([string]$d) { return [bool]@($WebOnly | Where-Object { $d -eq $_ -or $d -like "*.$_" -or $_ -like "*.$d" }).Count }
# WSL, Docker и машина внутри Claude спрашивают имена у Windows, но $WebIp для них - они сами. Поэтому там, где они есть, сайты сервисов
# с программами остаются в браузерах и в самих программах, а в любой программе идут YouTube и отдельные сайты.
function Test-GuestSystem {
    if (@(Get-ChildItem 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Lxss' -ErrorAction SilentlyContinue).Count) { return $true }
    if (Get-Service 'com.docker.service' -ErrorAction SilentlyContinue) { return $true }
    return [bool](Test-Path -Path "$env:APPDATA\Claude\vm_bundles\*", "$env:LOCALAPPDATA\Claude-Data\*\vm_bundles\*", "$env:LOCALAPPDATA\Packages\Claude_*\LocalCache\Roaming\Claude\vm_bundles\*" | Where-Object { $_ })
}
function Get-WebDomains {
    $guest = Test-GuestSystem
    $all = @(if ((Read-YtFile).on) { $YtDomains }; foreach ($a in Get-SiteApps) { if (!$guest -or $a -in $SiteOnly) { $SiteDomains[$a] } })
    return @($all | Where-Object { $_ -and !(Test-WebOnly $_) } | Sort-Object -Unique)
}
function Get-WebNames($domains) { return @(foreach ($d in $domains) { $d; ".$d" }) }      # сам сайт и всё под ним
function Get-WebRules { return @(Get-DnsClientNrptRule -ErrorAction Stop | Where-Object { $_.Comment -eq $WebNote }) }
function Test-WebPolicy { return [bool]@(Get-ChildItem 'HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\DNSClient\DnsPolicyConfig' -ErrorAction SilentlyContinue).Count }      # правила организации: при них Windows не смотрит на наши
function Test-WebListener {
    $l = @(Get-NetTCPConnection -State Listen -LocalAddress $WebIp -LocalPort 443 -ErrorAction SilentlyContinue)
    return [bool]($l.Count -and (Get-Process -Id $l[0].OwningProcess -ErrorAction SilentlyContinue).ProcessName -eq $WebId)
}
function Test-WebAnswer([string]$name) {      # что ответит Windows любой программе
    for ($i = 1; $i -le 2; $i++) {
        try { if (@([Net.Dns]::GetHostAddresses($name) | ForEach-Object { "$_" }) -contains $WebIp) { return $true } } catch {}
        if ($i -eq 1) { Start-Sleep -Seconds 1; Clear-DnsClientCache -ErrorAction SilentlyContinue }
    }
    return $false
}
function Stop-Web {
    if (Get-ScheduledTask -TaskName $WebTask -ErrorAction SilentlyContinue) {
        Stop-ScheduledTask -TaskName $WebTask -ErrorAction SilentlyContinue
        Unregister-ScheduledTask -TaskName $WebTask -Confirm:$false
    }
    Get-Process $WebId -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
}
function Install-Web {      # клиент для остальных программ; $false - не запустился
    try {
        Remove-Item -LiteralPath $WebCfg -Force -ErrorAction SilentlyContinue      # пока файла нет, Страж в это не вмешивается
        Stop-Web
        Start-Sleep -Milliseconds 700
        Copy-Item -LiteralPath "$SgcProg\sg-client.exe" $WebExe -Force -ErrorAction Stop
        [IO.File]::WriteAllText($WebCfg, (Get-WebConfig), (New-Object Text.UTF8Encoding $false))
        $act = New-ScheduledTaskAction -Execute $WebExe -Argument "run -c `"$WebCfg`"" -WorkingDirectory $SgcProg
        $prn = New-ScheduledTaskPrincipal -UserId 'NT AUTHORITY\NETWORKSERVICE' -LogonType ServiceAccount -RunLevel Limited
        $set = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable `
            -ExecutionTimeLimit ([TimeSpan]::Zero) -RestartCount 999 -RestartInterval (New-TimeSpan -Minutes 1) -MultipleInstances IgnoreNew
        Register-ScheduledTask -TaskName $WebTask -Action $act -Trigger (New-ScheduledTaskTrigger -AtStartup) -Principal $prn -Settings $set `
            -Description "Listed sites in any program: names on ${WebDns}:53, sites on ${WebIp}:443 -> socks 127.0.0.1:$Port" -Force -ErrorAction Stop | Out-Null
        Start-ScheduledTask -TaskName $WebTask -ErrorAction Stop
        $until = (Get-Date).AddSeconds(15)
        while (!(Test-WebListener) -and (Get-Date) -lt $until) { Start-Sleep -Milliseconds 300 }
        if (!(Test-WebListener)) { throw 'клиент сайтов не запустился' }
        return $true
    } catch { Bad "Сайты в других программах: $(Get-ErrText $_)"; return $false }
}
function Set-WebBusy([bool]$on) { try { if (!$on) { [IO.File]::Delete($WebBusy) } elseif (Test-Path -LiteralPath $GuardDir) { [IO.File]::WriteAllText($WebBusy, '') } } catch {} }
function Test-WebPort([int]$tries = 4) {      # отвечает ли клиент сайтов на вопрос об имени, без участия Windows
    for ($i = 1; $i -le $tries; $i++) {
        $u = New-Object Net.Sockets.UdpClient
        try {
            $u.Client.ReceiveTimeout = 2000
            $u.Connect($WebDns, 53)
            [void]$u.Send($webAsk, $webAsk.Length)
            $from = New-Object Net.IPEndPoint ([Net.IPAddress]::Any), 0
            if ($u.Receive([ref]$from).Length -ge 12) { return $true }
        } catch {} finally { $u.Close() }
        Start-Sleep -Milliseconds 300
    }
    return $false
}
function Write-WebReason {      # в журнал: почему клиент сайтов молчит
    try {
        $p = @(Get-Process $WebId -ErrorAction SilentlyContinue).Count
        $u = @(Get-NetUDPEndpoint -LocalPort 53 -ErrorAction SilentlyContinue | ForEach-Object { "$($_.LocalAddress) $((Get-Process -Id $_.OwningProcess -ErrorAction SilentlyContinue).ProcessName)" }) -join '; '
        Write-Journal "      клиент сайтов не ответил на порту 53: процессов $p, порт 443 $(if (Test-WebListener) { 'открыт' } else { 'закрыт' }), порт 53: $(if ($u) { $u } else { 'никто' }), карта VPN: $(if (Test-Tunnel) { 'есть' } else { 'нет' })"
    } catch { Write-Journal "      клиент сайтов не ответил на порту 53: $(Get-ErrText $_)" }
}
function Update-Web {      # приводит остальные программы к списку сайтов; $true - сайты в них идут через выход
    try {
        $list = @(Get-WebDomains)
        if (!$list.Count) { [void](Remove-Web); return $false }
        if (Test-WebPolicy) { [void](Remove-Web); Info 'Сайты: на компьютере есть правила имён от организации, поэтому сайты идут через VPN только в браузерах.'; return $false }
        Set-WebBusy $true
        $names = @(Get-WebNames $list)
        if ((!(Test-Path -LiteralPath $WebCfg) -or !(Test-WebListener)) -and !(Install-Web)) { [void](Remove-Web); return $false }
        [IO.File]::WriteAllLines($WebList, [string[]]$names, (New-Object Text.UTF8Encoding $false))
        if (!(Test-WebPort)) {      # правила имён сейчас только помешали бы: эти сайты не открылись бы нигде, кроме браузеров
            Write-WebReason
            [void](Set-WebRules @() $WebDns $WebNote)
            if (Test-Tunnel) { Info "Сайты: включён другой VPN на весь компьютер (Happ с виртуальной картой), поэтому вне Chrome, Edge и Яндекс Браузера они идут через него. Выключите его - пойдут через $ExitName сами." }
            else { Info "Сайты: вне Chrome, Edge и Яндекс Браузера они пока идут как весь компьютер, клиент сайтов не ответил. Страж проверяет его каждые 5 секунд." }
            return $false
        }
        [void](Set-WebRules $names $WebDns $WebNote)
        if (!(Test-WebAnswer $list[0])) { throw 'Windows не приняла правила имён' }
        return $true
    } catch {
        Bad "Сайты в других программах идут как раньше: $(Get-ErrText $_)"
        [void](Remove-Web)
        return $false
    } finally { Set-WebBusy $false }
}
function Remove-Web {      # сначала правила имён: без клиента эти сайты не открылись бы нигде
    try {
        Set-WebBusy $true
        [void](Set-WebRules @() $WebDns $WebNote)
        Remove-Item -LiteralPath $WebCfg, $WebList -Force -ErrorAction SilentlyContinue
        Stop-Web
        Start-Sleep -Milliseconds 300
        Remove-Item -LiteralPath $WebExe -Force -ErrorAction SilentlyContinue
        [void](Set-WebRules @() $WebDns $WebNote)      # Страж мог в эту секунду дописывать правило
        return $true
    } catch { Bad "Сайты: правила имён Windows не убрались. $(Get-ErrText $_)"; return $false }
    finally { Set-WebBusy $false }
}
function Get-WebState {      # on, off (сайтов нет), browser (правила организации), wait (клиент не отвечает, Страж вернёт правила сам), old (надо поставить заново)
    try {
        $want = @(Get-WebNames (Get-WebDomains))
        if (!$want.Count) { return 'off' }
        if (Test-WebPolicy) { return 'browser' }
        $have = @(Get-WebRules | ForEach-Object { $_.Namespace })
        if (!$have.Count -and (Test-Path -LiteralPath $WebCfg) -and (Test-Path -LiteralPath $WebList)) {
            $file = @([IO.File]::ReadAllLines($WebList))
            if (!@($want | Where-Object { $_ -notin $file }).Count) { return 'wait' }
        }
        if (@($want | Where-Object { $_ -notin $have }).Count -or !(Test-Path -LiteralPath $WebCfg)) { return 'old' }
        return 'on'
    } catch { return 'old' }
}

# ---- свои сайты: пользователь вписывает адрес, в правиле он хранится как site:адрес
function Get-Label([string]$name) {
    if (!$name.StartsWith($OwnMark)) { return $name }
    $d = $name.Substring($OwnMark.Length)
    try { return (New-Object Globalization.IdnMapping).GetUnicode($d) } catch { return $d }
}
function Get-SiteName([string]$s) {      # адрес сайта из того, что ввели или вставили; пусто - это не адрес
    $s = ($s.Trim().Trim('"').ToLower() -replace '^[a-z][a-z0-9+.-]*://', '' -replace '[/?#:].*$', '').Trim('.') -replace '^(www\.|\*\.)', ''
    if (!$s -or $s -match '[\\\s]' -or $s -match '\.(exe|lnk|bat|cmd|msi|local|lan|home|internal|localhost|arpa|test|invalid)$') { return '' }
    try { $s = (New-Object Globalization.IdnMapping).GetAscii($s) } catch { return '' }
    if ($s.Length -gt 200 -or $s -cnotmatch '^([a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z][a-z0-9-]{0,61}[a-z0-9]$') { return '' }
    return $s
}
function Import-OwnSites($names) {      # свои сайты из правила - в таблицы программы
    foreach ($n in @($names | Where-Object { "$_".StartsWith($OwnMark) -and !$SiteDomains.Contains("$_") })) {
        $d = Get-SiteName $n.Substring($OwnMark.Length)
        if (!$d) { continue }
        $script:SiteOnly += $n; $script:PlainApps += $n
        $SiteDomains[$n] = @($d)
    }
}
function Find-SiteOwner([string]$d, $selected) {      # чей это сайт в списке: YouTube, имя сервиса (сначала включённого) или пусто
    $has = { param($list) @($list | Where-Object { $d -eq $_ -or $d -like "*.$_" }).Count }
    if (& $has $YtDomains) { return 'YouTube' }
    $all = @($SiteDomains.Keys | Where-Object { & $has $SiteDomains[$_] })
    return [string](@($all | Where-Object { $_ -in $selected }) + $all | Select-Object -First 1)
}
function Add-OwnSite([string]$d) {
    $selected = Get-SelectedApps
    $owner = Find-SiteOwner $d $selected
    $label = Get-Label "$OwnMark$d"
    if ($owner -eq 'YouTube' -and !(Read-YtFile).on) { Set-Youtube $true; return }
    if ($owner -eq 'YouTube' -or ($owner -and $owner -in $selected)) { Ok "$label уже в списке$(if ((Get-Label $owner) -ne $label) { " («$(Get-Label $owner)»)" }), идёт через $ExitName. Добавлять не нужно."; Test-SiteAnswer $d; return }
    if ($owner -and $owner -notin $SiteOnly) { Info "$label включается вместе с «$owner»: 2 Программы и сайты."; return }
    $name = if ($owner) { $owner } else { "$OwnMark$d" }
    Import-OwnSites @($name)
    [void]$selected.Add($name)
    if (!(Set-Apps $selected @($name))) { Bad "$label в списке, но настройки не записались. Поставьте VPN Soft заново (1, затем 1)."; return }
    Ok "Добавлено: $label. Идёт через $ExitName $(if ((Test-WebOnly $d) -or (Get-WebState) -ne 'on') { 'в Chrome, Edge и Яндекс Браузере' } else { 'в любой программе' })."
    Test-SiteAnswer $d
}
function Test-SiteAnswer([string]$d) {      # одна проба через выход: сайт может лежать сам, и тогда дело не в списке
    if (Test-Off) { return }
    $r = Invoke-Exe "$env:SystemRoot\System32\curl.exe" "-q -s -o NUL --max-time 12 --noproxy localhost --socks5-hostname 127.0.0.1:$Port https://$d/" 14000
    if ($r.Code) { Info "Но сам сайт сейчас не отвечает: соединение через $ExitName есть, а страницу он не отдаёт. Попробуйте позже." }
}

function Set-Youtube([bool]$on) {      # без вопроса: ничего не закрывается, вернуть можно тем же номером
    try { $mem = Read-YtFile; Write-YtFile $on $mem.created $mem.rtc } catch { Bad "YouTube: выбор не записан. $(Get-ErrText $_)"; return }
    $done = Update-Sites
    if (!$on) { Ok 'YouTube выключен: открывается как весь компьютер.' }
    elseif ($done) { Ok "YouTube включён: идёт через $ExitName. Пока VPN Soft не работает, YouTube не откроется. Открытые страницы обновите." }
}

# ---------------------------------------------------------------- клиент (sg-client.exe) и сервер выхода
function Test-Off { return (Test-Path -LiteralPath $OffFile) }
function Test-SgClientDisabled { $t = Get-ScheduledTask -TaskName $SgcTask -ErrorAction SilentlyContinue; return [bool]($t -and $t.State -eq 'Disabled') }
function Stop-SgClient {
    Disable-ScheduledTask -TaskName $SgcTask -ErrorAction SilentlyContinue | Out-Null
    Stop-ScheduledTask -TaskName $SgcTask -ErrorAction SilentlyContinue
    Get-Process sg-client -ErrorAction SilentlyContinue | Stop-Process -Force
}
function Convert-IpResult($r, [string]$expected) {
    $value = ([string]$r.Out).Trim()
    $state = 'Error'
    $detail = switch ($r.Code) {
        0 {
            $addr = $null
            if (!$value) { 'пустой ответ' }
            elseif ($value -notmatch '^\d{1,3}(\.\d{1,3}){3}$' -or
                    ![ipaddress]::TryParse($value,[ref]$addr) -or $addr.ToString() -ne $value) { 'некорректный ответ' }
            elseif ($expected -and $value -ne $expected) { $state = 'Mismatch'; 'неожиданный IP' }
            else { $state = 'OK'; 'IP получен' }
        }
        28 { 'таймаут' }
        6 { 'ошибка DNS' }
        7 { 'соединение не установлено' }
        22 { 'ошибка HTTP' }
        35 { 'ошибка TLS' }
        52 { 'пустой ответ сервера' }
        60 { 'ошибка сертификата' }
        97 { 'ошибка SOCKS' }
        default { 'ошибка запроса' }
    }
    if ($state -eq 'Error') { $value = ''; $detail += " (curl $($r.Code))" }
    [pscustomobject]@{State=$state; IP=$value; Detail=$detail; Code=$r.Code}
}
function Request-ExitIp([string]$exe, [bool]$client, [string]$expected, [int]$attempt, $timer=$null) {
    $seconds = if ($attempt -eq 1) { 12 } else { 23 }
    if ($timer) {
        $seconds = [Math]::Min($seconds,[int][Math]::Floor(59 - $timer.Elapsed.TotalSeconds))
        if ($seconds -lt 1) { return (Convert-IpResult @{Code=28;Out=''} $expected) }
    }
    $url = @('https://api.ipify.org','https://checkip.amazonaws.com/')[($attempt-1) % 2]
    $route = if ($client) { "--noproxy localhost --socks5-hostname 127.0.0.1:$Port" } else { '--noproxy *' }
    try {
        $r = Invoke-Exe $exe "-q -4 -fsS --max-time $seconds --max-filesize 128 $route $url" (($seconds+1)*1000)
        $result = Convert-IpResult $r $expected
        $source = if ($attempt % 2) { 'ipify' } else { 'AWS' }
        $result.Detail = "$source — $($result.Detail)"
        return $result
    } catch { Convert-IpResult @{Code=-1;Out=''} $expected }
}
function Get-ExitSample([string]$exe, [bool]$client, [string]$expected, [int]$tries=2) {
    $timer = [Diagnostics.Stopwatch]::StartNew()
    $history = @()
    for ($i=1; $i -le $tries; $i++) {
        $r = Request-ExitIp $exe $client $expected $i $timer
        $history += $r.Detail
        if ($r.State -ne 'Error' -or $i -eq $tries) { break }
        Start-Sleep -Milliseconds 600
    }
    $r.Detail = $history -join ' -> '
    return $r
}
function Wait-Port([int]$sec) {   # ждёт, пока клиент откроет порт, а не фиксированное время
    $u = (Get-Date).AddSeconds($sec)
    while (-not (Test-Port $Port) -and (Get-Date) -lt $u) { Start-Sleep -Milliseconds 200 }
}
function Test-ClientListener {
    $listeners = @(Get-NetTCPConnection -State Listen -LocalPort $Port -ErrorAction SilentlyContinue |
        Where-Object { $_.LocalAddress -in '127.0.0.1','0.0.0.0' })
    if ($listeners.Count -ne 1) { return $false }
    return ((Get-Process -Id $listeners[0].OwningProcess -ErrorAction SilentlyContinue).ProcessName -eq 'sg-client')
}
function Get-ClientSample([int]$tries=2) {
    if (!(Test-ClientListener)) { return [pscustomobject]@{State='Error';IP='';Detail='порт клиента не готов или занят другим процессом'} }
    Get-ExitSample "$env:SystemRoot\System32\curl.exe" $true $ExitIp $tries
}
function Confirm-ClientSample($sample) {
    if ($sample.State -eq 'OK') { Ok "Клиент, $ExitName — $($sample.Detail)"; return $true }
    if ($sample.State -eq 'Mismatch') {
        Stop-SgClient
        Bad 'Неожиданный IP выхода. Клиент остановлен. Проверьте настройки выхода.'
    } else { Bad "Проверка клиента не завершена — $($sample.Detail)" }
    return $false
}
function Test-SgExit { return (Confirm-ClientSample (Get-ClientSample 3)) }

function Wait-ClientReady([string]$probe='', [int]$rounds=4, [string]$expected=$ExitIp) {
    $timer = [Diagnostics.Stopwatch]::StartNew()
    $history = @()
    $curl = "$env:SystemRoot\System32\curl.exe"
    for ($i=1; $i -le $rounds; $i++) {
        if ($i -eq 1) {
            while (!(Test-ClientListener) -and $timer.Elapsed.TotalSeconds -lt 20) { Start-Sleep -Milliseconds 350 }
        }
        if (!(Test-ClientListener)) {
            return [pscustomobject]@{State='Error';IP='';Detail='порт клиента не готов или занят другим процессом'}
        }
        $r = Request-ExitIp $curl $true $expected $i $timer
        $history += "клиент — $($r.Detail)"
        if ($r.State -eq 'Mismatch') { Stop-SgClient; break }
        if ($r.State -eq 'OK' -and $probe) {
            $r = Request-ExitIp $probe $false $expected $i $timer
            $history += "контроль — $($r.Detail)"
        }
        if ($r.State -ne 'Error' -or $i -eq $rounds -or $timer.Elapsed.TotalSeconds -ge 58) { break }
        Start-Sleep -Seconds 1
    }
    $r.Detail = $history -join ', '
    return $r
}
function Test-ProbeDenied($r) {
    return ($r.State -eq 'Error' -and $r.Code -eq 7)
}
function Test-RecentRefusal($lines,[datetime]$since,[datetime]$until) {
    foreach ($line in $lines) {
        if ($line -notmatch 'socks5_tcp_proxy_socket.*remote connect failed: 10061\s*$') { continue }
        $time = [datetime]::MinValue
        if ([datetime]::TryParseExact($line.Substring(0,24),'yyyy-MM-dd HH:mm:ss.ffff',
                [Globalization.CultureInfo]::InvariantCulture,[Globalization.DateTimeStyles]::None,[ref]$time) -and
                $time -ge $since -and $time -le $until) { return $true }
    }
    return $false
}
function Resolve-StoppedProbe($r,$portClosed,$ordinaryOk,$refusal) {
    if (!$portClosed) { return @('Error','Порт клиента открылся во время проверки') }
    if ($r.Code -in 0,22 -or $r.IP) { return @('Error','Контрольная программа получила ответ при остановленном клиенте') }
    if ($ordinaryOk -and (Test-ProbeDenied $r)) {
        return @('Denied','Контроль получил отказ соединения, обычный curl получил ответ')
    }
    $notes = @($r.Detail)
    if ($refusal) { $notes += 'ProxiFyre зарегистрировал отказ 10061 без привязки к процессу' }
    if ($ordinaryOk) { $notes += 'обычный curl получил ответ' } else { $notes += 'независимая проба недоступна' }
    $notes += 'блокировка не доказана'
    return @('Unknown',($notes -join '. '))
}
function Get-DeploySummary($errors,$warnings) {
    if ($errors) { return "ПРОВЕРКА НЕ ПРОЙДЕНА. Ошибок — $errors. Предупреждений — $warnings." }
    if ($warnings) { return "ПРОВЕРКА НЕПОЛНАЯ. Предупреждений — $warnings. Блокировка на шаге 1б не подтверждена." }
    return 'ПРОВЕРКА ПРОЙДЕНА для контрольной программы. Маршруты отдельных приложений не проверялись.'
}
function Install-SgClient {
    $src = Join-Path $Root 'sg-client'
    $file = 'config.json'
    if (-not (Test-Path "$src\sg-client.exe") -or -not (Test-Path "$src\$file")) { Bad "нет sg-client\sg-client.exe или sg-client\$file рядом с этим файлом"; return $false }
    if (Get-ScheduledTask -TaskName $SgcTask -ErrorAction SilentlyContinue) {
        Stop-ScheduledTask -TaskName $SgcTask -ErrorAction SilentlyContinue
        Unregister-ScheduledTask -TaskName $SgcTask -Confirm:$false
    }
    Get-Process sg-client -ErrorAction SilentlyContinue | Stop-Process -Force
    Start-Sleep -Seconds 1
    New-Item -ItemType Directory -Force -Path $SgcProg, $SgcData | Out-Null
    Copy-Item "$src\sg-client.exe" $SgcProg -Force
    if (!(Test-Path "$SgcProg\sg-client.exe")) { Bad 'Windows не дала положить клиент Xray. Откройте «Безопасность Windows», «Журнал защиты» и посмотрите, что там написано.'; return $false }
    if (Test-Path "$src\LICENSE") { Copy-Item "$src\LICENSE" $SgcProg -Force }
    if (Test-Path $CustomCfg) { Copy-Item $CustomCfg "$SgcData\config.json" -Force; Info "клиент: свой сервер выхода - $ExitName" }
    else { Copy-Item "$src\$file" "$SgcData\config.json" -Force }
    Get-ChildItem $SgcProg, $SgcData -File | Unblock-File
    & icacls.exe $SgcData /inheritance:r /grant:r '*S-1-5-18:(OI)(CI)F' '*S-1-5-32-544:(OI)(CI)F' '*S-1-5-20:(OI)(CI)RX' | Out-Null
    $act = New-ScheduledTaskAction -Execute "$SgcProg\sg-client.exe" -Argument "run -c `"$SgcData\config.json`"" -WorkingDirectory $SgcProg
    $prn = New-ScheduledTaskPrincipal -UserId 'NT AUTHORITY\NETWORKSERVICE' -LogonType ServiceAccount -RunLevel Limited
    $set = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable `
        -ExecutionTimeLimit ([TimeSpan]::Zero) -RestartCount 999 -RestartInterval (New-TimeSpan -Minutes 1) -MultipleInstances IgnoreNew
    Register-ScheduledTask -TaskName $SgcTask -Action $act -Trigger (New-ScheduledTaskTrigger -AtStartup) -Principal $prn -Settings $set `
        -Description 'Xray client for selected apps: socks 127.0.0.1:10818 -> exit server' -Force | Out-Null
    Start-ScheduledTask -TaskName $SgcTask
    $ready = Wait-ClientReady
    if ($ready.State -ne 'OK') { Bad $ready.Detail; return $false }
    Ok "Клиент готов. $($ready.Detail)"
    return $true
}

# ---------------------------------------------------------------- прямой выход для WorkDesk
function Get-DirectPassword {
    if (!(Test-Path -LiteralPath $DirectCfg)) { return '' }
    try { return [string]@((Get-Content -LiteralPath $DirectCfg -Raw -Encoding UTF8 -ErrorAction Stop | ConvertFrom-Json).inbounds[0].settings.accounts)[0].pass } catch { return '' }
}
# Клиент выпускает только через названную сетевую карту, поэтому Happ (своя виртуальная карта) его не перехватывает.
# Пароль - чтобы другие программы компьютера не могли выйти через этот порт. IPv6 закрыт: WorkDesk уходит на IPv4.
function New-DirectConfig([string]$card, [string]$pass) {
    $c = [ordered]@{
        log = [ordered]@{ loglevel = 'warning'; access = 'none' }
        inbounds = @([ordered]@{ tag = 'direct-in'; listen = '127.0.0.1'; port = $DirectPort; protocol = 'socks'
            settings = [ordered]@{ auth = 'password'; accounts = @([ordered]@{ user = 'vpnsoft'; pass = $pass }); udp = $true; ip = '127.0.0.1' } })
        outbounds = @(
            [ordered]@{ tag = 'direct'; protocol = 'freedom'; streamSettings = [ordered]@{ sockopt = [ordered]@{ interface = $card } } }
            [ordered]@{ tag = 'block'; protocol = 'blackhole' })
        routing = [ordered]@{ domainStrategy = 'AsIs'; rules = @([ordered]@{ type = 'field'; ip = @('127.0.0.0/8', '::/0'); outboundTag = 'block' }) }
    }
    return ($c | ConvertTo-Json -Depth 20)
}
function Test-DirectListener {
    $l = @(Get-NetTCPConnection -State Listen -LocalPort $DirectPort -ErrorAction SilentlyContinue)
    return [bool]($l.Count -and (Get-Process -Id $l[0].OwningProcess -ErrorAction SilentlyContinue).ProcessName -eq $DirectId)
}
function Stop-Direct {
    if (Get-ScheduledTask -TaskName $DirectTask -ErrorAction SilentlyContinue) {
        Stop-ScheduledTask -TaskName $DirectTask -ErrorAction SilentlyContinue
        Unregister-ScheduledTask -TaskName $DirectTask -Confirm:$false
    }
    Get-Process $DirectId -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
}
function Remove-Direct {
    Stop-Direct
    Start-Sleep -Milliseconds 500
    Remove-Item -LiteralPath $DirectExe, $DirectCfg -Force -ErrorAction SilentlyContinue
}
function Install-Direct {
    try {
        $gw = Get-PhysicalGateway
        if (!$gw) { Bad 'WorkDesk: не найдена сетевая карта с выходом в интернет. Подключите сеть и повторите.'; return $false }
        $pass = Get-DirectPassword
        if (!$pass) { $pass = [guid]::NewGuid().ToString('N') + [guid]::NewGuid().ToString('N') }
        Stop-Direct
        Start-Sleep -Milliseconds 700
        New-Item -ItemType Directory -Force -Path $SgcProg, $SgcData | Out-Null
        Copy-Item -LiteralPath (Join-Path $Root 'sg-client\sg-client.exe') $DirectExe -Force -ErrorAction Stop
        Unblock-File -LiteralPath $DirectExe
        [IO.File]::WriteAllText($DirectCfg, (New-DirectConfig $gw.InterfaceAlias $pass), (New-Object Text.UTF8Encoding $false))
        & icacls.exe $SgcData /inheritance:r /grant:r '*S-1-5-18:(OI)(CI)F' '*S-1-5-32-544:(OI)(CI)F' '*S-1-5-20:(OI)(CI)RX' | Out-Null
        $act = New-ScheduledTaskAction -Execute $DirectExe -Argument "run -c `"$DirectCfg`"" -WorkingDirectory $SgcProg
        $prn = New-ScheduledTaskPrincipal -UserId 'NT AUTHORITY\NETWORKSERVICE' -LogonType ServiceAccount -RunLevel Limited
        $set = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable `
            -ExecutionTimeLimit ([TimeSpan]::Zero) -RestartCount 999 -RestartInterval (New-TimeSpan -Minutes 1) -MultipleInstances IgnoreNew
        Register-ScheduledTask -TaskName $DirectTask -Action $act -Trigger (New-ScheduledTaskTrigger -AtStartup) -Principal $prn -Settings $set `
            -Description 'Direct exit for WorkDesk: socks 127.0.0.1:10819 (password) -> physical network card, past Happ' -Force -ErrorAction Stop | Out-Null
        Start-ScheduledTask -TaskName $DirectTask -ErrorAction Stop
        $until = (Get-Date).AddSeconds(15)
        while (!(Test-DirectListener) -and (Get-Date) -lt $until) { Start-Sleep -Milliseconds 300 }
        if (!(Test-DirectListener)) { Bad 'WorkDesk: клиент прямого выхода не запустился'; return $false }
        Ok "WorkDesk: клиент прямого выхода работает (карта «$($gw.InterfaceAlias)»)"
        return $true
    } catch { Bad "WorkDesk: прямой выход не настроен. $(Get-ErrText $_)"; return $false }
}
function Resolve-DirectProbe([string]$got, [string]$real, [string]$paris) {
    if (!$got) { return @('Error', 'нет ответа') }
    if (!$real) { return @('Unknown', 'адрес сетевой карты узнать не удалось, сравнить не с чем') }
    if ($got -eq $real) { return @('OK', 'выход напрямую, мимо VPN') }
    if ($got -eq $paris) { return @('Error', "выход через $ExitName, а не напрямую") }
    return @('Error', 'выход через VPN, а не напрямую')
}
# Две пробы: программа с именем из правила и программа с другим именем, запущенная из неё (как pythonw.exe из WorkDesk.exe).
function Invoke-DirectCheck {
    $dir = Join-Path $env:TEMP $DirectProbe
    $curl = "$env:SystemRoot\System32\curl.exe"
    $isIp = { param($s) if ("$s" -match '^\d{1,3}(\.\d{1,3}){3}$') { "$s" } else { '' } }
    $ask = { param($exe, $before, $extra)
        foreach ($url in 'https://api.ipify.org', 'https://checkip.amazonaws.com/') {
            $x = & $isIp (Invoke-Exe $exe "$before -q -4 -fsS --max-time 12 --noproxy * $extra $url" 14000).Out
            if ($x) { return $x }
        }
        return '' }
    try {
        New-Item -ItemType Directory -Force -Path $dir | Out-Null
        $gw = Get-PhysicalGateway
        $card = if ($gw) { (Get-NetIPAddress -InterfaceIndex $gw.InterfaceIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue | Select-Object -First 1).IPAddress }
        $real = if ($card) { & $ask $curl '' "--interface $card" } else { '' }
        $exe = Join-Path $dir "$DirectProbe.exe"
        $good = $true
        foreach ($p in @(@('программа из правила', $curl, ''), @('программа, запущенная из неё', "$env:SystemRoot\System32\cmd.exe", "/d /c $curl"))) {
            Copy-Item -LiteralPath $p[1] $exe -Force -ErrorAction Stop
            $state, $detail = Resolve-DirectProbe (& $ask $exe $p[2] '') $real $ExitIp
            if ($state -eq 'OK') { Ok "WorkDesk, $($p[0]): $detail" }
            else { $good = $false; if ($state -eq 'Unknown') { Info "WorkDesk, $($p[0]): $detail" } else { Bad "WorkDesk, $($p[0]): $detail" } }
        }
        return $good
    } catch { Bad "WorkDesk: проверка не удалась. $(Get-ErrText $_)"; return $false }
    finally { Remove-Item $dir -Recurse -Force -ErrorAction SilentlyContinue }
}

# ---------------------------------------------------------------- ProxiFyre
function Install-ProxiFyre {
    if (Get-Service $PfSvc -ErrorAction SilentlyContinue) { Ok 'ProxiFyre уже установлен'; return $true }
    $setup = Get-ChildItem $Root -Filter 'ProxiFyre-*-win-x64-setup.exe' | Sort-Object Name | Select-Object -Last 1
    if (-not $setup) { Bad "нет установщика ProxiFyre-*-win-x64-setup.exe рядом с этим файлом"; return $false }
    Info "ставлю $($setup.Name) (1-2 минуты, окон не будет)..."
    Unblock-File $setup.FullName -ErrorAction SilentlyContinue
    $p = Start-Process $setup.FullName -ArgumentList '/quiet /norestart' -Wait -PassThru
    $reboot = $p.ExitCode -in 3010, 1641
    if ($p.ExitCode -ne 0) { Info "установщик ProxiFyre закончил с кодом $($p.ExitCode)" }
    Start-Sleep -Seconds 2
    if (Get-Service $PfSvc -ErrorAction SilentlyContinue) {
        Ok "ProxiFyre установлен$(if ($reboot) { '. Windows просит перезагрузку: сделайте её после установки' })"
        # его сетевой драйвер на несколько секунд отключает сеть: дальше нужна связь
        $u = (Get-Date).AddSeconds(60)
        while (!(Get-PhysicalGateway) -and (Get-Date) -lt $u) { Start-Sleep -Seconds 1 }
        return $true
    }
    if ($reboot) { Bad 'Windows просит перезагрузку. Перезагрузите компьютер, откройте VPN Soft и нажмите 1 ещё раз.' }
    else { Bad "ProxiFyre не установился$(if ($p.ExitCode -eq 1618) { ': Windows сейчас ставит что-то другое. Подождите и повторите' })." }
    return $false
}

# ---------------------------------------------------------------- всё нужное для установки: программы Xray и ProxiFyre, ссылка доступа
# Чужие программы мы не раздаём: они скачиваются с официальных страниц, ровно этих версий, и сверяются по контрольной сумме.
$XrayUrl = 'https://github.com/XTLS/Xray-core/releases/download/v26.11.9/Xray-windows-64.zip'
$XrayZip = '1262522266337B824F07BEB8E1375786B437683B3890105469088F8E17E0A69D'
$XrayExe = '1CA7A2CF61BA2C5D20B21A80D405B57933939751081CB289F07BD8DDF7CC3185'
$PfUrl   = 'https://github.com/wiresock/proxifyre/releases/download/v2.11.0/ProxiFyre-2.11.0-win-x64-setup.exe'
$PfSha   = '4FFA415134D8FF3983B2CFA594BF7C2460751A97F19CDF7B7D4B7D7F401E5D7E'
function Save-Bytes([string]$path, [byte[]]$bytes) {      # сначала рядом, потом замена: обрыв не оставит половину файла
    New-Item -ItemType Directory -Force -Path (Split-Path $path -Parent) | Out-Null
    [IO.File]::WriteAllBytes("$path.new", $bytes)
    Move-Item -LiteralPath "$path.new" $path -Force -ErrorAction Stop
}
function Get-Parts {
    $exe = Join-Path $Root 'sg-client\sg-client.exe'
    if ((Get-Sha $exe) -ne $XrayExe) {
        Info 'скачиваю клиент Xray с его страницы на GitHub (17 МБ)...'
        $zip = Receive-File $XrayUrl 60MB 300 $Port
        if (!$zip) { throw 'клиент Xray не скачался, проверьте интернет' }
        if ((Get-BytesSha $zip) -ne $XrayZip) { throw 'скачанный клиент Xray не тот: не совпала контрольная сумма' }
        Add-Type -AssemblyName System.IO.Compression
        $z = New-Object IO.Compression.ZipArchive (New-Object IO.MemoryStream (,$zip)), ([IO.Compression.ZipArchiveMode]::Read)
        try {
            foreach ($p in @('LICENSE', 'LICENSE'), @('xray.exe', 'sg-client.exe')) {      # имя xray.exe другие VPN-программы принимают за петлю
                $m = New-Object IO.MemoryStream; $st = $z.GetEntry($p[0]).Open()
                try { $st.CopyTo($m) } finally { $st.Dispose() }
                if ($p[0] -eq 'xray.exe' -and (Get-BytesSha $m.ToArray()) -ne $XrayExe) { throw 'клиент Xray в архиве не тот' }
                Save-Bytes (Join-Path $Root "sg-client\$($p[1])") $m.ToArray()
            }
        } finally { $z.Dispose() }
        Start-Sleep -Seconds 1
        if ((Get-Sha $exe) -ne $XrayExe) { throw 'Windows убрала скачанный клиент Xray. Откройте «Безопасность Windows», «Журнал защиты» и посмотрите, что там написано' }
    }
    $setup = Join-Path $Root ($PfUrl.Split('/')[-1])
    if (!(Get-Service $PfSvc -ErrorAction SilentlyContinue) -and (Get-Sha $setup) -ne $PfSha) {
        Info 'скачиваю ProxiFyre с его страницы на GitHub (3 МБ)...'
        $b = Receive-File $PfUrl 60MB 180 $Port
        if (!$b) { throw 'ProxiFyre не скачался, проверьте интернет' }
        if ((Get-BytesSha $b) -ne $PfSha) { throw 'скачанный ProxiFyre не тот: не совпала контрольная сумма' }
        Save-Bytes $setup $b
    }
}
function Read-Hidden([string]$q) {      # ссылка доступа - это ключ: на экране вместо неё звёздочки
    $p = [Runtime.InteropServices.Marshal]::SecureStringToBSTR((Read-Host $q -AsSecureString))
    try { $s = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($p).Trim(); Add-LinkSecrets $s; return $s } finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($p) }
}
function Read-AccessLink {
    Write-Host ''
    Write-Host '  Нужна ваша личная ссылка доступа, она начинается с vless://'
    Write-Host '  Скопируйте её и нажмите здесь Enter.'
    $s = Read-Hidden '  Ссылка'
    if (!$s) { $s = "$(Get-Clipboard -Raw -ErrorAction SilentlyContinue)".Trim() }
    if (!$s) { throw 'ссылка не скопирована' }
    Add-LinkSecrets $s
    return $s
}
function Measure-Config([string]$json) {      # адрес выхода через эти настройки: отдельный клиент на свободном порту, установленное не задето
    $exe = Join-Path $Root 'sg-client\sg-client.exe'
    $tmp = Join-Path $Root "sg-client\check-$PID.json"
    $l = New-Object Net.Sockets.TcpListener ([Net.IPAddress]::Loopback), 0; $l.Start(); $free = $l.LocalEndpoint.Port; $l.Stop()
    $c = $json | ConvertFrom-Json; $c.inbounds[0].port = $free
    $run = $null
    try {
        [IO.File]::WriteAllText($tmp, ($c | ConvertTo-Json -Depth 30))
        if ((Invoke-Exe $exe "run -test -c `"$tmp`"").Code -ne 0) { throw 'клиент не принял эту ссылку' }
        $run = Start-Process $exe -ArgumentList "run -c `"$tmp`"" -WindowStyle Hidden -PassThru
        $u = (Get-Date).AddSeconds(15)
        while (!(Test-Port $free) -and !$run.HasExited -and (Get-Date) -lt $u) { Start-Sleep -Milliseconds 200 }
        foreach ($url in 'https://api.ipify.org', 'https://checkip.amazonaws.com/', 'https://api.ipify.org') {
            $r = Convert-IpResult (Invoke-Exe "$env:SystemRoot\System32\curl.exe" "-q -4 -fsS --max-time 15 --max-filesize 128 --noproxy localhost --socks5-hostname 127.0.0.1:$free $url") ''
            if ($r.State -eq 'OK') { return $r.IP }
        }
        throw 'сервер по этой ссылке не отвечает'
    } finally {
        if ($run) { try { if (!$run.HasExited) { $run.Kill(); [void]$run.WaitForExit(5000) } } catch {}; $run.Dispose() }
        Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue
    }
}
function Initialize-Install {      # до любых изменений на компьютере: файлы на месте, ссылка рабочая, адрес выхода известен
    try {
        if (![Environment]::Is64BitOperatingSystem -or $env:PROCESSOR_ARCHITECTURE -eq 'ARM64') { throw 'нужна 64-разрядная Windows на обычном процессоре, не ARM' }
        if (!(Test-Path "$env:SystemRoot\System32\curl.exe")) { throw 'нужна Windows 10 версии 1803 или новее' }
        Get-Parts
        $file = Join-Path $Root 'sg-client\config.json'
        $json = ''; $name = $StdName
        if (!(Test-Path -LiteralPath $file)) {
            if ($ExitIp -and (Test-Path -LiteralPath "$SgcData\config.json")) {      # папка новая, а программа уже стоит: ссылка у неё есть
                Save-Bytes $file ([IO.File]::ReadAllBytes("$SgcData\config.json"))
                return $true
            }
            $cfg = ConvertTo-ClientConfig (Read-AccessLink)
            $json = $cfg.Json
            $label = ($cfg.Label -replace '[^\p{L}\p{N} ._()-]', '').Trim()
            if ($label) { $name = $label.Substring(0, [Math]::Min(24, $label.Length)).Trim() }
        } elseif ($ExitIp) { return $true }
        Info 'проверяю связь с сервером...'
        $utf = New-Object Text.UTF8Encoding $false
        $ip = Measure-Config $(if ($json) { $json } else { [IO.File]::ReadAllText($file) })
        $keep = [ordered]@{ exitIp = $ip; exitName = $name }
        foreach ($k in 'oldName', 'directMask') { if ($Here.$k) { $keep[$k] = $Here.$k } }
        Save-Bytes $LocalFile $utf.GetBytes(($keep | ConvertTo-Json))
        if ($json) { Save-Bytes $file $utf.GetBytes($json) }
        $script:StdIp = $script:ExitIp = $ip; $script:StdName = $script:ExitName = $name
        Ok "Сервер отвечает, сайты увидят адрес $ip"
        return $true
    } catch { Bad "Не установлено: $(Get-ErrText $_). На компьютере ничего не изменилось."
        if ((Get-SacState) -eq 1) { Info 'В Windows включено «Интеллектуальное управление приложениями». Оно может не пускать клиент Xray: у него нет подписи.' }
        return $false }
}

# ---------------------------------------------------------------- общий код меню и Стража: какие процессы под правилом и как их закрыть
# Этот кусок выполняется здесь же (меню закрывает программы при перезапуске ProxiFyre) и вставляется в guard.ps1.
# guard.ps1 пишется в ASCII - поэтому внутри $MatchCode и $GuardCode только латиница.
$MatchCode = @'
# our rule: no id and the address of the client; the version before 2026-12-24 marked it with an id
function Find-ManagedProxy($config) {
    $owned = @($config.proxies | Where-Object { $_.id -like 'vpn*-sg' })
    if (!$owned.Count) {
        $owned = @($config.proxies | Where-Object { !$_.id -and ($_.socks5ProxyEndpoint -eq "127.0.0.1:$Port") })
    }
    if ($owned.Count -gt 1) { throw 'Ambiguous VPN Soft rules' }
    return $owned
}
$never = @('System', 'Idle', 'smss', 'csrss', 'wininit', 'winlogon', 'services', 'lsass', 'svchost', 'explorer', 'dwm',
           'ProxiFyre', 'sg-client', 'vpnsoft-direct', 'vpnsoft-sites', 'Happ', 'happd', 'xray', 'sing-box', 'GoogleDriveFS')
$siteNames = @('telegram', 'rutracker')
# more names like that and usual install places come with the list from the page: a line with a backslash is a place in the user profile
$listData = @{ File = 'C:\ProgramData\ChatGPT-Guard\list-guard.txt'; Skip = $siteNames; Known = @() }
function Update-ListData {
    try {
        if (-not [IO.File]::Exists($listData.File)) { return }
        $x = @([IO.File]::ReadAllLines($listData.File) | Where-Object { $_ })
        $listData.Skip = @($siteNames) + @($x | Where-Object { $_.IndexOf('\') -lt 0 })
        $listData.Known = @($x | Where-Object { $_.IndexOf('\') -ge 0 })
    } catch {}
}
Update-ListData
function Test-Match([string]$path, $names) {
    $path = $path -replace 'manus(?=[ck]rip|k)', ''      # Manuskript and "manuscript" are not Manus
    # the bare name telegram is skipped: Downloads\Telegram Desktop holds files of other programs, the masks do the job
    foreach ($x in $names) { if ($x -and $listData.Skip -notcontains $x -and $path.IndexOf($x, [StringComparison]::OrdinalIgnoreCase) -ge 0) { return $true } }
    return $false
}
# does the ProxiFyre rule itself know this file: a name without a backslash is the whole exe name, with a backslash - a part of the path
function Test-Routed([string]$path, $names) {
    $exe = [IO.Path]::GetFileNameWithoutExtension($path)
    foreach ($x in $names) {
        if (-not $x) { continue }
        if ($x.IndexOf('\') -ge 0) { if ($path.IndexOf($x, [StringComparison]::OrdinalIgnoreCase) -ge 0) { return $true } }
        elseif ($exe -eq $x) { return $true }
    }
    return $false
}
# Kills every process whose exe path contains one of $names, together with everything it started.
# $startedBefore: only processes started before this time ($null = all of them). Outputs the names of killed processes.
# Never killed: this process and its parents (the menu may have been started from a listed program). Not killed as a child:
# the menu window, WorkDesk and, with $keepBrowsers, an ordinary browser window opened from a listed program.
function Test-LeaveOpen($p, [bool]$keepBrowsers) {
    $n = [IO.Path]::GetFileNameWithoutExtension([string]$p.Name)
    $c = [string]$p.CommandLine
    if ($n -eq 'WorkDesk') { return $true }
    if ($n -eq 'powershell') { return ($c -match '(?i)\s-File\s+"?[A-Z]:\\[^"]*\\VPN Soft\.ps1"?(\s+-(Rollback|Install))?\s*$') }
    if (!$keepBrowsers -or @('chrome', 'msedge', 'firefox', 'opera', 'browser', 'brave', 'vivaldi') -notcontains $n) { return $false }
    # a browser driven by a program (headless, remote debugging, own profile) is a part of that program
    return ([string]$p.ExecutablePath -match '(?i)\\(Google\\Chrome|Microsoft\\Edge|Yandex\\YandexBrowser|BraveSoftware|Mozilla Firefox|Opera[^\\]*|Vivaldi)\\' -and
            $c -and $c -notmatch '(?i)--headless|--remote-debugging|--user-data-dir')
}
# Ids of the processes under $names and of everything they started. $all = Win32_Process list. $leave = $null: every child counts,
# otherwise the ones Test-LeaveOpen names are left out ($leave = $keepBrowsers).
function Find-Matched($all, $names, $startedBefore, $leave) {
    $byId = @{}
    foreach ($p in $all) { $byId[[int]$p.ProcessId] = $p }
    $hit = New-Object 'System.Collections.Generic.HashSet[int]'
    foreach ($p in $all) {
        $path = if ($p.ExecutablePath) { $p.ExecutablePath } else { [string]$p.Name }
        if ((Test-Match $path $names) -and (-not $startedBefore -or $p.CreationDate -lt $startedBefore)) {
            [void]$hit.Add([int]$p.ProcessId)
        }
    }
    do {
        $before = $hit.Count
        foreach ($p in $all) {
            $pp = [int]$p.ParentProcessId
            if ($hit.Contains($pp) -and -not $hit.Contains([int]$p.ProcessId)) {
                $par = $byId[$pp]
                if ($par -and $p.CreationDate -ge $par.CreationDate -and ($null -eq $leave -or -not (Test-LeaveOpen $p $leave))) { [void]$hit.Add([int]$p.ProcessId) }
            }
        }
    } while ($hit.Count -gt $before)
    return ,$hit
}
function Stop-Matched($names, $startedBefore, [bool]$keepBrowsers = $false) {
    $all = @(Get-CimInstance Win32_Process -ErrorAction SilentlyContinue)
    $byId = @{}
    foreach ($p in $all) { $byId[[int]$p.ProcessId] = $p }
    $hit = Find-Matched $all $names $startedBefore $keepBrowsers
    $own = $byId[[int]$PID]
    [void]$hit.Remove([int]$PID)
    for ($i = 0; $own -and $i -lt 30; $i++) {
        $par = $byId[[int]$own.ParentProcessId]
        if (-not $par -or $par.CreationDate -gt $own.CreationDate) { break }
        [void]$hit.Remove([int]$par.ProcessId)
        $own = $par
    }
    $killed = @()
    foreach ($id in $hit) {
        $pr = Get-Process -Id $id -ErrorAction SilentlyContinue
        if ($pr -and ($never -notcontains $pr.Name)) {
            Stop-Process -Id $id -Force -ErrorAction SilentlyContinue
            $killed += $pr.Name
        }
    }
    return $killed
}
# is the client port open on this PC (.NET table: about a millisecond; Get-NetTCPConnection goes through WMI)
function Test-Port([int]$p) {
    foreach ($e in [Net.NetworkInformation.IPGlobalProperties]::GetIPGlobalProperties().GetActiveTcpListeners()) { if ($e.Port -eq $p) { return $true } }
    return $false
}
function Get-PhysicalGateway {    # default route with a real next hop (a TUN like Happ's has next hop 0.0.0.0)
    $best = $null; $bestM = [int]::MaxValue
    foreach ($r in @(Get-NetRoute -DestinationPrefix '0.0.0.0/0' -AddressFamily IPv4 -ErrorAction SilentlyContinue)) {
        if (-not $r.NextHop -or $r.NextHop -eq '0.0.0.0') { continue }
        $if = Get-NetIPInterface -InterfaceIndex $r.InterfaceIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue
        if (-not $if -or $if.ConnectionState -ne 'Connected') { continue }
        $m = [int]$r.RouteMetric + [int]$if.InterfaceMetric
        if ($m -lt $bestM) { $best = $r; $bestM = $m }
    }
    return $best
}
# a TUN adapter (Happ) takes the traffic of the whole computer: a very wide route with no next hop
function Test-Tunnel {
    foreach ($r in @(Get-NetRoute -AddressFamily IPv4 -ErrorAction SilentlyContinue)) {
        if ("$($r.NextHop)" -ne '0.0.0.0' -or "$($r.DestinationPrefix)" -notmatch '^(\d+)\.\d+\.\d+\.\d+/([0-8])$') { continue }
        if ([int]$Matches[1] -in 10, 127 -or [int]$Matches[1] -ge 224) { continue }
        $if = Get-NetIPInterface -InterfaceIndex $r.InterfaceIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue
        if (-not $if -or "$($if.ConnectionState)" -eq 'Connected') { return $true }
    }
    return $false
}
function Get-ErrText($e) { if ($e.Exception.InnerException) { $e.Exception.InnerException.Message } else { $e.Exception.Message } }
# ---- listed sites in any program: Windows asks their names at $webDns (NRPT rules). $webAsk = one plain question for that port.
$webAsk = [byte[]](@(7,7,1,0,0,1,0,0,0,0,0,0,7) + [Text.Encoding]::ASCII.GetBytes('vpnsoft') + @(5) + [Text.Encoding]::ASCII.GetBytes('check') + @(0,0,1,0,1))
# Makes the name rules of Windows equal to $want (empty = no rules). New ones first, then the old ones go: no gap. Outputs $true if
# anything changed. Self-contained: the guard runs it in a background runspace. $busy: the menu is at work, stop.
function Set-WebRules {
    param($want, [string]$dns, [string]$note, [string]$busy)
    $want = @($want | Where-Object { $_ })
    $old = @(Get-DnsClientNrptRule -ErrorAction Stop | Where-Object { $_.Comment -eq $note })
    $have = @($old | ForEach-Object { $_.Namespace })
    if ($have.Count -eq $want.Count -and -not @($want | Where-Object { $_ -notin $have }).Count) { return }
    for ($i = 0; $i -lt $want.Count; $i += 50) {      # Windows takes at most 50 names in one rule
        if ($busy -and [IO.File]::Exists($busy)) { return }
        Add-DnsClientNrptRule -Namespace @($want[$i..([Math]::Min($i + 49, $want.Count - 1))]) -NameServers $dns -Comment $note -ErrorAction Stop | Out-Null
    }
    foreach ($r in $old) { Remove-DnsClientNrptRule -Name $r.Name -Force -ErrorAction Stop }
    Clear-DnsClientCache -ErrorAction SilentlyContinue
    return $true
}
# ---- Windows block (WFP): ids and helpers shared by the menu and the guard (class VkWfp, see $WfpCode)
$wfpProv = [guid]'8f6a2d41-3c7b-4e19-b0d2-6a5e4c1f9a30'
$wfpSub  = [guid]'8f6a2d41-3c7b-4e19-b0d2-6a5e4c1f9a31'
$wfpName = 'VPN Soft'
function Get-WfpLayers { @([VkWfp]::LayerConnectV4, [VkWfp]::LayerConnectV6) }
function Initialize-Wfp($h) {
    [VkWfp]::EnsureProvider($h, $wfpProv, 'VPN Soft')
    [VkWfp]::EnsureSublayer($h, $wfpSub, $wfpProv, 'VPN Soft', 0xF000)
}
# Persistent block of everything but loopback for one exe; returns the filter keys. The guard's permit (weight 10) beats a block of
# weight 1. A file the ProxiFyre rule does not know gets weight 15: the permit does not open it, so it cannot go past the exit.
function Add-WfpBlock($h, [string]$path, $names = $null) {
    $keys = @()
    $weight = if ($names -and -not (Test-Routed $path $names)) { 15 } else { 1 }
    [VkWfp]::Begin($h)
    try {
        foreach ($l in (Get-WfpLayers)) {
            $k = [VkWfp]::KeyFor('block', $path, $l)
            [void][VkWfp]::DeleteFilter($h, $k)
            [void][VkWfp]::AddFilter($h, $k, "$wfpName block|$path", $l, $wfpSub, $wfpProv, $true, $true, $weight, $path)
            $keys += "$k"
        }
        [VkWfp]::Commit($h)
    } catch { [VkWfp]::Abort($h); throw }
    return $keys
}
# exe path -> keys of its block filters (case-insensitive)
function Get-WfpBlocks($h) {
    $r = @{}
    foreach ($e in [VkWfp]::SublayerFilters($h, $wfpSub)) {
        $i = $e.IndexOf('|')
        $name = $e.Substring($i + 1)
        $cut = $name.IndexOf(' block|')      # any name before it: an older version may have signed the filter differently
        if ($cut -lt 0) { continue }
        $p = $name.Substring($cut + 7)
        if (-not $r.ContainsKey($p)) { $r[$p] = @() }
        $r[$p] += $e.Substring(0, $i)
    }
    return $r
}
# may this exe get a Windows block: under the rule and not a system/VPN program
function Test-Blockable([string]$path, $names) {
    return ((Test-Match $path $names) -and ($never -notcontains [IO.Path]::GetFileNameWithoutExtension($path)))
}
# Exe files of the listed programs to block in advance, before they ever run ($names = names from the ProxiFyre rule):
#  - where the default programs install themselves, for every user profile - even if they are not installed yet;
#  - every exe on disk in a folder named like a listed program (installed, maybe never started) in the usual install
#    places: Program Files, WindowsApps, ProgramData, and AppData\Local, AppData\Roaming, npm, .local, .cache of every user;
#  - dot folders of a profile named like a listed program (.claude, .codex, .kimi-...) and openai.exe of every Python.
# Self-contained: the guard runs it in a background runspace, so it gets everything as arguments (Get-ScanArgs).
# Outputs full paths; unreadable folders are skipped.
function Get-ScanArgs($names) { return @(@($names | Where-Object { $listData.Skip -notcontains $_ -and -not "$_".StartsWith('site:') }), @($listData.Known)) }      # site: = a site added by the user
function Find-ProgramExe {
    param($names, $more)
    $hit = { param([string]$s) $s = $s -replace 'manus(?=[ck]rip|k)', ''; foreach ($x in $names) { if ($x -and $s.IndexOf([string]$x, [StringComparison]::OrdinalIgnoreCase) -ge 0) { return $true } }; return $false }
    $profiles = @()
    try {
        $profiles = @(Get-ChildItem 'Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows NT\CurrentVersion\ProfileList' -ErrorAction Stop |
            Where-Object { $_.PSChildName -like 'S-1-5-21-*' } |
            ForEach-Object { [Environment]::ExpandEnvironmentVariables([string]$_.GetValue('ProfileImagePath')) } |
            Where-Object { $_ -and [IO.Directory]::Exists($_) })
    } catch {}
    $out = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
    # usual install places (fixed paths, no version in them); blocked even before the program is installed
    $known = @('AppData\Local\AnthropicClaude\claude.exe', 'AppData\Local\AnthropicClaude\Update.exe', '.local\bin\claude.exe',
               'AppData\Local\Programs\Claude\Claude.exe', 'AppData\Local\Programs\Antigravity\Antigravity.exe',
               'AppData\Local\Programs\Kimi\Kimi.exe', 'AppData\Local\Programs\Devin\Devin.exe',
               'AppData\Local\Programs\Gemini\Gemini.exe', 'AppData\Local\Programs\ChatGPT\ChatGPT.exe',
               'AppData\Local\Programs\Codex\Codex.exe', 'AppData\Local\Discord\Update.exe',
               'AppData\Roaming\Telegram Desktop\Telegram.exe', 'AppData\Roaming\Telegram Desktop\Updater.exe',
               'AppData\Roaming\npm\node_modules\@openai\codex\vendor\x86_64-pc-windows-msvc\codex\codex.exe') + @($more | Where-Object { $_ })
    foreach ($p in $profiles) { foreach ($k in $known) { [void]$out.Add((Join-Path $p $k)) } }
    $pf = $env:ProgramFiles
    if ($pf) { foreach ($k in @('Antigravity\Antigravity.exe', 'Claude\Claude.exe')) { [void]$out.Add((Join-Path $pf $k)) } }
    $px = ${env:ProgramFiles(x86)}; $pd = $env:ProgramData
    if ($px) { foreach ($k in @('Battle.net\Battle.net.exe', 'Battle.net\Battle.net Launcher.exe')) { [void]$out.Add((Join-Path $px $k)) } }
    if ($pd) { foreach ($k in @('Battle.net\Agent\Agent.exe', 'Battle.net_components\battlenet_helpersvc\AgentHelper.exe')) { [void]$out.Add((Join-Path $pd $k)) } }
    # folders to search: path and how deep a folder named like a program may be (1 = right in it, 2 = one level lower)
    $roots = New-Object System.Collections.ArrayList
    foreach ($r in @($pf, ${env:ProgramFiles(x86)}, $env:ProgramData)) { if ($r) { [void]$roots.Add(@($r, 2)) } }
    if ($pf) { [void]$roots.Add(@((Join-Path $pf 'WindowsApps'), 1)) }      # MSIX: ChatGPT, Codex, Claude (the guard as SYSTEM can read it)
    foreach ($p in $profiles) {
        foreach ($s in @('AppData\Local', 'AppData\Roaming', 'AppData\Roaming\npm\node_modules', '.local', '.cache')) { [void]$roots.Add(@((Join-Path $p $s), 2)) }
        foreach ($s in @('AppData\Local\Programs\Python', 'AppData\Roaming\Python')) {
            try { foreach ($c in [IO.Directory]::GetDirectories((Join-Path $p $s))) { [void]$roots.Add(@((Join-Path $c 'Scripts'), 0)) } } catch {}
        }
    }
    # Blizzard games may be on another drive: Battle.net keeps their folders in product.db, some are in the uninstall list
    $games = @()
    if ($pd) {
        try {
            $db = [Text.Encoding]::UTF8.GetString([IO.File]::ReadAllBytes((Join-Path $pd 'Battle.net\Agent\product.db')))
            $games += @([regex]::Matches($db, '[A-Za-z]:[/\\][^\x00-\x1f"<>|?*]+') | ForEach-Object { $_.Value })
        } catch {}
    }
    foreach ($k in @('HKEY_LOCAL_MACHINE\SOFTWARE\WOW6432Node', 'HKEY_LOCAL_MACHINE\SOFTWARE')) {
        try {
            foreach ($u in @(Get-ChildItem "Registry::$k\Microsoft\Windows\CurrentVersion\Uninstall" -ErrorAction Stop)) {
                if ([string]$u.GetValue('Publisher') -like 'Blizzard*') { $games += [string]$u.GetValue('InstallLocation') }
            }
        } catch {}
    }
    foreach ($g in @($games | Where-Object { $_ } | ForEach-Object { $_.Replace('/', '\').TrimEnd('\') } | Sort-Object -Unique)) {
        if ($g.Length -gt 3 -and (& $hit ($g + '\'))) { [void]$roots.Add(@($g, 0, $true)) }
    }
    foreach ($p in $profiles) {      # last: they may be large and must not use up the budget
        try {
            foreach ($c in @([IO.Directory]::GetDirectories($p, '.*') | Sort-Object { $_ -like '*\.claude' })) {      # .claude holds whole projects
                if (([int][IO.File]::GetAttributes($c) -band 1024) -ne 0) { continue }
                if (& $hit ($c.Substring($p.TrimEnd('\').Length) + '\')) { [void]$roots.Add(@($c, 0, $true)) }
            }
        } catch {}
    }
    $budget = 100000     # folders looked into per search, at most
    foreach ($rt in $roots) {
        $root = ([string]$rt[0]).TrimEnd('\')
        if (-not [IO.Directory]::Exists($root)) { continue }
        $cut = 0
        if (& $hit ($root + '\')) { $cut = $root.Length }      # a user profile named like a program: match below the root only
        $todo = New-Object System.Collections.Stack
        $todo.Push(@($root, 0, ($rt.Count -gt 2)))
        while ($todo.Count -and $budget -gt 0) {
            $d = $todo.Pop(); $dir = [string]$d[0]; $depth = [int]$d[1]; $inside = [bool]$d[2]
            $budget--
            try {
                foreach ($f in [IO.Directory]::GetFiles($dir, '*.exe')) {
                    if ($inside -or (& $hit ($f.Substring($cut)))) { [void]$out.Add($f) }
                }
                foreach ($c in [IO.Directory]::GetDirectories($dir)) {
                    if ($c -match '\\World of Warcraft\\(Data|_[^\\]+_\\(Cache|Interface|WTF|Logs|Errors|Fonts|Screenshots))$') { continue }      # game data, no programs
                    try { if (([int][IO.File]::GetAttributes($c) -band 1024) -ne 0) { continue } } catch { continue }    # 1024 = reparse point (link)
                    $in = $inside -or (& $hit (($c + '\').Substring($cut)))
                    if ($in -or ($depth + 1) -lt [int]$rt[1]) { $todo.Push(@($c, ($depth + 1), $in)) }
                }
            } catch {}
        }
    }
    foreach ($p in $out) { if (& $hit $p) { $p } }
}
'@
. ([scriptblock]::Create($MatchCode))

# ---------------------------------------------------------------- Страж
$GuardCode = @'
# ChatGPT-Guard (VPN Soft). "Programs" = processes matched by the ProxiFyre rule (appNames from app-config.json,
# substring of the exe path, case-insensitive) with everything they started. The guard kills them:
#  - while ProxiFyreService is not running or its SOCKS router has not started yet (checked every 0.5 s);
#  - if they were started before the router of the current ProxiFyre process started (old connections may bypass it);
#  - except when the menu switches one program (guard.keep): then they stay open, but blocked, until ProxiFyre is back;
#  - and restarts ProxiFyre if it reports that child-process tracking stopped (children would bypass the proxy).
# If the exit IP through the client is not __EXITIP__ twice in a row, it stops and disables the client task.
# Windows block (WFP): every exe of the listed programs gets a persistent block (everything but loopback) - it works from
# boot, without ProxiFyre and without this guard. The guard holds a permit only while ProxiFyre routes the programs; the
# permit lives in a dynamic WFP session, so if the guard dies Windows removes it at once and the block is back.
$log     = 'C:\ProgramData\ChatGPT-Guard\guard.log'
$cfg     = '__CFG__'
$pfLog   = Join-Path (Split-Path $cfg -Parent) 'logs\logfile.txt'
$svcName = 'ProxiFyreService'
$exitIp  = '__EXITIP__'
$sgTask  = '__SGTASK__'
$sgCfg   = '__SGCFG__'
$port    = __PORT__
$directCfg  = '__DIRECTCFG__'
$directTask = '__DIRECTTASK__'
$directPort = __DIRECTPORT__
$webCfg  = '__WEBCFG__'
$webTask = '__WEBTASK__'
$webDns  = '__WEBDNS__'
$webNote = '__WEBNOTE__'
$webList = '__WEBLIST__'
$webBusy = '__WEBBUSY__'
$fallback = @()

function Write-Log([string]$t) {
    try { if ((Get-Item -LiteralPath $log -ErrorAction Stop).Length -gt 1MB) { Move-Item -LiteralPath $log "$log.old" -Force -ErrorAction Stop } } catch {}
    Add-Content -Path $log -Value "$(Get-Date -Format s) $t" -ErrorAction SilentlyContinue
}
# heartbeat: the file time says when the guard was last alive; the menu also knows this version of the guard by this file name
$beat    = Join-Path (Split-Path $log -Parent) 'guard.alive'
$script:beatAt = [datetime]::MinValue
function Write-Beat {
    if (((Get-Date) - $script:beatAt).TotalSeconds -lt 10) { return }
    $script:beatAt = Get-Date
    try { [IO.File]::WriteAllText($beat, "$PID") } catch {}
}
# ProxiFyre stopped by itself: start it again after 5 s, then after 15, 30, 60 and every 120 s.
# The menu stops it on purpose too: then it leaves guard.pause, and the guard waits (3 minutes at most).
$pause   = Join-Path (Split-Path $log -Parent) 'guard.pause'
# switched off in the menu: no permit, the client is stopped, the programs stay open without internet
$off     = Join-Path (Split-Path $log -Parent) 'off.txt'
$script:downAt = $null
$script:upTries = 0
function Test-Paused {
    try { $age = ([datetime]::UtcNow - [IO.File]::GetLastWriteTimeUtc($pause)).TotalSeconds } catch { return $false }
    return ($age -gt -5 -and $age -lt 180)
}
function Start-Again($s) {
    if (-not $s -or $s.Status -ne 'Stopped' -or (Test-Paused)) { $script:downAt = $null; return }
    if (-not $script:downAt) { $script:downAt = Get-Date; return }
    $wait = @(5, 15, 30, 60, 120)[[Math]::Min($script:upTries, 4)]
    if (((Get-Date) - $script:downAt).TotalSeconds -lt $wait) { return }
    $script:upTries++
    $script:downAt = Get-Date
    & sc.exe start $svcName | Out-Null
    Write-Log "ProxiFyre was down - started by the guard (try $($script:upTries), sc.exe code $LASTEXITCODE)"
}
function Get-Names {
    Update-ListData
    try {
        $j = Get-Content $cfg -Raw -Encoding UTF8 -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop
        $n = @((Find-ManagedProxy $j).appNames | Where-Object { $_ -and $_.Length -ge 4 })
        $script:fallback = $n; return $n
    } catch {}
    return $fallback
}
function Stop-All($startedBefore, [string]$why) {
    $k = @(Stop-Matched (Get-Names) $startedBefore)
    if ($k.Count) { Write-Log "$why -> killed: $(($k | Sort-Object -Unique) -join ', ')" }
}

# ---- ProxiFyre log: when the service and its router started, whether child-process tracking stopped
$script:logPos = -1
$script:lastRun = $null
$script:lastUp = $null
$script:lastNoKids = $null
function Get-LogTime([string]$line) {
    $t = [datetime]::MinValue
    if ($line.Length -ge 24 -and [datetime]::TryParseExact($line.Substring(0, 24), 'yyyy-MM-dd HH:mm:ss.ffff',
            [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]::None, [ref]$t)) { return $t }
    return $null
}
function Read-PfLog {   # reads only the complete lines added since the last call
    $fs = $null
    try {
        $fs = [IO.File]::Open($pfLog, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]'ReadWrite, Delete')
        $len = $fs.Length
        if ($script:logPos -lt 0) { $script:logPos = [Math]::Max([long]0, $len - 1MB) }
        if ($len -lt $script:logPos) { $script:logPos = 0 }        # the log was rotated
        $n = [int][Math]::Min($len - $script:logPos, 8MB)
        if ($n -le 0) { return }
        $buf = New-Object byte[] $n
        [void]$fs.Seek($script:logPos, [IO.SeekOrigin]::Begin)
        $got = 0
        while ($got -lt $n) { $r = $fs.Read($buf, $got, $n - $got); if ($r -le 0) { break }; $got += $r }
        if ($got -le 0) { return }
        $last = [Array]::LastIndexOf($buf, [byte]10, $got - 1)
        if ($last -lt 0) { return }
        $script:logPos += $last + 1
        foreach ($l in ([Text.Encoding]::UTF8.GetString($buf, 0, $last + 1) -split "`n")) {
            if ($l -like '*ProxiFyre Service is running*') { $t = Get-LogTime $l; if ($t) { $script:lastRun = $t } }
            elseif ($l -like '*Local Router instance started successfully*') { $t = Get-LogTime $l; if ($t) { $script:lastUp = $t } }
            elseif ($l -like '*includeChildren) is DISABLED*') { $t = Get-LogTime $l; if ($t) { $script:lastNoKids = $t } }
        }
    } catch {
    } finally { if ($fs) { $fs.Dispose() } }
}

# ---- exit IP through the client (curl runs in the background, the loop does not wait for it)
$script:ipProc = $null
$script:ipAt = [datetime]::MinValue
$script:badExit = 0
function Test-Exit {
    if ($script:ipProc) {
        if (-not $script:ipProc.HasExited) {
            if (((Get-Date) - $script:ipAt).TotalSeconds -gt 26) { try { $script:ipProc.Kill() } catch {}; $script:ipProc = $null; $script:retryIp = !$script:retryIp }
            return
        }
        $out = $script:ipProc.StandardOutput.ReadToEnd().Trim()
        $rc = $script:ipProc.ExitCode; if ($rc -ne 0) { $out = "" }
        $script:ipProc = $null
        $valid = $out -match '^\d{1,3}(\.\d{1,3}){3}$' -and ($out -as [ipaddress]) -and ([ipaddress]$out).ToString() -eq $out
        $script:retryIp = !$valid -and !$script:retryIp
        if ($out -eq $exitIp) { $script:badExit = 0 }
        elseif ($valid) {
            $script:badExit++
            Write-Log "exit IP through the client is $out, not $exitIp (check $($script:badExit))"
            if ($script:badExit -ge 2) {
                Disable-ScheduledTask -TaskName $sgTask -ErrorAction SilentlyContinue | Out-Null
                Stop-ScheduledTask -TaskName $sgTask -ErrorAction SilentlyContinue
                Get-Process sg-client -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
                Write-Log "client task '$sgTask' stopped and disabled: exit IP $out is not $exitIp"
                $script:badExit = 0
            }
        }
        return
    }
    $every = if ($script:badExit -gt 0 -or $script:retryIp) { 3 } else { 15 }
    if (((Get-Date) - $script:ipAt).TotalSeconds -lt $every) { return }
    $script:ipAt = Get-Date
    if (-not (Test-Port $port)) { return }
    $target = if ($script:retryIp) { 'https://checkip.amazonaws.com/' } else { 'https://api.ipify.org' }
    $psi = New-Object System.Diagnostics.ProcessStartInfo "$env:SystemRoot\System32\curl.exe", "-q -4 -fs --max-filesize 128 --noproxy localhost --max-time 23 --socks5-hostname 127.0.0.1:$port $target"
    $psi.UseShellExecute = $false
    $psi.RedirectStandardOutput = $true
    $psi.CreateNoWindow = $true
    try { $script:ipProc = [System.Diagnostics.Process]::Start($psi) } catch { $script:ipProc = $null }
}

# ---- the client's own tunnel to its server goes past Happ (TUN): a host route via the physical gateway.
# Otherwise switching Happ on/off moves that tunnel and every connection of the listed programs drops.
# Routes are not persistent (gone after reboot); the guard re-adds them and follows a gateway change.
$script:routeAt = [datetime]::MinValue
$script:routeKey = $null
$script:myRoutes = @()
function Get-ClientServers {
    $ips = @()
    try {
        $c = Get-Content $sgCfg -Raw -ErrorAction Stop | ConvertFrom-Json
        foreach ($o in @($c.outbounds | Where-Object { $_.protocol -eq 'vless' })) {
            foreach ($v in @($o.settings.vnext)) {
                $a = [string]$v.address
                if ($a -match '^\d{1,3}(\.\d{1,3}){3}$') { $ips += $a }
                elseif ($a) { try { $ips += @([Net.Dns]::GetHostAddresses($a) | Where-Object { $_.AddressFamily -eq 'InterNetwork' } | ForEach-Object { $_.IPAddressToString }) } catch {} }
            }
        }
    } catch {}
    return @($ips | Sort-Object -Unique)
}
# Wi-Fi came back or the network changed: check the route at once, not up to 10 s later
$script:netSeen = $null
function Test-NetChange {
    try {
        $k = @(foreach ($n in [Net.NetworkInformation.NetworkInterface]::GetAllNetworkInterfaces()) {
            if ($n.OperationalStatus -ne 'Up' -or $n.NetworkInterfaceType -eq 'Loopback') { continue }
            $n.Id + '=' + (@($n.GetIPProperties().GatewayAddresses | ForEach-Object { "$($_.Address)" } | Sort-Object) -join ',')
        }) -join ';'
    } catch { return }
    if ($null -ne $script:netSeen -and $k -ne $script:netSeen) { $script:routeAt = [datetime]::MinValue }
    $script:netSeen = $k
}
# ---- direct exit of WorkDesk: its client is bound to one network card. Another card carries the internet now (Wi-Fi ->
# cable) - write its name and restart only this client. Its port is closed twice in a row - start it again.
$script:directDown = 0
function Update-Direct($gw) {
    if (-not $gw -or -not (Test-Path -LiteralPath $directCfg)) { $script:directDown = 0; return }
    try {
        $j = Get-Content -LiteralPath $directCfg -Raw -Encoding UTF8 -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop
        $opt = $j.outbounds[0].streamSettings.sockopt
        if ($opt.interface -ne $gw.InterfaceAlias) {
            $opt.interface = [string]$gw.InterfaceAlias
            [IO.File]::WriteAllText($directCfg, ($j | ConvertTo-Json -Depth 20), (New-Object Text.UTF8Encoding $false))
            Stop-ScheduledTask -TaskName $directTask -ErrorAction SilentlyContinue
            Get-Process vpnsoft-direct -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
            Start-Sleep -Milliseconds 300
            Start-ScheduledTask -TaskName $directTask -ErrorAction Stop
            $script:directDown = 0
            Write-Log "direct client (WorkDesk): network card changed to interface $($gw.InterfaceIndex)"
        } elseif (Test-Port $directPort) { $script:directDown = 0 }
        else {
            $script:directDown++
            if ($script:directDown -lt 2) { return }
            $script:directDown = 0
            Start-ScheduledTask -TaskName $directTask -ErrorAction Stop
            Write-Log 'direct client (WorkDesk): port was closed - started again'
        }
    } catch { Write-Log "direct client (WorkDesk) failed: $(Get-ErrText $_)" }
}
# ---- listed sites in any program: Windows asks their names at $webDns, the client there also carries the sites themselves.
# Every 5 s the guard asks it a name, without waiting in the loop. No answer in 2 s twice in a row - the client hangs or is
# gone: restart only this client (then not more often than every 20 s, 40 s ... 2 minutes). Still silent, or a TUN adapter is on
# (Happ closes port 53 for everyone else, then a living client is left alone) - the name rules of Windows are taken away, or these sites would open nowhere; they
# come back with the first answer. The wanted rules are in $webList. While the menu works on the sites, the guard does nothing.
$script:webUdp = $null
$script:webAt = [datetime]::MinValue
$script:webDown = 0
$script:webTries = 0
$script:webBad = 0
$script:webNext = [datetime]::MinValue
$script:webSet = ''        # what the rules are now: '' = not known, 'off' = none, otherwise the time of $webList
$script:webPs = $null
$script:webAr = $null
$script:webWant = ''
$script:webRetry = [datetime]::MinValue
$script:webTun = $false
function Test-WebBusy { $age = ([datetime]::UtcNow - [IO.File]::GetLastWriteTimeUtc($webBusy)).TotalSeconds; return ($age -gt -5 -and $age -lt 120) }
function Set-WebState([bool]$on) {      # the slow part runs in the background
    if ($script:webPs -or (Get-Date) -lt $script:webRetry) { return }
    $names = @()
    $want = 'off'
    if ($on) {
        try { $names = @([IO.File]::ReadAllLines($webList) | Where-Object { $_ }); $want = [string][IO.File]::GetLastWriteTimeUtc($webList).Ticks } catch {}
        if (-not $names.Count) { return }
    }
    if ($want -eq $script:webSet) { return }
    $script:webWant = $want
    try {
        $script:webPs = [powershell]::Create()
        [void]$script:webPs.AddScript(${function:Set-WebRules}.ToString()).AddArgument($names).AddArgument($webDns).AddArgument($webNote).AddArgument($webBusy)
        $script:webAr = $script:webPs.BeginInvoke()
    } catch {
        Write-Log "sites: name rules: $(Get-ErrText $_)"
        if ($script:webPs) { $script:webPs.Dispose() }
        $script:webPs = $null; $script:webAr = $null; $script:webRetry = (Get-Date).AddSeconds(60)
    }
}
function Complete-WebState {
    if (-not $script:webPs -or -not $script:webAr.IsCompleted) { return }
    try {
        $r = @($script:webPs.EndInvoke($script:webAr))
        $script:webSet = $script:webWant
        if ($r -contains $true) {
            if ($script:webSet -eq 'off') { Write-Log "sites: name rules of Windows removed ($(if ($script:webTun) { 'another VPN with its own adapter is on' } else { 'the client is silent' })): outside the browsers the listed sites go like the whole computer" }
            else { Write-Log 'sites: name rules of Windows are set, the listed sites go through the exit in every program' }
        }
    } catch { $script:webSet = ''; $script:webRetry = (Get-Date).AddSeconds(60); Write-Log "sites: name rules failed: $(Get-ErrText $_)" }
    $script:webPs.Dispose(); $script:webPs = $null; $script:webAr = $null
}
function Update-Web {
    Complete-WebState
    if (-not [IO.File]::Exists($webCfg) -or (Test-WebBusy)) {
        if ($script:webUdp) { $script:webUdp.Close(); $script:webUdp = $null }
        $script:webDown = 0; $script:webBad = 0; $script:webSet = ''; return
    }
    $now = Get-Date
    if ($script:webUdp) {
        $ok = $false
        try { $ok = $script:webUdp.Available -ge 12 } catch {}
        if (-not $ok -and ($now - $script:webAt).TotalSeconds -lt 2) { return }
        $script:webUdp.Close(); $script:webUdp = $null
        if ($ok) {
            $script:webDown = 0; $script:webBad = 0
            if (($now - $script:webNext).TotalSeconds -gt 300) { $script:webTries = 0 }
            Set-WebState $true
            return
        }
        $script:webDown++
        if ($script:webDown -lt 2) { return }
        $script:webDown = 0
        $tunnel = Test-Tunnel
        $script:webTun = $tunnel
        if ($tunnel -or $script:webBad) { Set-WebState $false }
        if ($now -lt $script:webNext -or ($tunnel -and @(Get-Process vpnsoft-sites -ErrorAction SilentlyContinue).Count)) { return }
        $script:webBad++
        $script:webTries++
        $script:webNext = $now.AddSeconds([Math]::Min(20 * $script:webTries, 120))
        try {
            Stop-ScheduledTask -TaskName $webTask -ErrorAction SilentlyContinue
            Get-Process vpnsoft-sites -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
            Start-Sleep -Milliseconds 300
            Start-ScheduledTask -TaskName $webTask -ErrorAction Stop
            Write-Log "sites client did not answer - started again (try $($script:webTries))"
        } catch { Write-Log "sites client did not start: $(Get-ErrText $_)" }
        return
    }
    if (($now - $script:webAt).TotalSeconds -lt 5) { return }
    $script:webAt = $now
    try {
        $script:webUdp = New-Object Net.Sockets.UdpClient
        $script:webUdp.Connect($webDns, 53)
        [void]$script:webUdp.Send($webAsk, $webAsk.Length)
    } catch { if (-not $script:webUdp) { $script:webDown = 0 } }
}
function Update-ServerRoute {
    if (((Get-Date) - $script:routeAt).TotalSeconds -lt 10) { return }
    $script:routeAt = Get-Date
    try {
        $gw = Get-PhysicalGateway
        Update-Direct $gw
        $ips = Get-ClientServers
        $key = if ($gw) { "$($gw.InterfaceIndex)|$($gw.NextHop)|$($ips -join ',')" } else { "none|$($ips -join ',')" }
        if ($key -eq $script:routeKey) {   # same network: only check that nobody removed the routes
            $lost = @($script:myRoutes | Where-Object { -not (Get-NetRoute -DestinationPrefix $_.p -InterfaceIndex $_.i -ErrorAction SilentlyContinue) })
            if (-not $lost.Count) { return }
            Write-Log 'client server route: was removed - adding again'
        }
        foreach ($r in $script:myRoutes) {
            Remove-NetRoute -DestinationPrefix $r.p -InterfaceIndex $r.i -NextHop $r.n -Confirm:$false -ErrorAction SilentlyContinue
        }
        $script:myRoutes = @()
        if ($gw -and $ips.Count) {
            foreach ($ip in $ips) {
                $pfx = "$ip/32"
                Get-NetRoute -DestinationPrefix $pfx -AddressFamily IPv4 -ErrorAction SilentlyContinue |
                    Where-Object { $_.InterfaceIndex -ne $gw.InterfaceIndex -or $_.NextHop -ne $gw.NextHop } |
                    Remove-NetRoute -Confirm:$false -ErrorAction SilentlyContinue
                if (-not (Get-NetRoute -DestinationPrefix $pfx -InterfaceIndex $gw.InterfaceIndex -ErrorAction SilentlyContinue)) {
                    New-NetRoute -DestinationPrefix $pfx -InterfaceIndex $gw.InterfaceIndex -NextHop $gw.NextHop -RouteMetric 1 -PolicyStore ActiveStore -ErrorAction Stop | Out-Null
                }
                $script:myRoutes += [pscustomobject]@{ p = $pfx; i = $gw.InterfaceIndex; n = $gw.NextHop }
            }
            Write-Log "client server route: $($ips -join ', ') via $($gw.NextHop) ($($gw.InterfaceAlias)) - past Happ"
        } else { Write-Log 'client server route: no physical gateway or no server address - nothing to route' }
        $script:routeKey = $key
    } catch { Write-Log "client server route failed: $(Get-ErrText $_)" }
}

# ---- Windows block (WFP)
# Running processes with exe path and start time. Reading the path is the slow part, so it is read once per process
# (id + start time; a reused id has another start time).
$script:procSeen = @{}
function Get-Procs {
    $now = @{}
    foreach ($pr in @(Get-Process -ErrorAction SilentlyContinue)) {
        $t = $pr.StartTime
        $key = if ($t) { "$($pr.Id)|$($t.Ticks)" } else { '' }
        $x = if ($key) { $script:procSeen[$key] } else { $null }
        if (-not $x) { $x = [pscustomobject]@{ Name = $pr.Name; Path = $pr.Path; StartTime = $t } }
        if ($key -and $x.Path) { $now[$key] = $x }
        $x
    }
    $script:procSeen = $now
}
$script:wfpOn = $false
$script:wfpRetry = [datetime]::MinValue
$script:wfpD = [IntPtr]::Zero      # dynamic session: the permit (dies with this process)
$script:wfpP = [IntPtr]::Zero      # normal session: persistent blocks
$script:permitOn = $false
$script:blocked = @{}
$script:namesSeen = ''
# blocks whose file did not exist when they were added (id built by hand) or that came from an earlier run: once the file
# is on disk, they are added again with the id Windows gives for the real file
$script:recheck = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
function Open-Wfp {
    $script:wfpRetry = (Get-Date).AddSeconds(30)
    try {
        if (-not ('VkWfp' -as [type])) { Add-Type -TypeDefinition $wfpCs }
        [VkWfp]::Close($script:wfpD); [VkWfp]::Close($script:wfpP)
        $script:wfpD = [IntPtr]::Zero; $script:wfpP = [IntPtr]::Zero
        $script:permitOn = $false
        $script:wfpP = [VkWfp]::Open($false)
        Initialize-Wfp $script:wfpP
        $script:wfpD = [VkWfp]::Open($true)
        $script:blocked = Get-WfpBlocks $script:wfpP
        $script:recheck.Clear()
        foreach ($p in @($script:blocked.Keys)) { [void]$script:recheck.Add($p) }
        $script:namesSeen = ''
        $script:wfpOn = $true
        $miss = @($script:blocked.Keys | Where-Object { -not (Test-Path -LiteralPath $_) }).Count
        Write-Log "Windows block ready: $($script:blocked.Count) program files blocked ($miss of them not on disk yet - blocked in advance)"
    } catch {
        $script:wfpOn = $false
        Write-Log "Windows block unavailable: $(Get-ErrText $_)"
    }
}
function Set-Permit([bool]$on, [string]$why) {
    if (-not $script:wfpOn -or $on -eq $script:permitOn) { return }
    try {
        foreach ($l in (Get-WfpLayers)) {
            $k = [VkWfp]::KeyFor('permit', '', $l)
            [void][VkWfp]::DeleteFilter($script:wfpD, $k)
            if ($on) { [void][VkWfp]::AddFilter($script:wfpD, $k, 'VPN Soft permit (guard)', $l, $wfpSub, $wfpProv, $false, $false, 10, '') }
        }
        $script:permitOn = $on
        if ($on) { Write-Log 'Windows block: programs may go out (ProxiFyre routes them)' } else { Write-Log "Windows block: programs blocked ($why)" }
    } catch {
        Write-Log "Windows block: permit change failed: $(Get-ErrText $_)"
        $script:wfpOn = $false      # reopened by Test-Wfp; a closed dynamic session = no permit = blocked
        [VkWfp]::Close($script:wfpD); $script:wfpD = [IntPtr]::Zero; $script:permitOn = $false
    }
}
function Test-Wfp {      # every 2 s: reopen after a failure, notice a permit lost with the BFE service
    if (-not $script:wfpOn) { if ((Get-Date) -ge $script:wfpRetry) { Open-Wfp }; return }
    if (-not $script:permitOn) { return }
    try { $gone = [VkWfp]::FilterFlags($script:wfpD, [VkWfp]::KeyFor('permit', '', [VkWfp]::LayerConnectV4)) -lt 0 } catch { $gone = $true }
    if ($gone) { Write-Log 'Windows block: the permit vanished (BFE restarted?) - reopening'; Open-Wfp }
}
function Add-Block([string]$p) {     # block one exe file (also one that is not on disk yet); $true if done
    try {
        $script:blocked[$p] = @(Add-WfpBlock $script:wfpP $p $script:fallback)      # fallback = names of the rule read last
        if (Test-Path -LiteralPath $p) { [void]$script:recheck.Remove($p) } else { [void]$script:recheck.Add($p) }
        return $true
    } catch {
        if (-not $script:blocked.ContainsKey($p)) { $script:blocked[$p] = @() }      # no retry every 2 s
        [void]$script:recheck.Remove($p)
        Write-Log "Windows block for $p failed: $(Get-ErrText $_)"
        return $false
    }
}
function Update-Blocks($names, $procs) {     # block every exe of the listed programs the guard has seen running
    if (-not $script:wfpOn) { return }
    $key = (@($names) | Sort-Object) -join '|'
    if ($key -ne $script:namesSeen) {      # the list changed: remove blocks of programs that are no longer in it
        $script:namesSeen = $key
        foreach ($p in @($script:blocked.Keys)) {
            if (Test-Match $p $names) { continue }
            try {
                foreach ($k in @($script:blocked[$p])) { [void][VkWfp]::DeleteFilter($script:wfpP, [guid]$k) }
                $script:blocked.Remove($p)
                [void]$script:recheck.Remove($p)
                Write-Log "Windows block removed (not in the list any more): $p"
            } catch { Write-Log "Windows block: cannot remove $p : $(Get-ErrText $_)" }
        }
        foreach ($p in @($script:blocked.Keys)) { [void]$script:recheck.Add($p) }      # the rule changed: weigh every block again
    }
    if ($null -eq $procs) { $procs = @(Get-Procs) }
    foreach ($pr in $procs) {
        $p = $pr.Path
        if (-not $p -or $script:blocked.ContainsKey($p) -or ($never -contains $pr.Name) -or -not (Test-Match $p $names)) { continue }
        if (Add-Block $p) { Write-Log "Windows block added: $p$(if ($script:fallback -and -not (Test-Routed $p $script:fallback)) { ' (not in the ProxiFyre rule: no internet for it, reinstall VPN Soft from the menu)' })" }
    }
    # blocked in advance (or in an earlier run) and now on disk: block again with the id of the real file
    $n = 0
    foreach ($p in @($script:recheck)) { if ((Test-Path -LiteralPath $p) -and (Add-Block $p)) { $n++ } }
    if ($n) { Write-Log "Windows block renewed for $n program files that are on disk now" }
}

# ---- exe files of the listed programs on disk and where they install to: blocked in advance (background search)
# A program that was just installed has its block before its first start - not only when the guard sees it running.
$script:scanPs = $null
$script:scanAr = $null
$script:scanAt = [datetime]::MinValue
$script:scanKey = $null
# Every 10 minutes and at once when the list changes (the search reads up to 100000 folders).
function Update-Prefetch($names) {
    if ($script:scanPs) {
        if (-not $script:scanAr.IsCompleted) { return }
        $found = @()
        try { $found = @($script:scanPs.EndInvoke($script:scanAr)) } catch { Write-Log "program file search failed: $(Get-ErrText $_)" }
        $script:scanPs.Dispose(); $script:scanPs = $null; $script:scanAr = $null
        if (-not $script:wfpOn) { $script:scanAt = [datetime]::MinValue; return }
        $new = 0; $miss = 0
        foreach ($f in $found) {
            $p = [string]$f
            if (-not $p -or $script:blocked.ContainsKey($p) -or -not (Test-Blockable $p $names)) { continue }
            if (Add-Block $p) { $new++; if (-not (Test-Path -LiteralPath $p)) { $miss++ } }
        }
        if ($new) { Write-Log "Windows block added in advance: $new program files ($miss of them not installed yet)" }
        return
    }
    $key = (@($names) | Sort-Object) -join '|'
    if (-not $script:wfpOn -or ($key -eq $script:scanKey -and ((Get-Date) - $script:scanAt).TotalSeconds -lt 600)) { return }
    $script:scanKey = $key
    $script:scanAt = Get-Date
    try {
        $script:scanPs = [powershell]::Create()
        $scan = Get-ScanArgs $names
        [void]$script:scanPs.AddScript(${function:Find-ProgramExe}.ToString()).AddArgument($scan[0]).AddArgument($scan[1])
        $script:scanAr = $script:scanPs.BeginInvoke()
    } catch {
        Write-Log "program file search did not start: $(Get-ErrText $_)"
        if ($script:scanPs) { $script:scanPs.Dispose() }
        $script:scanPs = $null; $script:scanAr = $null
    }
}

# ---- the menu switches one program: ProxiFyre reads its list only when it starts, so it restarts, but the other programs stay open.
# The menu leaves guard.keep. The guard holds what the listed programs started (node, git: a block of the exe that lives as long as
# the guard), takes the permit away and answers with guard.held - the menu waits for that. When ProxiFyre routes again and the menu has removed the file,
# the guard drops their old connections (the new ProxiFyre does not know them and would let them past the exit) and gives the permit back.
$keep = Join-Path (Split-Path $log -Parent) 'guard.keep'
$heldFile = Join-Path (Split-Path $log -Parent) 'guard.held'      # the answer for the menu: everything is held
$script:keepOn = $false
$script:keepAt = [datetime]::MinValue
$script:held = @{}
$script:safeAt = $null      # programs started since then were routed or blocked all the time
function Test-Keep {
    if (-not $script:safeAt -or -not $script:wfpOn) { return $false }
    $age = ([datetime]::UtcNow - [IO.File]::GetLastWriteTimeUtc($keep)).TotalSeconds
    return ($age -gt -5 -and $age -lt 120)
}
function Set-Hold {      # block every exe that the listed programs started and that has no block of its own
    $names = Get-Names
    $all = @(Get-CimInstance Win32_Process -ErrorAction SilentlyContinue)
    $ids = Find-Matched $all $names $null $null
    foreach ($p in $all) {
        $path = [string]$p.ExecutablePath
        if (-not $ids.Contains([int]$p.ProcessId) -or -not $path -or $script:held.ContainsKey($path) -or (Test-Match $path $names)) { continue }
        if ($never -contains [IO.Path]::GetFileNameWithoutExtension($path)) { continue }
        try {
            foreach ($l in (Get-WfpLayers)) {
                $k = [VkWfp]::KeyFor('hold', $path, $l)
                [void][VkWfp]::DeleteFilter($script:wfpD, $k)
                [void][VkWfp]::AddFilter($script:wfpD, $k, "VPN Soft hold (guard)|$path", $l, $wfpSub, $wfpProv, $false, $true, 15, $path)
            }
            $script:held[$path] = 1
        } catch {
            Write-Log "cannot hold $path, closed: $(Get-ErrText $_)"
            Stop-Process -Id ([int]$p.ProcessId) -Force -ErrorAction SilentlyContinue
        }
    }
}
function Clear-Hold {
    foreach ($path in @($script:held.Keys)) {
        foreach ($l in (Get-WfpLayers)) { try { [void][VkWfp]::DeleteFilter($script:wfpD, [VkWfp]::KeyFor('hold', $path, $l)) } catch {} }
    }
    $script:held = @{}
    $script:keepOn = $false
    try { [IO.File]::Delete($heldFile) } catch {}
}
function Start-Keep {
    if (-not $script:keepOn) { $script:keepOn = $true; $script:keepAt = Get-Date; Write-Log 'the menu switches a program: the other programs stay open, without internet for a few seconds' }
    Set-Hold
    Set-Permit $false 'the list is being changed'
    if (-not $script:permitOn) { try { [IO.File]::WriteAllText($heldFile, "$PID") } catch {} }
}
function Stop-Keep {      # ProxiFyre routes the new list
    $n = 0
    try {
        $ids = Find-Matched @(Get-CimInstance Win32_Process -ErrorAction Stop) (Get-Names) $null $null
        $n = [VkWfp]::DropTcp([int[]]@($ids))
    } catch { Write-Log "old connections: $(Get-ErrText $_)"; Stop-All $readyAt 'old connections cannot be dropped' }
    $h = $script:held.Count
    Clear-Hold
    if ($n -lt 0) { Write-Log "$(-$n) old connections were not dropped by Windows, their servers will close them" }
    Write-Log "the list is changed: programs stayed open, old connections dropped: $([Math]::Max($n, 0)), programs held for that time: $h"
}
function Stop-Unrouted([string]$why) {      # ProxiFyre does not route now: close the programs or, while the menu switches one, hold them
    if ($script:keepOn -and ((Get-Date) - $script:keepAt).TotalSeconds -lt 120) { Set-Hold; return }
    Stop-All $null $why
    if ($script:keepOn) { Clear-Hold }
    $script:safeAt = $null
}

Write-Log 'guard started'
Open-Wfp
$pfProc = $null
$svcPid = 0
$svcStart = $null
$readyAt = $null
$warned = $false
$wantStart = $false
$restartAt = [datetime]::MinValue
$tick = 0
while ($true) {
    $tick++
    Write-Beat
    Read-PfLog
    if ($tick % 4 -eq 0) { Test-NetChange }
    Update-ServerRoute
    Update-Web
    if ($tick % 4 -eq 1) { Update-Prefetch (Get-Names) }     # also while ProxiFyre is down
    $s = Get-Service $svcName -ErrorAction SilentlyContinue
    if (-not $s -or $s.Status -ne 'Running') {
        $svcPid = 0; $svcStart = $null; $readyAt = $null; $pfProc = $null
        Set-Permit $false 'ProxiFyre not running'
        Stop-Unrouted 'ProxiFyre not running'
        if ($wantStart -and $s -and $s.Status -eq 'Stopped') {
            $wantStart = $false
            & sc.exe start $svcName | Out-Null
            Write-Log 'ProxiFyre started again'
        } else { Start-Again $s }
        Start-Sleep -Milliseconds 500
        continue
    }
    if (-not $svcPid -or -not (Get-Process -Id $svcPid -ErrorAction SilentlyContinue)) {
        $svcPid = [int](Get-CimInstance Win32_Service -Filter "Name='$svcName'" -ErrorAction SilentlyContinue).ProcessId
        $sp = if ($svcPid) { Get-Process -Id $svcPid -ErrorAction SilentlyContinue } else { $null }
        $svcStart = if ($sp -and $sp.StartTime) { $sp.StartTime } else { Get-Date }
        $pfProc = $sp
        $readyAt = $null
        Set-Permit $false 'new ProxiFyre process, its router has not started yet'
        $warned = $false
    }
    if (-not $readyAt) {
        $since = $svcStart.AddSeconds(-2)
        if ($script:lastUp -and $script:lastUp -ge $since) { $readyAt = $script:lastUp }
        elseif (-not ($script:lastRun -and $script:lastRun -ge $since) -and ((Get-Date) - $svcStart).TotalSeconds -gt 20) {
            $readyAt = $svcStart.AddSeconds(5)
            Write-Log 'no ProxiFyre log lines for this start (log rotated?) - assuming the router started 5 s after the service'
        } else {
            Set-Permit $false 'ProxiFyre router not started yet'
            Stop-Unrouted 'ProxiFyre router not started yet'
            if (-not $warned -and ((Get-Date) - $svcStart).TotalSeconds -gt 30) {
                $warned = $true
                Write-Log 'ProxiFyre router did not start in 30 s - programs have no internet'
            }
            Start-Sleep -Milliseconds 500
            continue
        }
        if (-not $script:keepOn) { Stop-All $readyAt 'started before ProxiFyre'; $script:safeAt = $readyAt }
        $script:downAt = $null
    }
    if ($script:upTries -and ((Get-Date) - $readyAt).TotalSeconds -gt 300) { $script:upTries = 0 }     # 5 minutes of work: start over
    if ($script:lastNoKids -and $script:lastNoKids -ge $readyAt.AddSeconds(-1)) {
        Set-Permit $false 'ProxiFyre stopped tracking child processes'
        Stop-All $null 'ProxiFyre stopped tracking child processes'
        Clear-Hold
        $script:safeAt = $null
        if (((Get-Date) - $restartAt).TotalSeconds -ge 60) {
            Write-Log 'restarting ProxiFyre (child-process tracking stopped)'
            $restartAt = Get-Date
            $wantStart = $true
            $script:lastNoKids = $null
            & sc.exe stop $svcName | Out-Null
        }
        Start-Sleep -Milliseconds 500
        continue
    }
    $changing = Test-Keep
    if ($changing) { Start-Keep }
    else {
        if ($script:keepOn) { Stop-Keep }
        if ([IO.File]::Exists($off)) { Set-Permit $false 'switched off in the menu' } else { Set-Permit $true '' }
    }
    if ($tick % 4 -eq 0 -and -not $changing) {
        $names = Get-Names
        $procs = @(Get-Procs)
        $early = @($procs | Where-Object {
            $_.Path -and $_.StartTime -and $_.StartTime -lt $script:safeAt -and (Test-Match $_.Path $names) })
        if ($early.Count) { Stop-All $script:safeAt 'started before ProxiFyre' }
        Test-Wfp
        Update-Blocks $names $procs
    }
    Test-Exit
    # wait on the ProxiFyre process itself: if it dies, the permit goes at once, not after the next 0.5 s check
    $died = $false
    if ($pfProc) { try { $died = $pfProc.WaitForExit(500) } catch { $pfProc = $null; Start-Sleep -Milliseconds 500 } }
    else { Start-Sleep -Milliseconds 500 }
    if ($died) { Set-Permit $false 'ProxiFyre process exited'; Stop-Unrouted 'ProxiFyre process exited'; $svcPid = 0; $pfProc = $null }
}
'@
function Get-GuardText {   # текст guard.ps1 этой версии: его пишет установка и с ним меню сравнивает установленного Стража
    "# build $Num`n" + $MatchCode + "`n`$wfpCs = @'`n" + $WfpCode + "`n'@`n" + $GuardCode.Replace('__CFG__', (Get-PfConfigPath)).Replace('__EXITIP__', $ExitIp).Replace('__SGTASK__', $SgcTask).Replace('__SGCFG__', "$SgcData\config.json").Replace('__PORT__', "$Port").Replace('__DIRECTCFG__', $DirectCfg).Replace('__DIRECTTASK__', $DirectTask).Replace('__DIRECTPORT__', "$DirectPort").Replace('__WEBCFG__', $WebCfg).Replace('__WEBTASK__', $WebTask).Replace('__WEBDNS__', $WebDns).Replace('__WEBNOTE__', $WebNote).Replace('__WEBLIST__', $WebList).Replace('__WEBBUSY__', $WebBusy)
}
function Install-Guard {
    if (Get-ScheduledTask -TaskName $GuardTask -ErrorAction SilentlyContinue) {
        Stop-ScheduledTask -TaskName $GuardTask -ErrorAction SilentlyContinue
        Unregister-ScheduledTask -TaskName $GuardTask -Confirm:$false
    }
    New-Item -ItemType Directory -Force -Path $GuardDir | Out-Null
    $code = Get-GuardText
    Set-Content -Path "$GuardDir\guard.ps1" -Value $code -Encoding ASCII
    & icacls.exe $GuardDir /inheritance:r /grant:r '*S-1-5-18:(OI)(CI)F' '*S-1-5-32-544:(OI)(CI)F' '*S-1-5-32-545:(OI)(CI)RX' | Out-Null
    $act = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument "-NoProfile -NonInteractive -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$GuardDir\guard.ps1`""
    $prn = New-ScheduledTaskPrincipal -UserId 'NT AUTHORITY\SYSTEM' -LogonType ServiceAccount -RunLevel Highest
    $set = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable `
        -ExecutionTimeLimit ([TimeSpan]::Zero) -RestartCount 999 -RestartInterval (New-TimeSpan -Minutes 1) -MultipleInstances IgnoreNew
    Register-ScheduledTask -TaskName $GuardTask -Action $act -Trigger (New-ScheduledTaskTrigger -AtStartup) -Principal $prn -Settings $set `
        -Description 'Closes the apps from the ProxiFyre rule while ProxiFyre is not routing them; holds the Windows (WFP) permit for them; disables the client on a wrong exit IP' -Force | Out-Null
    Start-ScheduledTask -TaskName $GuardTask
    Start-Sleep -Seconds 2
    if ((Get-ScheduledTask -TaskName $GuardTask).State -eq 'Running') { Ok 'Страж работает' } else { Bad 'Страж не запустился' }
}

# ---------------------------------------------------------------- значок у часов
$TrayCode = @'
param([int]$TestSeconds = 0, [string]$TestOut = '')
# VPN Soft tray indicator: ProxiFyre service + client (127.0.0.1:10818) + exit IP check every 10 s.
$exitNames = @{ '__EXITIP__' = '__EXITNAME__' }
$script:exitName = '__EXITNAME__'
$offFile = 'C:\ProgramData\ChatGPT-Guard\off.txt'
try {   # свой сервер выхода
    $e = Get-Content 'C:\ProgramData\ChatGPT-Guard\exit.json' -Raw -Encoding UTF8 -ErrorAction Stop | ConvertFrom-Json
    if ($e.ip) { $exitNames = @{ "$($e.ip)" = "$($e.name)" }; $script:exitName = "$($e.name)" }
} catch {}
$port = 10818
$created = $false
$mutex = New-Object System.Threading.Mutex($true, 'Local\VPNSoftTray', [ref]$created)
if (-not $created) { exit }
Add-Type -AssemblyName System.Windows.Forms, System.Drawing

function New-DotIcon([System.Drawing.Color]$c) {
    $bmp = New-Object System.Drawing.Bitmap 32, 32
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $g.Clear([System.Drawing.Color]::Transparent)
    $g.FillEllipse((New-Object System.Drawing.SolidBrush $c), 2, 2, 28, 28)
    $g.DrawEllipse((New-Object System.Drawing.Pen ([System.Drawing.Color]::White), 2), 2, 2, 28, 28)
    $g.Dispose()
    [System.Drawing.Icon]::FromHandle($bmp.GetHicon())
}
$icons = @{
    blue   = New-DotIcon ([System.Drawing.Color]::FromArgb(20, 145, 245))
    yellow = New-DotIcon ([System.Drawing.Color]::FromArgb(235, 180, 20))
    red    = New-DotIcon ([System.Drawing.Color]::FromArgb(220, 40, 40))
    gray   = New-DotIcon ([System.Drawing.Color]::FromArgb(140, 140, 140))
}

$ni = New-Object System.Windows.Forms.NotifyIcon
$menu = New-Object System.Windows.Forms.ContextMenuStrip
$miState = $menu.Items.Add('...'); $miState.Enabled = $false
$miPf    = $menu.Items.Add('...'); $miPf.Enabled = $false
$miSg    = $menu.Items.Add('...'); $miSg.Enabled = $false
$miIp    = $menu.Items.Add('...'); $miIp.Enabled = $false
$miProtection = $menu.Items.Add('Защита приложений и маршруты не проверялись'); $miProtection.Enabled = $false
[void]$menu.Items.Add('-')
$miCheck = $menu.Items.Add('Проверить сейчас')
$miLog   = $menu.Items.Add('Журнал Стража')
$miQuit  = $menu.Items.Add('Скрыть значок (до следующего входа в Windows)')
$ni.ContextMenuStrip = $menu
$ni.Icon = $icons.yellow
$ni.Text = 'VPN Soft: проверяю...'
$ni.Visible = $true

$script:state = ''
$script:ipProc = $null
$script:ipAt = [datetime]::MinValue
$script:ipOk = $null
$script:ipText = 'ещё не проверялся'
$script:fails = 0
$script:started = Get-Date
$script:verifiedAt = [datetime]::MinValue
$script:wrongExit = $false
$script:ownerId = 0

function Resolve-TrayState($pfOk,$sgOk,$wrong,$ok,$age,$off) {
    if ($off) { return @('gray','Выключено. Программы из списка без интернета') }
    if (!$pfOk) { return @('red','ProxiFyre не работает') }
    if (!$sgOk) { return @('red','Клиент не слушает порт или порт занят') }
    if ($wrong) { return @('red','У клиента неожиданный IP выхода') }
    if ($ok -eq $true -and $age -ge 0 -and $age -lt 35) {
        return @('blue','IP клиента верен. Защита приложений не проверена')
    }
    if ($null -eq $ok) { return @('yellow','Проверяю выход клиента') }
    return @('yellow','Нет свежего подтверждения IP клиента')
}

function Start-IpCheck {
    if ($script:ipProc) { return }
    $target = if ($script:retryIp) { 'https://checkip.amazonaws.com/' } else { 'https://api.ipify.org' }
    $psi = New-Object System.Diagnostics.ProcessStartInfo "$env:SystemRoot\System32\curl.exe", "-q -4 -fs --max-filesize 128 --noproxy localhost --max-time 23 --socks5-hostname 127.0.0.1:$port $target"
    $psi.UseShellExecute = $false
    $psi.RedirectStandardOutput = $true
    $psi.CreateNoWindow = $true
    $script:probeOwner = $script:ownerId
    try { $script:ipProc = [System.Diagnostics.Process]::Start($psi) }
    catch { $script:ipProc = $null; $script:ipOk = $false; $script:ipText = 'не удалось запустить проверку' }
    $script:ipAt = Get-Date
}

function Update-State {
    $listener = @(Get-NetTCPConnection -State Listen -LocalPort $port -ErrorAction SilentlyContinue |
        Where-Object { $_.LocalAddress -in '127.0.0.1','0.0.0.0' })
    $owner = 0
    if ($listener.Count -eq 1 -and (Get-Process -Id $listener[0].OwningProcess -ErrorAction SilentlyContinue).ProcessName -eq 'sg-client') {
        $owner = $listener[0].OwningProcess
    }
    if ($owner -ne $script:ownerId) {
        $script:ownerId = $owner; $script:ipOk = $null; $script:wrongExit = $false
        $script:ipAt = [datetime]::MinValue; $script:ipText = 'ожидание новой проверки'
        $script:probeOwner = -1
    }
    if ($script:ipProc -and $script:ipProc.HasExited) {
        $out = $script:ipProc.StandardOutput.ReadToEnd().Trim()
        $rc = $script:ipProc.ExitCode; if ($rc -ne 0) { $out = "" }
        $script:ipProc.Dispose(); $script:ipProc = $null
        if ($script:probeOwner -ne $owner) { $out = ''; $rc = -1 }
        $valid = $out -match '^\d{1,3}(\.\d{1,3}){3}$' -and ($out -as [ipaddress]) -and ([ipaddress]$out).ToString() -eq $out
        $script:retryIp = !$valid -and !$script:retryIp
        if ($valid) { $script:wrongExit = !$exitNames.ContainsKey($out) }
        if ($valid -and $exitNames.ContainsKey($out)) { $script:verifiedAt = Get-Date; $script:fails = 0; $script:ipOk = $true; $script:exitName = $exitNames[$out] }
        else { $script:fails++; $script:ipOk = $false }
        $script:ipText = if ($script:ipOk) { "$($exitNames[$out]), IP подтверждён ($(Get-Date -Format HH:mm:ss))" }
                         elseif ($rc -eq 28) { 'таймаут проверки' } elseif ($rc -ne 0) { "ошибка curl $rc" }
                         elseif ($valid) { 'неожиданный IP' } else { 'пустой или некорректный ответ' }
    }
    $pf = Get-Service ProxiFyreService -ErrorAction SilentlyContinue
    $pfOk = [bool]($pf -and $pf.Status -eq 'Running')
    $sgOk = $owner -gt 0
    $every = if ($script:fails -gt 0) { 3 } else { 10 }     # связь есть - раз в 10 с; был сбой - перепроверка через 3 с
    if ($sgOk -and ((Get-Date) - $script:ipAt).TotalSeconds -ge $every) { Start-IpCheck }
    if (-not $sgOk) { $script:ipOk = $null; $script:fails = 0; $script:ipText = 'клиент не работает' }

    $st,$txt = Resolve-TrayState $pfOk $sgOk $script:wrongExit $script:ipOk ((Get-Date) - $script:verifiedAt).TotalSeconds (Test-Path -LiteralPath $offFile)

    $miState.Text = $txt
    $miPf.Text = 'ProxiFyre: ' + $(if ($pfOk) { 'работает' } elseif ($pf) { "$($pf.Status)" } else { 'не установлен' })
    $miSg.Text = 'Клиент: ' + $(if ($sgOk) { "работает (порт $port)" } else { 'не работает' })
    $miIp.Text = "Проба клиента, без приложений: $($script:ipText)"
    $tip = "VPN Soft: $txt"
    if ($tip.Length -gt 63) { $tip = $tip.Substring(0, 63) }
    $ni.Text = $tip
    if ($st -ne $script:lastWarning) {
        $first = -not $script:lastWarning
        $script:lastWarning = $st
        if ($TestOut) { Add-Content -Path "$TestOut.log" -Value "$(Get-Date -Format HH:mm:ss) $st" }
        $ni.Icon = $icons[$st]
        if (!$TestOut -and $PSScriptRoot) {
            # Only the last icon transition. No addresses or application data.
            try {
                "$PID|$st|$(Get-Date -Format s)" | Set-Content -LiteralPath (Join-Path $PSScriptRoot 'tray-state.txt') -Encoding ASCII -ErrorAction Stop
            } catch {}
        }
        if ($st -eq 'red' -or (!$first -and $st -eq 'yellow')) {
            $kind = [System.Windows.Forms.ToolTipIcon]::Warning
            $ni.ShowBalloonTip(5000, 'VPN Soft', $txt, $kind)
        }
    }
    if ($TestSeconds -gt 0 -and ((Get-Date) - $script:started).TotalSeconds -ge $TestSeconds) {
        if ($TestOut) { "$st | $txt | $($miPf.Text) | $($miSg.Text) | $($miIp.Text)" | Set-Content -Path $TestOut -Encoding UTF8 }
        $ni.Visible = $false
        [System.Windows.Forms.Application]::Exit()
    }
}

$miCheck.add_Click({ $script:ipAt = [datetime]::MinValue; Update-State; $ni.ShowBalloonTip(3000, 'VPN Soft', 'Проверяю сервер выхода...', [System.Windows.Forms.ToolTipIcon]::Info) })
$miLog.add_Click({ $l = 'C:\ProgramData\ChatGPT-Guard\guard.log'; if (Test-Path $l) { Start-Process notepad.exe $l } else { $ni.ShowBalloonTip(3000, 'VPN Soft', 'Журнала Стража нет (Страж не установлен?)', [System.Windows.Forms.ToolTipIcon]::Warning) } })
$miQuit.add_Click({ $ni.Visible = $false; [System.Windows.Forms.Application]::Exit() })
$ni.add_DoubleClick({ $ni.ShowBalloonTip(5000, 'VPN Soft', "$($miState.Text)`n$($miPf.Text)`n$($miSg.Text)`n$($miIp.Text)", [System.Windows.Forms.ToolTipIcon]::Info) })

$timer = New-Object System.Windows.Forms.Timer
$timer.Interval = 3000
# вернули прежнюю версию (её меню снова создало свой значок): этот значок убирает свой ярлык и закрывается
$oldTray = Join-Path (Split-Path $PSScriptRoot -Parent) '__OLDTRAY__\tray.ps1'
$timer.add_Tick({
    if (Test-Path -LiteralPath $oldTray) {
        Remove-Item -LiteralPath (Join-Path ([Environment]::GetFolderPath('Startup')) 'VPN Soft - значок.lnk') -Force -ErrorAction SilentlyContinue
        $ni.Visible = $false
        [System.Windows.Forms.Application]::Exit()
        return
    }
    Update-State
})
Update-State
$timer.Start()
[System.Windows.Forms.Application]::Run()
$timer.Stop()
$ni.Dispose()
$mutex.ReleaseMutex()
'@
function Get-TrayText {
    $TrayCode.Replace('__EXITIP__', $ExitIp).Replace('__EXITNAME__', $ExitName.Replace("'", "''")).Replace('__OLDTRAY__', (Split-Path $OldTrayDir -Leaf))
}
function Get-TrayProcess([string]$dir = $TrayDir) {
    $file = [regex]::Escape((Join-Path $dir 'tray.ps1'))
    $session = [Diagnostics.Process]::GetCurrentProcess().SessionId
    Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" -ErrorAction SilentlyContinue |
        Where-Object { $_.SessionId -eq $session -and $_.CommandLine -match ('\s-File\s+"?' + $file + '"?\s*$') }
}
function Stop-Tray {
    @(Get-TrayProcess) + @(Get-TrayProcess $OldTrayDir) | Where-Object { $_ } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
}
function Remove-OldTray {   # значок версии под прежним именем: ярлык и папка; журналы переезжают в новую папку
    Remove-Item -LiteralPath $OldTrayLnk -Force -ErrorAction SilentlyContinue
    if (-not (Test-Path -LiteralPath $OldTrayDir)) { return }
    if (Test-Path -LiteralPath $TrayDir) {
        Get-ChildItem -LiteralPath $OldTrayDir -Filter '*.log' -File | Where-Object { -not (Test-Path -LiteralPath (Join-Path $TrayDir $_.Name)) } |
            Move-Item -Destination $TrayDir -ErrorAction SilentlyContinue
    }
    Remove-Item -LiteralPath $OldTrayDir -Recurse -Force -ErrorAction SilentlyContinue
    if (Test-Path -LiteralPath (Join-Path $OldTrayDir 'tray.ps1')) { Bad "не удалилась папка прежнего значка: $OldTrayDir. Удалите её сами, иначе новый значок закроется." }
}
function Install-Tray {
    Stop-Tray
    New-Item -ItemType Directory -Force -Path $TrayDir | Out-Null
    Remove-OldTray
    $tray = Join-Path $TrayDir 'tray.ps1'
    $vbs  = Join-Path $TrayDir 'start-tray.vbs'
    Set-Content -Path $tray -Value (Get-TrayText) -Encoding UTF8
    Set-Content -Path $vbs -Value "CreateObject(""WScript.Shell"").Run ""powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File """"$tray"""""", 0, False" -Encoding Unicode
    $sh = New-Object -ComObject WScript.Shell
    $s = $sh.CreateShortcut($TrayLnk)
    $s.TargetPath = "$env:SystemRoot\System32\wscript.exe"
    $s.Arguments = "`"$vbs`""
    $s.WorkingDirectory = $TrayDir
    $s.Description = 'VPN Soft: значок состояния'
    $s.Save()
    Start-Process explorer.exe -ArgumentList "`"$vbs`""          # запуск без прав администратора
    Start-Sleep -Seconds 4
    if (!(Get-TrayProcess)) { Bad 'Не удалось подтвердить запуск значка. Проверьте автозагрузку.'; return }
    Ok 'значок у часов запущен (если не видно - стрелка ^ рядом с часами)'
}

# ---------------------------------------------------------------- проверка
function Get-AppRows($selected) {
    $groups = @($AppGroups | Where-Object { $g = $_; @($g | Where-Object { Test-AppHere $_ }).Count } | ForEach-Object { ,$_ })
    foreach ($custom in $selected) {
        if ($custom -notin $DefaultApps) { $groups += ,@($custom) }
    }
    foreach ($group in $groups) {
        $included = @($group | Where-Object { $_ -in $selected })
        [pscustomobject]@{
            Label = @($group | ForEach-Object { Get-Label $_ }) -join ' + '
            Members = $group
            Included = $included
            Active = $included.Count -eq $group.Count
        }
    }
}
function Show-ConfiguredApps($pf, $sg, $gd) {
    try { $selected = Get-SelectedApps }
    catch { Bad 'Не удалось прочитать список программ.'; return }
    if ($null -eq $selected) { Info 'Правило VPN Soft не найдено.'; return }
    $issues = @()
    if (!$pf -or $pf.Status -ne 'Running') { $issues += 'ProxiFyre' }
    if (!$sg) { $issues += 'клиент' }
    elseif (!$exitOk) { $issues += 'проверка выхода' }
    if (!$gd -or $gd.State -ne 'Running') { $issues += 'Страж' }
    $summary = if ($selected.Count) {
        @(Get-AppRows $selected | Where-Object { $_.Included.Count } | ForEach-Object { @($_.Included | ForEach-Object { Get-Label $_ }) -join ' + ' }) -join ', '
    } else { 'нет программ' }
    if ($issues.Count) { Write-Host "  Сбой ($($issues -join ', ')). В списке: $summary" -ForegroundColor Red }
    else { Write-Host "  В списке: $summary" -ForegroundColor Cyan }
}

# Одна строка состояния: что это, цвет, слово, пояснение. Зелёный - только то, что проверено сейчас.
function Get-StatusRow([string]$what, $s) {
    switch ($what) {
        'pf' {
            if ($s.Pf -eq 'Running') { return @('ProxiFyre', 'Green', 'РАБОТАЕТ', 'ведёт программы из списка в клиент') }
            if (!$s.Pf) { return @('ProxiFyre', 'Red', 'НЕ УСТАНОВЛЕН', '') }
            return @('ProxiFyre', 'Red', 'НЕ РАБОТАЕТ', "служба: $($s.Pf)")
        }
        'client' {
            if ($s.Client) { return @('Клиент', 'Green', 'РАБОТАЕТ', "порт $Port открыт") }
            if (!$s.ClientTask) { return @('Клиент', 'Red', 'НЕ УСТАНОВЛЕН', '') }
            if ($s.Off) { return @('Клиент', 'Gray', 'ВЫКЛЮЧЕН', 'выключено в меню') }
            if ($s.ClientTask -eq 'Disabled') { return @('Клиент', 'Red', 'ВЫКЛЮЧЕН', 'его выключил Страж: выход был не тот') }
            return @('Клиент', 'Red', 'НЕ РАБОТАЕТ', '')
        }
        'guard' {
            if ($s.Guard -eq 'Running') { return @('Страж', 'Green', 'РАБОТАЕТ', 'следит за ProxiFyre и выходом') }
            if (!$s.Guard) { return @('Страж', 'Red', 'НЕ УСТАНОВЛЕН', '') }
            return @('Страж', 'Red', 'НЕ РАБОТАЕТ', '')
        }
        'wfp' {
            if (!$s.WfpOk) { return @('Запрет Windows', 'Yellow', 'НЕ ПРОВЕРЕН', "$($s.WfpErr)") }
            if (!$s.WfpFiles) { return @('Запрет Windows', 'Red', 'НЕ СТОИТ', '') }
            if (!$s.WfpPermit -and $s.Off) { return @('Запрет Windows', 'Gray', 'ВЫХОД ЗАКРЫТ', 'выключено в меню') }
            if (!$s.WfpPermit) { return @('Запрет Windows', 'Red', 'ВЫХОД ЗАКРЫТ', "у программ из списка нет связи (файлов: $($s.WfpFiles))") }
            return @('Запрет Windows', 'Green', 'ВКЛЮЧЁН', "файлов под запретом: $($s.WfpFiles)")
        }
        'exit' {
            if ($s.Exit -eq 'OK') { return @('Выход', 'Green', 'ПОДТВЕРЖДЁН', "$ExitName, $ExitIp") }
            if ($s.Off) { return @('Выход', 'Gray', 'НЕТ', 'выключено в меню') }
            if ($s.Exit -eq 'Mismatch') { return @('Выход', 'Red', 'ЧУЖОЙ IP', '') }
            if (!$s.Client) { return @('Выход', 'Red', 'НЕТ', 'клиент не работает') }
            return @('Выход', 'Yellow', 'НЕ ПОДТВЕРЖДЁН', "$($s.ExitText)")
        }
        'tray' {
            if ($s.Tray) { return @('Значок у часов', 'Green', 'ЗАПУЩЕН', '') }
            return @('Значок у часов', 'Yellow', 'НЕ ЗАПУЩЕН', 'на защиту не влияет')
        }
        'direct' {
            if ($s.Direct -eq 'off') { return @('WorkDesk', 'Gray', 'КАК ВСЕ', 'прямой выход выключен') }
            if ($s.Direct -ne 'on') { return @('WorkDesk', 'Yellow', 'КАК ВСЕ', 'прямой выход ещё не поставлен') }
            if (!$s.DirectClient) { return @('WorkDesk', 'Red', 'НЕТ СВЯЗИ', 'не работает клиент прямого выхода') }
            return @('WorkDesk', 'Green', 'НАПРЯМУЮ', 'мимо VPN')
        }
        'youtube' {
            if ($s.Youtube -eq 'foreign') { return @('YouTube', 'Yellow', 'КАК ВСЕ', 'в браузере стоит чужая настройка прокси, её не трогаю') }
            if ($s.Youtube -ne 'on') { return @('YouTube', 'Gray', 'КАК ВСЕ', 'выключен в «Программах и сайтах»') }
            if (!$s.Client) { return @('YouTube', 'Yellow', 'НЕ ОТКРОЕТСЯ', 'клиент не работает') }
            return @('YouTube', 'Green', 'ВКЛЮЧЁН', "сайты YouTube идут через $ExitName")
        }
        'sites' {
            $list = @($s.Sites.Apps | ForEach-Object { Get-Label $_ }) -join ', '
            if ($s.Sites.State -eq 'on') {
                if (!$s.Client) { return @('Сайты сервисов', 'Yellow', 'НЕ ОТКРОЮТСЯ', 'клиент не работает') }
                return @('Сайты сервисов', 'Green', 'ВКЛЮЧЕНЫ', "идут через ${ExitName}: $list")
            }
            if ($s.Sites.State -eq 'foreign') { return @('Сайты сервисов', 'Yellow', 'НЕ ВСЕ', 'в браузере стоит чужая настройка, её не трогаю') }
            if ($s.Sites.State -eq 'old') { return @('Сайты сервисов', 'Yellow', 'КАК ВСЕ', 'настройка браузера не записана или устарела') }
            return @('Сайты сервисов', 'Gray', 'НЕТ', 'в списке нет сервисов с сайтами')
        }
        'web' {
            if ($s.Web -eq 'browser') { return @('Сайты вне браузера', 'Gray', 'КАК ВСЕ', 'на компьютере есть правила имён от организации') }
            if ($s.Web -eq 'wait') { return @('Сайты вне браузера', 'Gray', 'КАК ВСЕ', "$(if (Test-Tunnel) { 'включён другой VPN на весь компьютер' } else { 'клиент сайтов не отвечает' }), Страж вернёт их на $ExitName сам") }
            if ($s.Web -ne 'on') { return @('Сайты вне браузера', 'Yellow', 'КАК ВСЕ', 'правила имён не записаны или устарели') }
            if (!$s.WebClient) { return @('Сайты вне браузера', 'Red', 'НЕТ СВЯЗИ', 'не работает клиент сайтов, Страж его перезапускает') }
            return @('Сайты вне браузера', 'Green', 'ВКЛЮЧЕНЫ', "в любой программе идут через $ExitName")
        }
        'version' {
            if ($s.Version -eq 'same') { return @('Версия', 'Green', 'ЭТА ЖЕ', "установлена $($s.VersionAt)") }
            return @('Версия', 'Yellow', 'ДРУГАЯ', "установлена $($s.VersionAt)")
        }
    }
}
function Get-StatusVerdict($s) {
    if (!$s.Pf -and !$s.Guard -and !$s.ClientTask) { return @('Red', 'НЕ УСТАНОВЛЕНА на этом компьютере.') }
    if ($s.Off) { return @('Gray', 'ВЫКЛЮЧЕНА. Программы и сайты из списка без интернета.') }
    $keys = @('pf', 'client', 'guard', 'wfp', 'exit') + $(if ($s.Direct -eq 'on') { 'direct' }) + $(if ($s.WebOn) { 'web' })
    $rows = foreach ($k in $keys | Where-Object { $_ }) { ,(Get-StatusRow $k $s) }
    $bad = @($rows | Where-Object { $_[1] -eq 'Red' } | ForEach-Object { $_[0] })
    if ($bad.Count) { return @('Red', "НЕ РАБОТАЕТ. Смотрите красное: $($bad -join ', ').") }
    $unsure = @($rows | Where-Object { $_[1] -eq 'Yellow' } | ForEach-Object { $_[0] })
    if ($unsure.Count) { return @('Yellow', "ЗАПУЩЕНА, но не подтверждено: $($unsure -join ', '). Подождите минуту.") }
    return @('Green', 'РАБОТАЕТ')
}
function Show-StatusRow([string]$what, $s) {
    $name, $color, $word, $note = Get-StatusRow $what $s
    Write-Host ('   {0,-19}' -f $name) -NoNewline
    Write-Host ('{0,-15}' -f $word) -NoNewline -ForegroundColor $color
    Write-Host " $note"
}
function Get-Facts {      # всё, что видно сразу; выход проверяется отдельно
    $task = { param($n) $t = Get-ScheduledTask -TaskName $n -ErrorAction SilentlyContinue; if ($t) { "$($t.State)" } else { '' } }
    $pf = Get-Service $PfSvc -ErrorAction SilentlyContinue
    $w = Get-WfpState
    return @{
        Pf = $(if ($pf) { "$($pf.Status)" } else { '' }); Client = (Test-ClientListener); ClientTask = (& $task $SgcTask); Guard = (& $task $GuardTask)
        WfpOk = $w.Ok; WfpErr = $w.Err; WfpFiles = $w.Files; WfpPermit = $w.Permit; Exit = 'Error'; ExitText = ''; Off = (Test-Off)
        Direct = $(try { Get-DirectState } catch { 'none' }); DirectClient = (Test-DirectListener)
        WebOn = (Test-Path -LiteralPath $WebCfg); WebClient = (Test-WebListener); Web = 'on'      # правила имён проверяет подробное состояние
    }
}
function Show-Status($sample=$null) {
    $s = Get-Facts
    $pf = Get-Service $PfSvc -ErrorAction SilentlyContinue
    $sg = $s.Client
    $s.Tray = [bool](@(Get-TrayProcess) + @(Get-TrayProcess $OldTrayDir) | Where-Object { $_ })
    $s.Youtube = $(try { Get-YtState } catch { 'off' }); $s.Sites = $(try { Get-SiteState } catch { @{ State = 'old'; Apps = @() } })
    $s.Web = Get-WebState
    foreach ($k in @('pf', 'client', 'guard', 'wfp') + $(if (Test-DirectHere) { 'direct' }) + @('sites', 'youtube') + $(if ($s.Web -ne 'off') { 'web' }) + 'tray') { if ($k) { Show-StatusRow $k $s } }
    $file = Get-Item -LiteralPath "$GuardDir\guard.ps1" -ErrorAction SilentlyContinue
    if ($file) {
        $s.VersionAt = $file.LastWriteTime.ToString('dd.MM.yyyy HH:mm')
        $flat = { param($t) ("$t" -replace '\s+', ' ').Trim() }
        try { $s.Version = if ((& $flat (Get-Content -LiteralPath $file.FullName -Raw -ErrorAction Stop)) -ceq (& $flat (Get-GuardText))) { 'same' } else { 'other' } } catch { $s.Version = 'other' }
        Show-StatusRow 'version' $s
    }
    if ($sg) {
        if (!$sample) { Write-Host '   Выход               проверяю, до минуты...' -NoNewline -ForegroundColor DarkGray; $sample = Get-ClientSample; Write-Host ("`r" + (' ' * 55) + "`r") -NoNewline }
        $s.Exit = $sample.State; $s.ExitText = $sample.Detail
    }
    Show-StatusRow 'exit' $s
    $exitOk = $s.Exit -eq 'OK'
    $color, $text = Get-StatusVerdict $s
    Write-Host ''
    Write-Host "   VPN SOFT: $text" -ForegroundColor $color
    if (!$s.Off) { Show-ConfiguredApps $pf $sg @{ State = $s.Guard } }
}
function Invoke-Check {
    Title 'Состояние и проверка'
    if (Test-Off) { Show-Status; Info 'Проверка связи пропущена: VPN Soft выключен.'; return }
    $pf = Get-Service $PfSvc -ErrorAction SilentlyContinue
    if (-not $pf) { Bad 'ProxiFyre не установлен' }
    elseif ($pf.Status -ne 'Running') { Bad "ProxiFyre: $($pf.Status)"; [void](Test-RootAcl) }
    else { Ok 'ProxiFyre работает' }
    $xName = $ExitName
    $xIp = $ExitIp
    if (Test-SgClientDisabled) { Bad "клиент выключен Стражем: выход шёл не через $ExitName (Журнал Стража). У программ из списка нет связи - так задумано." }
    $sample = Get-ClientSample; [void](Confirm-ClientSample $sample)
    $gd = Get-ScheduledTask -TaskName $GuardTask -ErrorAction SilentlyContinue
    if ($gd -and $gd.State -eq 'Running') { Ok 'Страж работает' } else { Bad 'Страж не работает' }
    Show-Status $sample

    if ($pf -and $pf.Status -eq 'Running') {
        $td = Join-Path $env:TEMP $Probe
        New-Item -ItemType Directory -Force -Path $td | Out-Null
        $exe = Join-Path $td "$Probe.exe"
        Copy-Item "$env:SystemRoot\System32\curl.exe" $exe -Force
        try { $control = Get-ExitSample $exe $false $xIp }
        finally { Remove-Item $td -Recurse -Force -ErrorAction SilentlyContinue }
        if ($control.State -ne 'OK') { Bad "Контрольная программа — $($control.Detail)" }
        elseif ($sample.State -ne 'OK') { Bad 'Контроль получил ожидаемый IP, но выход клиента не подтверждён. Итог неопределён.' }
        else { Ok "Клиент и контрольная программа получили ожидаемый IP ($xName). $($control.Detail)" }
    }
    $ordinary = Get-ExitSample "$env:SystemRoot\System32\curl.exe" $false ''
    if ($ordinary.State -ne 'OK') { Info "Обычный curl — $($ordinary.Detail). Сравнение невозможно." }
    elseif ($ordinary.IP -eq $xIp) { Info 'Обычный curl получил тот же IP. По IP нельзя отличить перехват от общего маршрута.' }
    else { Info 'У обычного curl другой IP. Это отдельная проба без явного прокси.' }
    if ($pf -and $pf.Status -eq 'Running' -and (Get-DirectState) -eq 'on') { [void](Invoke-DirectCheck) }

    $names = @(Get-RuleNames)
    $all = Get-CimInstance Win32_Process
    $hit = @($all | Where-Object { $p = if ($_.ExecutablePath) { $_.ExecutablePath } else { $_.Name }; Test-Match $p $names })
    if ($hit.Count) {
        Info 'сейчас запущены программы из списка:'
        $hit | ForEach-Object { if ($_.ExecutablePath) { $_.ExecutablePath } else { $_.Name } } | Group-Object | Sort-Object Name |
            ForEach-Object { Write-Host ('        {0,2} шт.  {1}' -f $_.Count, $_.Name) }
    }
}
function Invoke-KillTest {
    Title 'Проверка остановки клиента'
    if (Test-Off) { Info 'VPN Soft выключен. Сначала включите его.'; return }
    if (-not (Get-ScheduledTask -TaskName $SgcTask -ErrorAction SilentlyContinue)) { Bad 'клиент не установлен'; return }
    if (Test-SgClientDisabled) { Bad "клиент и так выключен (выход шёл не через $ExitName) - тест не нужен"; return }
    try {
    Stop-ScheduledTask -TaskName $SgcTask
    Get-Process sg-client -ErrorAction SilentlyContinue | Stop-Process -Force
    Info 'клиент выключен на 60 секунд (как будто сервер пропал). Программы из списка в это время должны быть без связи.'
    # Контрольная программа под правилом (копия curl с именем из правила) пробует выйти в интернет без клиента:
    # ответа нет - утечки нет; есть ответ - она вышла мимо VPN.
    Start-Sleep -Seconds 2
    $td = Join-Path $env:TEMP $Probe
    New-Item -ItemType Directory -Force -Path $td | Out-Null
    $exe = Join-Path $td "$Probe.exe"
    Copy-Item "$env:SystemRoot\System32\curl.exe" $exe -Force
    $r = Request-ExitIp $exe $false '' 1
    Remove-Item $td -Recurse -Force -ErrorAction SilentlyContinue
    if (Test-ProbeDenied $r) { Ok "Отказ соединения. $($r.Detail)" }
    else { Bad "Блокировка не подтверждена. $($r.Detail)" }
    for ($i = 40; $i -gt 0; $i -= 5) { Write-Host "        осталось $i сек..."; Start-Sleep -Seconds 5 }
    } finally {
        if (!(Test-SgClientDisabled)) { Start-ScheduledTask -TaskName $SgcTask -ErrorAction Stop }
    }
    $ready = Wait-ClientReady
    if ($ready.State -eq 'OK') { Ok "Восстановление подтверждено. $($ready.Detail)" }
    else { Bad "Восстановление не подтверждено. $($ready.Detail)" }
}

# ---------------------------------------------------------------- программы
function Get-NameFromInput([string]$s) {
    $s = $s.Trim().Trim('"').Trim()
    if ($s -match '\\') { $s = Split-Path $s -Leaf }
    return ($s -replace '\.exe$', '')
}
function Invoke-AddSite {      # «3 Добавить, 1»: по одному, пока не нажмут просто Enter
    Show-Page 'Добавить сайт' @("Сайт пойдёт через $ExitName в любой программе вместе со всеми своими страницами. Ничего не закроется.", '',
        'Скопируйте адрес в браузере, вставьте сюда правой кнопкой мыши и нажмите Enter.', 'Например: https://example.com/')
    while ($true) {
        $a = (Read-Host '  Адрес сайта (просто Enter - назад)').Trim()
        if (!$a) { return }
        $d = Get-SiteName $a
        if ($d) { Add-OwnSite $d } else { Bad "«$a» не похоже на адрес сайта. Нужно так: https://example.com/" }
        Write-Host ''
    }
}
function Invoke-AddMenu {
    Show-Page 'Добавить' @()
    Show-Item '1' 'Сайт' 'по адресу, сразу, ничего не закроется'
    Show-Item '2' 'Программу' 'закроется только она'
    Write-Host '  Enter  назад' -ForegroundColor DarkGray
    switch (Read-Choice { $false }) {
        '1' { Invoke-AddSite }
        '2' { Invoke-AddApp; Wait-Menu }
    }
}
function Invoke-AddApp([string[]]$preset) {      # $preset - включить программу из списка, без него - выбрать новую
    if ($preset) { Title "Включить: $($preset -join ' + ')" }
    $extra = Get-SelectedApps
    if ($null -eq $extra) { Bad 'сначала установите VPN Soft'; return }
    $inList = { param($n) [bool]($extra | Where-Object { $_.ToLower() -eq "$n".ToLower() }) }
    $names = @()
    if ($preset) {
        $names = @($preset | Where-Object { $_ -in $DefaultApps -and $_ -notin $extra })
        if (!$names.Count) { return }
    } else {
        $skip = @($Forbidden + $CodexHelpers + $SharedMasks + $AllMasks + $DefaultApps + $Probe + $OldProbe + @($extra) +
                  @('applicationframehost', 'textinputhost', 'systemsettings', 'windowsterminal', 'taskmgr', 'shellexperiencehost', 'searchhost', 'startmenuexperiencehost'))
        $list = @(Get-Process | Where-Object { $_.MainWindowHandle -ne 0 -and $skip -notcontains $_.Name.ToLower() } |
            Sort-Object Name -Unique | Select-Object Name, MainWindowTitle, Path)

        Show-Page 'Добавить программу' @("Вся программа пойдёт в интернет только через $ExitName.", 'Нужной нет ниже? Откройте её и зайдите сюда снова.')
        for ($i = 0; $i -lt $list.Count; $i++) {
            $x = $list[$i].MainWindowTitle; if ($x.Length -gt 50) { $x = $x.Substring(0, 50) + '...' }
            Show-Item "$($i + 1)" $list[$i].Name $x
        }
        Write-Host ''
        $a = (Read-Host '  Номер или имя программы (просто Enter - назад)').Trim()
        if (-not $a) { return }
        $d = if ($a -notmatch '^[A-Za-z]:\\' -and $a -notin @($list | ForEach-Object { $_.Name })) { Get-SiteName $a }
        if ($d) { Add-OwnSite $d; return }      # вставили адрес сайта
        if ($a -match '^\d+$') {
            $index = 0
            if (![int]::TryParse($a, [ref]$index) -or $index -lt 1 -or $index -gt $list.Count) { Bad "номера $a в списке нет"; return }
            $names = @($list[$index - 1].Name)
        } else {
            $name = Get-NameFromInput $a
            if ($name -in $DefaultApps) { Info "«$name» уже есть в списке. Включите её там: 2 Программы и сайты."; return }
            if ($name -in ($CodexHelpers + $SharedMasks + $AllMasks + $Probe + $OldProbe)) { Info 'Служебное имя'; return }
            $names = @($name)
        }
    }
    if ($names.Count -eq 1 -and !(Test-SiteOnly $names)) {
        $name = $names[0]
        if ($name -like "*$DirectApp*") { Info 'WorkDesk выходит напрямую, мимо VPN. Это меняется в «2 Программы и сайты».'; return }
        if ($name.Length -lt 4) { Bad "имя «$name» слишком короткое: под него попадут чужие программы"; return }
        if ($Forbidden -contains $name.ToLower()) { Bad "«$name» добавлять нельзя"; return }
        if (& $inList $name) { Info "«$name» уже в списке"; return }
        $match = @(Get-CimInstance Win32_Process | Where-Object { $_.ExecutablePath -and $_.ExecutablePath.IndexOf($name, [StringComparison]::OrdinalIgnoreCase) -ge 0 } |
            ForEach-Object { $_.ExecutablePath } | Sort-Object -Unique)
        if ($match.Count) {
            Info "через $ExitName пойдут файлы, в пути которых есть «$name»:"
            $match | Select-Object -First 12 | ForEach-Object { Write-Host "        $_" }
            if ($match.Count -gt 12) { Write-Host "        ... и ещё $($match.Count - 12)" }
        } elseif ($DefaultApps -contains $name) { Info "«$name» сейчас не запущена, это не мешает" }
        else { Info "программы с именем «$name» сейчас не видно: проверьте, что имя написано верно" }
        if ($Browsers | Where-Object { $name.ToLower() -like "*$_*" }) {
            Info "«$name» похож на браузер: через $ExitName пойдут все сайты в нём. Для одного сайта вернитесь и выберите «Сайт»."
            if (-not (Ask-Yes '  Всё равно добавить?')) { return }
        }
    }
    $what = $names -join ', '
    $site = Test-SiteOnly $names
    if (!$site) {
        Info (Get-SwitchText $what (Expand-AppRules $names))
        if (-not (Ask-Yes "  Включить ${what}?")) { return }
    }
    foreach ($n in $names) { [void]$extra.Add($n) }
    if (Set-Apps $extra $names) { Ok "Включено: $what.$(if (!$site) { ' ' + (Get-SwitchDone) })" }
}
function Invoke-RemoveApp([string[]]$members) {
    $extra = Get-SelectedApps
    if ($null -eq $extra -or @($members | Where-Object { $_ -notin $extra }).Count) { return }
    $label = @($members | ForEach-Object { Get-Label $_ }) -join ' + '
    if (Test-SiteOnly $members) {
        Edit-RuleNames @() $members
        Save-OfferedApps $members
        if (Update-Sites) { Ok "Выключено: $label. Сайт открывается как весь компьютер.$(if (@($members | Where-Object { $_.StartsWith($OwnMark) }).Count) { ' Вернуть: 3 Добавить.' })" }
        return
    }
    Title "Выключить: $label"
    Info "$label пойдёт в интернет как весь компьютер, не через $ExitName."
    $remaining = @($extra | Where-Object { $_ -notin $members })
    $stay = @(Expand-AppRules $remaining)
    $close = @(Expand-AppRules $members | Where-Object { $_ -notin $stay })
    Info (Get-SwitchText $label $close)
    if (-not (Ask-Yes "  Выключить ${label}?")) { return }
    $started = Switch-Pf $close $remaining (Get-BlockPaths $stay)
    Save-OfferedApps $members
    [void](Update-Sites)
    if ($started) { Ok "Выключено: $label. $(Get-SwitchDone)" }
}

function Set-DirectApp([bool]$on) {
    if ($on) { Info 'WorkDesk и всё, что он запускает, пойдёт в интернет напрямую: сайты увидят настоящий адрес компьютера.' }
    else { Info 'WorkDesk пойдёт в интернет как весь компьютер: через Happ, если он включён.' }
    Info 'Ничего не закроется. У WorkDesk и программ из списка связь пропадёт на 5-10 секунд.'
    if (-not (Ask-Yes '  Продолжить?')) { return }
    if ($on -and !(Install-Direct)) { return }
    $started = Switch-Pf @() $null @() $(if ($on) { 'on' } else { 'off' })
    if (!$on) { Remove-Direct }
    if (!$started) { return }
    if (!$on) { Ok 'прямой выход WorkDesk выключен' }
    elseif (Invoke-DirectCheck) { Ok 'прямой выход WorkDesk включён. Перезапустите WorkDesk.' }
}

# ---------------------------------------------------------------- откат к версии, которая стояла до VPN Soft
# Что входит в копию: имя в копии -> где лежит на компьютере. Нет файла сейчас - откат уберёт и новый.
function Get-PrevMap {
    [ordered]@{
        'guard.ps1' = "$GuardDir\guard.ps1"; 'exit.json' = $ExitFile; 'default-apps.txt' = $DefaultsFile
        'app-config.json' = (Get-PfConfigPath)
        'sg-config.json' = "$SgcData\config.json"; 'sg-custom-config.json' = $CustomCfg; 'sg-client.exe' = "$SgcProg\sg-client.exe"
        'tray.ps1' = (Join-Path $OldTrayDir 'tray.ps1'); 'start-tray.vbs' = (Join-Path $OldTrayDir 'start-tray.vbs'); 'tray.lnk' = $OldTrayLnk
    }
}
function Get-Sha([string]$path) { if (Test-Path -LiteralPath $path) { (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash } else { '' } }
# Копия делается до первого изменения, пока стоит прежняя версия. $false - копия не получилась, менять ничего нельзя.
function Save-Previous {
    $guard = "$GuardDir\guard.ps1"
    if (-not (Test-Path -LiteralPath $guard)) { return $true }                                         # ничего не установлено
    if (Select-String -LiteralPath $guard -Pattern 'guard.alive' -SimpleMatch -Quiet) { return $true }  # уже стоит VPN Soft
    if ((Test-Path "$PrevDir\done.txt") -and (Get-Sha $guard) -eq (Get-Sha "$PrevDir\guard.ps1")) { return $true }
    $new = "$PrevDir.new"
    try {
        if (Test-Path $new) { Remove-Item $new -Recurse -Force -ErrorAction Stop }
        New-Item -ItemType Directory -Path $new -ErrorAction Stop | Out-Null
        & icacls.exe $new /inheritance:r /grant:r '*S-1-5-18:(OI)(CI)F' '*S-1-5-32-544:(OI)(CI)F' | Out-Null      # внутри ключи клиента
        $map = Get-PrevMap
        foreach ($n in $map.Keys) {
            if (-not (Test-Path -LiteralPath $map[$n])) { continue }
            Copy-Item -LiteralPath $map[$n] (Join-Path $new $n) -Force -ErrorAction Stop
            if ((Get-Sha $map[$n]) -ne (Get-Sha (Join-Path $new $n))) { throw "не совпала копия $n" }
        }
        foreach ($n in 'app-config.json', 'sg-config.json') { if (-not (Test-Path (Join-Path $new $n))) { throw "нет файла $n" } }
        foreach ($t in $GuardTask, $SgcTask) { [IO.File]::WriteAllText((Join-Path $new "$t.xml"), (Export-ScheduledTask -TaskName $t -ErrorAction Stop), [Text.Encoding]::Unicode) }
        [IO.File]::WriteAllText((Join-Path $new 'done.txt'), (Get-Date -Format s))
        if (Test-Path $PrevDir) { Remove-Item $PrevDir -Recurse -Force -ErrorAction Stop }
        Move-Item -LiteralPath $new $PrevDir -ErrorAction Stop
        Ok 'прежняя версия сохранена: вернуть её можно: 1 Установка и удаление, 5 Настройки'
        return $true
    } catch {
        Bad "не удалось сохранить прежнюю версию: $(Get-ErrText $_)"
        Bad 'Ничего не изменено: без копии обновление не начинается.'
        return $false
    }
}
function Invoke-Rollback {
    Title 'Вернуть версию, которая стояла до VPN Soft'
    if (-not (Test-Path "$PrevDir\done.txt")) {
        Bad 'на этом компьютере нет копии прежней версии: VPN Soft здесь ещё не ставился поверх неё. Ничего не изменено.'
        return
    }
    if (!$OldName) { Bad 'в sg-client\local.json нет имени прежней версии (oldName). Ничего не изменено.'; return }
    Info "копия сделана $(Get-Content "$PrevDir\done.txt")"
    Info 'Программы из списка закроются: сохраните работу. Список программ останется нынешним, сервер выхода будет прежним.'
    if (-not (Ask-Yes '  Вернуть прежнюю версию?')) { return }
    try { $selected = Get-SelectedApps } catch { $selected = $null }
    $names = @(Get-UpdateNames $selected)
    $hadGuard = [bool](Get-ScheduledTask -TaskName $GuardTask -ErrorAction SilentlyContinue)
    if (-not (Enter-Update $names)) { return }      # первым делом: запрет, Страж остановлен, программы закрыты
    if (-not (Install-ProxiFyre)) { Undo-Update $hadGuard; Bad 'без ProxiFyre прежняя версия работать не будет. Ничего не изменено.'; return }
    try {
        Remove-Item -LiteralPath $OffFile -Force -ErrorAction SilentlyContinue      # прежняя версия про выключение не знает
        Stop-Tray
        [void](Remove-Sites)      # в прежней версии этого не было; выбор пользователя остаётся в памяти
        foreach ($t in $GuardTask, $SgcTask) { Stop-ScheduledTask -TaskName $t -ErrorAction SilentlyContinue }
        [void](Close-Listed $names)
        Get-Process sg-client -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
        Remove-Direct      # в прежней версии прямого выхода не было, её правило ProxiFyre возвращается ниже
        Start-Sleep -Seconds 1
        $map = Get-PrevMap
        foreach ($n in $map.Keys) {
            $from = Join-Path $PrevDir $n
            if (Test-Path -LiteralPath $from) {
                New-Item -ItemType Directory -Force -Path (Split-Path $map[$n] -Parent) | Out-Null
                Copy-Item -LiteralPath $from $map[$n] -Force -ErrorAction Stop
            } elseif (Test-Path -LiteralPath $map[$n]) { Remove-Item -LiteralPath $map[$n] -Force -ErrorAction Stop }
        }
        & icacls.exe $SgcData /inheritance:r /grant:r '*S-1-5-18:(OI)(CI)F' '*S-1-5-32-544:(OI)(CI)F' '*S-1-5-20:(OI)(CI)RX' | Out-Null
        [void](Close-Listed $names)
        # список программ - нынешний, в правиле прежней версии
        $before = Get-SelectedApps
        if ($null -ne $selected -and $null -ne $before -and (@($selected | Sort-Object) -join '|') -ne (@($before | Sort-Object) -join '|')) {
            $j = Get-Content -LiteralPath $map['app-config.json'] -Raw -Encoding UTF8 | ConvertFrom-Json
            $list = New-Object System.Collections.ArrayList
            foreach ($n in (@($OldProbe) + @(Expand-AppRules $selected))) { foreach ($v in @($n, $n.ToLower())) { if (-not $list.Contains($v)) { [void]$list.Add($v) } } }
            (Find-ManagedProxy $j).appNames = @($list)
            [IO.File]::WriteAllText($map['app-config.json'], ($j | ConvertTo-Json -Depth 100), (New-Object Text.UTF8Encoding $false))
        }
        # Прежний Страж сам выдаёт разрешение Windows - запреты остаются, только подписываются именем, которое он знает.
        # Страж старше (без запрета Windows) разрешение не выдаст: запреты снимаются, иначе программы остались бы без связи.
        $oldWfp = [bool](Select-String -LiteralPath "$PrevDir\guard.ps1" -Pattern "$OldName block|" -SimpleMatch -Quiet)
        if ($oldWfp) {
            Import-Wfp
            $h = [VkWfp]::Open($false)
            try { $wfpName = $OldName; foreach ($p in @((Get-WfpBlocks $h).Keys)) { [void](Add-WfpBlock $h $p) } } finally { [VkWfp]::Close($h) }
        }
        foreach ($t in $GuardTask, $SgcTask) { Register-ScheduledTask -TaskName $t -Xml (Get-Content -LiteralPath "$PrevDir\$t.xml" -Raw) -Force -ErrorAction Stop | Out-Null }
        Remove-Item -LiteralPath $TrayLnk -Force -ErrorAction SilentlyContinue
        if (Test-Path -LiteralPath $TrayDir) {      # журналы нового значка остаются, сам значок убирается
            Get-ChildItem -LiteralPath $TrayDir -Force | Where-Object { $_.Extension -notin '.log', '.old' } | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
        }
        Remove-Item "$GuardDir\guard.alive" -Force -ErrorAction SilentlyContinue
        Enable-ScheduledTask -TaskName $SgcTask -ErrorAction SilentlyContinue | Out-Null
        Start-ScheduledTask -TaskName $SgcTask -ErrorAction Stop
        [void](Restart-Pf)
        Start-ScheduledTask -TaskName $GuardTask -ErrorAction Stop
        if (-not $oldWfp) { Remove-WfpAll }      # только когда ProxiFyre и Страж уже работают
        $vbs = Join-Path $OldTrayDir 'start-tray.vbs'
        if (Test-Path -LiteralPath $vbs) { Start-Process explorer.exe -ArgumentList "`"$vbs`"" }
        $until = (Get-Date).AddSeconds(30)
        do { Start-Sleep -Seconds 1; $w = Get-WfpState } while ($oldWfp -and $w.Ok -and -not $w.Permit -and (Get-Date) -lt $until)
        $script:ExitIp = $StdIp; $script:ExitName = $StdName
        if (Test-Path $ExitFile) { try { $e = Get-Content $ExitFile -Raw -Encoding UTF8 | ConvertFrom-Json; if ($e.ip) { $script:ExitIp = [string]$e.ip; $script:ExitName = [string]$e.name } } catch {} }
        Wait-Port 15
        if ((Test-SgExit) -and ($w.Permit -or -not $oldWfp)) { Ok 'ПРЕЖНЯЯ ВЕРСИЯ ВОЗВРАЩЕНА. Можно открывать программы.' }
        else { Bad 'прежняя версия на месте, но связь не подтвердилась. Подождите минуту и посмотрите на значок; копия цела, откат можно повторить.' }
    } catch {
        Bad "откат остановился: $(Get-ErrText $_)"
        Bad 'Копия цела. Запустите откат ещё раз или поставьте VPN Soft заново (1, затем 1). До этого у программ из списка нет связи.'
    }
}

# ---- откат на прежнюю сборку VPN Soft
function Get-InstalledBuild {      # номер установленной сборки; 0 - ничего нет, -1 - версия до VPN Soft
    $guard = "$GuardDir\guard.ps1"
    if (!(Test-Path -LiteralPath $guard)) { return 0 }
    $text = Get-Content -LiteralPath $guard -Raw -ErrorAction Stop
    if ($text -notmatch 'guard\.alive') { return -1 }
    if ($text -match '(?m)^# build (\d{1,6})\s*$') { return [int]$Matches[1] }
    if ($text.Contains('$budget = 100000')) { return 8 }      # до сборки 9 номера внутри не было
    if ($text -match 'function Test-Routed') { return 7 }
    return 5
}
function Save-Before {      # повторная установка этой же сборки запись не меняет: иначе откат вёл бы на неё саму
    $was = Get-InstalledBuild
    if ($was -eq $Num) { return }
    New-Item -ItemType Directory -Force -Path $GuardDir | Out-Null
    [IO.File]::WriteAllText($BeforeFile, $(if ($was -eq 0) { 'none' } elseif ($was -lt 0) { 'old' } else { "$was" }))
}
function Save-Installer {      # свой установщик остаётся на компьютере: следующая сборка вернётся к нему, даже если папка изменилась
    New-Item -ItemType Directory -Force -Path $BuildsDir | Out-Null
    & icacls.exe $BuildsDir /inheritance:r /grant:r '*S-1-5-18:(OI)(CI)F' '*S-1-5-32-544:(OI)(CI)F' | Out-Null      # откат запускает этот файл с правами администратора
    Copy-Item -LiteralPath (Join-Path $Root 'VPN Soft.ps1') (Join-Path $BuildsDir "$Num.ps1") -Force -ErrorAction Stop
}
function Get-RollbackWay {      # номер прежней сборки, old - версия до VPN Soft, none - возвращать нечего
    if (Test-Path -LiteralPath $BackMark) {      # прошлый откат оборвался
        $n = (Get-Content -LiteralPath $BackMark -Raw).Trim()
        return $(if ($n -match '^\d{1,6}$') { [int]$n } else { 5 })
    }
    if ((Get-InstalledBuild) -ne $Num -or !(Test-Path -LiteralPath $BeforeFile)) { return 'none' }
    $was = (Get-Content -LiteralPath $BeforeFile -Raw).Trim()
    if ($was -match '^\d{1,6}$') { return [int]$was }
    if ($was -eq 'build') { return 5 }      # так писала сборка 8
    return $was
}
function Read-BackBytes([int]$n) {
    $own = Join-Path $BuildsDir "$n.ps1"
    if (Test-Path -LiteralPath $own) { return ,[IO.File]::ReadAllBytes($own) }
    if (!$BackSha[$n]) { throw "нет установщика сборки $n" }
    Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
    $why = "нет архива «Прежняя сборка $n»"
    foreach ($f in @(Get-ChildItem -LiteralPath $Root -Filter "Прежняя сборка $n*.zip" -File)) {
        $why = 'файл в архиве не тот: не совпала контрольная сумма'
        try {
            $z = [IO.Compression.ZipFile]::OpenRead($f.FullName)
            try {
                foreach ($e in @($z.Entries | Where-Object { $_.FullName -in 'VPN Soft.ps1', 'files/VPN Soft.ps1' })) {
                    $m = New-Object IO.MemoryStream; $st = $e.Open()
                    try { $st.CopyTo($m) } finally { $st.Dispose() }
                    if ((Get-BytesSha $m.ToArray()) -eq $BackSha[$n]) { return ,$m.ToArray() }
                }
            } finally { $z.Dispose() }
        } catch { $why = "архив не читается: $(Get-ErrText $_)" }
    }
    throw $why
}
function Get-BytesSha([byte[]]$bytes) {
    $sha = [Security.Cryptography.SHA256]::Create()
    try { return [BitConverter]::ToString($sha.ComputeHash($bytes)).Replace('-', '') } finally { $sha.Dispose() }
}
function Read-BackScript([int]$n) {      # текст установщика прежней сборки: ставит без меню и берёт клиент из этой папки. Ошибка - до любых изменений
    foreach ($f in 'sg-client.exe', 'config.json') { if (!(Test-Path -LiteralPath (Join-Path $Root "sg-client\$f"))) { throw "нет файла sg-client\$f" } }
    $text = [Text.Encoding]::UTF8.GetString((Read-BackBytes $n)).TrimStart([char]0xFEFF)
    $swap = @(
        ,@('(?m)^\$Root      = \$PSScriptRoot(?=\r?$)', ('$Root      = ' + "'" + $Root.Replace("'", "''") + "'"))
        ,@('(?m)^if \(\$Rollback\) \{[^\r\n]*', 'function Ask-Yes { $true }; Invoke-InstallAll; exit $(if ($script:deployFail) { 3 } else { 0 })')
    )
    foreach ($p in $swap) {
        $hit = [regex]::Matches($text, $p[0])
        if ($hit.Count -ne 1) { throw 'установщик прежней сборки устроен не так, как ожидалось' }
        $text = $text.Substring(0, $hit[0].Index) + $p[1] + $text.Substring($hit[0].Index + $hit[0].Length)
    }
    return $text
}
# Правило в том виде, в каком его понимает сборка 5: всё лишнее она приняла бы за программы. Discord, Blizzard, Manus, Telegram и Microsoft Store она не знает,
# поэтому к именам добавлены их папки: так через выход идут все файлы, а не один exe. В её меню эти папки видны строками.
function Get-BackRules($apps) {
    $apps | Where-Object { $_ -notin $SiteOnly }
    if ($apps -contains 'Codex') { $CodexHelpers | Where-Object { $_ -ne 'codex-windows-sandbox-service' } }      # это имя новее
    if ($apps -contains 'Codex' -and $apps -contains 'ChatGPT') { $SharedMasks }
    if ($apps -contains 'Chaty') { $ChatMask }
    foreach ($a in @('Discord', 'Blizzard', 'Manus', 'Telegram', 'Microsoft Store') + @($DefaultApps | Where-Object { $_ -notin $BaseApps })) { if ($apps -contains $a) { $AppMasks[$a] } }
}
function Write-BackRule($apps) {
    $path = Get-PfConfigPath
    $j = Get-Content -LiteralPath $path -Raw -Encoding UTF8 -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop
    $list = New-Object System.Collections.ArrayList
    foreach ($n in (@($NewProbe) + @(Get-BackRules $apps))) { foreach ($v in @($n, $n.ToLower())) { if (-not $list.Contains($v)) { [void]$list.Add($v) } } }
    (Find-ManagedProxy $j).appNames = @($list)
    [IO.File]::WriteAllText($path, ($j | ConvertTo-Json -Depth 100), (New-Object Text.UTF8Encoding $false))
}
function Reset-WfpWeight {      # запрет веса 15 сильнее разрешения сборки 5. Каждый запрет заменяется обычным, перерыва без запрета нет
    Import-Wfp
    $h = [VkWfp]::Open($false)
    try { foreach ($p in @((Get-WfpBlocks $h).Keys)) { [void](Add-WfpBlock $h $p) } } finally { [VkWfp]::Close($h) }
}
function Start-BackInstaller([string]$text) {      # ключей в этой папке нет: клиент берётся из files\sg-client
    if (Test-Path -LiteralPath $BackDir) { Remove-Item -LiteralPath $BackDir -Recurse -Force -ErrorAction Stop }
    New-Item -ItemType Directory -Path $BackDir -ErrorAction Stop | Out-Null
    & icacls.exe $BackDir /inheritance:r /grant:r '*S-1-5-18:(OI)(CI)F' '*S-1-5-32-544:(OI)(CI)F' | Out-Null
    try {
        $file = Join-Path $BackDir 'install.ps1'
        [IO.File]::WriteAllText($file, $text, (New-Object Text.UTF8Encoding $true))
        $p = Start-Process powershell.exe -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$file`"" -NoNewWindow -PassThru
        $null = $p.Handle      # иначе код завершения не прочитать
        $p.WaitForExit()
        return $p.ExitCode
    } finally { Remove-Item -LiteralPath $BackDir -Recurse -Force -ErrorAction SilentlyContinue }
}
function Get-AppText($apps) { return (@($apps | Where-Object { (Test-AppHere $_) -and $_ -notin $SiteOnly }) -replace '^Blizzard$', 'Blizzard (Battle.net и World of Warcraft)') -join ', ' }
function Invoke-RollbackBuild([int]$n) {
    $BackName = "сборка $n"
    Title "Вернуть прежнюю сборку ($BackName)"
    try { $text = Read-BackScript $n } catch { Bad "откат не начат: $(Get-ErrText $_). Ничего не изменено."; return }
    if (Test-Path -LiteralPath $BackMark) { Info 'прошлый откат не закончился, продолжаю.' }
    try { $selected = Get-SelectedApps } catch { Bad "откат не начат: не читается список программ. $(Get-ErrText $_)"; return }
    if ($null -eq $selected) { Bad 'откат не начат: в ProxiFyre нет правила VPN Soft. Поставьте VPN Soft заново и повторите.'; return }
    $names = @(Get-UpdateNames $selected)
    Info "Закроются программы из списка: $(Get-AppText $selected). Сохраните работу, это 2-4 минуты. Список останется нынешним."
    if ($n -le 5) { Info 'Сайты сервисов и YouTube в браузере снова пойдут как весь компьютер.' }
    elseif ($n -lt 14) { Info 'Сайты из списка останутся через VPN только в Chrome, Edge и Яндекс Браузере, а добавленные вами пойдут как весь компьютер.' }
    if (-not (Ask-Yes '  Закрыть программы и начать?')) { return }
    if (-not (Enter-Update $names)) { return }      # первым делом: запрет, Страж остановлен, программы закрыты
    $done = $false; $why = ''
    try {
        [IO.File]::WriteAllText($BackMark, "$n")
        Remove-Item -LiteralPath $OffFile -Force -ErrorAction SilentlyContinue      # прежние сборки про выключение не знают
        if ($n -lt 15 -and !(Remove-Web)) { throw 'правила имён Windows не убрались' }      # сборка 14 запишет их заново сама, а прежние про них не знают
        if ($n -le 5) {      # сайтов, запрета веса 15 и нынешних папок в правиле она не понимает
            if (!(Remove-Sites)) { throw 'настройки браузеров не убрались' }
            Reset-WfpWeight
            [void](Close-Listed $names)
            Write-BackRule $selected
        }
        # Имя сайта, которого прежняя сборка не знает, она искала бы в путях файлов. Свои сайты (site:адрес) ей не мешают.
        $site = @($selected | Where-Object { $_ -in $SiteOnly -and !$_.StartsWith($OwnMark) -and !($n -ge 13 -and $_ -eq 'RuTracker') })
        if ($n -gt 5 -and $site.Count) { Write-PfConfig @($selected | Where-Object { $_ -notin $site }) }      # следующее обновление вернёт сайт в список
        if ($site.Count -and (Test-Path -LiteralPath $OfferedFile)) {
            [IO.File]::WriteAllLines($OfferedFile, [string[]]@(Get-OfferedApps | Where-Object { $_ -notin $site }), (New-Object Text.UTF8Encoding $false))
        }
        Info "дальше работает установщик: $BackName"
        $code = Start-BackInstaller $text
        $w = Get-WfpState
        if ((Get-InstalledBuild) -ne $n) { throw 'Страж прежней сборки не записан' }
        if (!$w.Ok -or !$w.Permit) { throw 'Страж прежней сборки не выдал разрешение' }
        $done = $true
        Remove-Item -LiteralPath $BackMark, $BeforeFile -Force -ErrorAction SilentlyContinue
    } catch { $why = Get-ErrText $_ }
    Write-Host ''
    if (!$done) {
        Bad "ОТКАТ НЕ ЗАКОНЧЕН: $why"
        Bad 'Программы из списка пока без связи, мимо выхода они не идут. Запустите откат ещё раз или поставьте эту сборку заново.'
    } elseif ($code) { Bad "$BackName на месте, но её проверка не пройдена. Подождите минуту и посмотрите на значок у часов. Программы пока не открывайте." }
    else { Ok "ПРЕЖНЯЯ СБОРКА ВОЗВРАЩЕНА ($BackName). Можно открывать программы." }
}
function Invoke-RollbackAny {      # «Вернуть прежнюю версию.cmd»
    $way = Get-RollbackWay
    if ($way -is [int]) { Invoke-RollbackBuild $way }
    elseif ($way -eq 'old') { Invoke-Rollback }
    else { Title 'Вернуть прежнюю версию'; Info 'Возвращать нечего: до этой сборки ничего не стояло или она сама не установлена. Ничего не изменено.' }
}

# ---------------------------------------------------------------- установка / удаление
function Invoke-InstallAll([bool]$ask = $true) {
    Title "Установка, $Build"
    Sync-List
    $extra = Get-InstallApps
    $names = @(Get-UpdateNames $extra)
    Info "Закроются: $(Get-AppText $extra). $(if ($ask) { 'Сохраните в них работу. ' })Займёт 2-4 минуты."
    if ($ask -and -not (Ask-Yes '  Закрыть программы и начать?')) { return }
    if (!(Initialize-Install)) { return }
    $hadGuard = [bool](Get-ScheduledTask -TaskName $GuardTask -ErrorAction SilentlyContinue)
    if (-not (Enter-Update $names)) { return }
    $guarded = $false; $safe = $false
    try {
        Save-Before      # куда возвращаться
        Remove-Item -LiteralPath $OffFile -Force -ErrorAction SilentlyContinue      # установка включает VPN Soft
        Write-Host "  1/5 клиент (выход: $ExitName)..."
        $clientInstalled = Install-SgClient
        if (Test-Path -LiteralPath $WebCfg) { [void](Install-Web) }      # тот же клиент для сайтов: файл обновляется вместе с основным
        [void](Close-Listed $names)
        try { $direct = Get-DirectState } catch { $direct = 'none' }
        if ($direct -eq 'on' -or ($direct -eq 'none' -and (Test-DirectHere))) { $direct = if (Install-Direct) { 'on' } else { 'none' } }      # не запустился - WorkDesk идёт как раньше
        [void](Close-Listed $names)
        Write-Host '  2/5 ProxiFyre...'
        if (-not (Install-ProxiFyre)) { Info 'Установка остановлена, программы из списка работают как раньше.'; return }
        [void](Close-Listed $names)
        Write-Host '  3/5 правило (список программ)...'
        Write-PfConfig $extra (Get-BlockPaths (Expand-AppRules $extra))
        try { Write-DirectRule $direct } catch { Bad "WorkDesk: правило прямого выхода не записано. $(Get-ErrText $_)" }
        Remove-Item -LiteralPath $DefaultsFile, (Join-Path $GuardDir 'store-services.json') -Force -ErrorAction SilentlyContinue      # файлы старых сборок
        Ok "В правиле программ: $($extra.Count)"
        [void](Restart-Pf)
        [void](Close-Listed $names)
        Write-Host '  4/5 Страж и запрет Windows...'
        Add-WfpBlocksFor (Get-BlockPaths (Get-RuleNames))      # запрет уже стоит с начала; здесь - на то, что появилось за это время
        Install-Guard
        $guarded = $true
        try { Save-Installer } catch { Info "копия установщика не сохранилась: $(Get-ErrText $_)" }
        Remove-Item -LiteralPath $BackMark -Force -ErrorAction SilentlyContinue      # оборванный откат больше не нужен
        Save-OfferedApps $NewApps      # новые программы добавлены один раз; дальше решает пользователь
        $until = (Get-Date).AddSeconds(30)
        do { Start-Sleep -Seconds 1; $w = Get-WfpState } while ($w.Ok -and -not $w.Permit -and (Get-Date) -lt $until)
        if ($w.Ok -and $w.Permit) { Ok "запрет Windows работает: Страж разрешает выход, пока ProxiFyre ведёт программы (файлов под запретом: $($w.Files))" }
        else { Bad "Страж не выдал разрешение за 30 с. Журнал Стража: $GuardDir\guard.log" }
        [void](Close-Listed $names)
        if ($clientInstalled -and $w.Ok -and $w.Permit) { Invoke-DeployCheck; $safe = !$script:deployFail }
        else { Bad 'Проверка с остановками пропущена. Готовность клиента или защиты не подтверждена.' }
    } finally { if (!$guarded) { Undo-Update $hadGuard } }
    Write-Host '  5/5 сайты и значок у часов...'
    [void](Update-Sites)
    if (!(Read-YtFile).on) { Info 'YouTube через VPN выключен, оставляю так.' }
    Install-Tray
    Invoke-Check
    Write-Host ''
    if ($safe) { Ok 'Готово. Можно открывать программы.' }
    else { Bad 'Установлено, но проверка не пройдена. Программы пока не открывайте: подождите минуту. Когда в меню будет «Работает», можно открывать.' }
}
function Invoke-UninstallAll {
    Title 'Удалить всё'
    Write-Host '  ВНИМАНИЕ: после удаления программы из списка пойдут МИМО VPN.' -ForegroundColor Yellow
    $a = (Read-Host '  Удалить клиент, Стража, значок и ProxiFyre? Введите  да  для подтверждения').Trim().ToLower()
    if ($a -ne 'да') { return }
    $k = @(Close-Listed (Get-RuleNames))
    if ($k.Count) { Info "закрыты программы из списка: $(($k | Sort-Object -Unique) -join ', ') - не открывайте их, пока не решите, как им выходить" }
    if (Remove-Sites) { Ok 'настройки сайтов убраны' }      # до папки Стража: в ней память о ней
    if (Get-ScheduledTask -TaskName $GuardTask -ErrorAction SilentlyContinue) {
        Stop-ScheduledTask -TaskName $GuardTask -ErrorAction SilentlyContinue; Unregister-ScheduledTask -TaskName $GuardTask -Confirm:$false
    }
    # копия прежней версии остаётся: из неё можно вернуться и после удаления
    Get-ChildItem -LiteralPath $GuardDir -Force -ErrorAction SilentlyContinue | Where-Object { $_.FullName -ne $PrevDir } | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
    if (-not (Test-Path $PrevDir)) { Remove-Item $GuardDir -Force -ErrorAction SilentlyContinue }
    Ok 'Страж удалён'
    Remove-WfpAll
    Stop-Tray
    Remove-Item $TrayLnk -Force -ErrorAction SilentlyContinue
    Remove-Item $TrayDir -Recurse -Force -ErrorAction SilentlyContinue
    Remove-OldTray
    Ok 'значок удалён'
    if (Get-ScheduledTask -TaskName $SgcTask -ErrorAction SilentlyContinue) {
        Stop-ScheduledTask -TaskName $SgcTask -ErrorAction SilentlyContinue; Unregister-ScheduledTask -TaskName $SgcTask -Confirm:$false
    }
    Get-Process sg-client -ErrorAction SilentlyContinue | Stop-Process -Force
    try { Write-DirectRule 'none' } catch {}      # ProxiFyre мог не удалиться: без клиента правило оставило бы WorkDesk без связи
    Remove-Direct
    Start-Sleep -Seconds 1
    try {   # маршрут к серверу клиента мимо Happ (его держал Страж)
        $c = Get-Content "$SgcData\config.json" -Raw -ErrorAction Stop | ConvertFrom-Json
        foreach ($a in @($c.outbounds | ForEach-Object { $_.settings.vnext } | ForEach-Object { $_.address })) {
            if ($a -match '^\d{1,3}(\.\d{1,3}){3}$') { Get-NetRoute -DestinationPrefix "$a/32" -ErrorAction SilentlyContinue | Remove-NetRoute -Confirm:$false -ErrorAction SilentlyContinue }
        }
    } catch {}
    Remove-Item $SgcProg, $SgcData -Recurse -Force -ErrorAction SilentlyContinue
    Ok 'клиент удалён'
    if (Get-Service $PfSvc -ErrorAction SilentlyContinue) {
        $setup = Get-ChildItem $Root -Filter 'ProxiFyre-*-win-x64-setup.exe' | Sort-Object Name | Select-Object -Last 1
        if ($setup) {
            Info 'удаляю ProxiFyre (1-2 минуты)...'
            $p = Start-Process $setup.FullName -ArgumentList '/uninstall /quiet /norestart' -Wait -PassThru
            if (Get-Service $PfSvc -ErrorAction SilentlyContinue) { Bad "ProxiFyre не удалился (код $($p.ExitCode)): Параметры -> Приложения -> ProxiFyre -> Удалить" }
            else { Ok 'ProxiFyre удалён' }
        } else { Info 'ProxiFyre удалите сами: Параметры -> Приложения -> ProxiFyre -> Удалить' }
    }
}

# ---------------------------------------------------------------- системный запрет Windows (WFP, без драйвера)
# Постоянный запрет на exe программ из списка (всё, кроме своего ПК) + «разрешение», которое живёт, пока жив процесс,
# который его выдал (динамическая сессия WFP): процесс упал - Windows сам снимает разрешение, запрет снова действует.
# Разрешение держит Страж (guard.ps1), запрет на файл программы он ставит, как только видит её запущенной.
$WfpCode = @'
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;

// VPN Soft: system block via Windows Filtering Platform (no driver).
// Persistent block filters (per exe) + a dynamic permit that lives only while its process holds the session.
public static class VkWfp {
    [DllImport("fwpuclnt.dll", CharSet = CharSet.Unicode)] static extern uint FwpmEngineOpen0(string serverName, uint authnService, IntPtr authIdentity, IntPtr session, out IntPtr engineHandle);
    [DllImport("fwpuclnt.dll")] static extern uint FwpmEngineClose0(IntPtr h);
    [DllImport("fwpuclnt.dll")] static extern uint FwpmTransactionBegin0(IntPtr h, uint flags);
    [DllImport("fwpuclnt.dll")] static extern uint FwpmTransactionCommit0(IntPtr h);
    [DllImport("fwpuclnt.dll")] static extern uint FwpmTransactionAbort0(IntPtr h);
    [DllImport("fwpuclnt.dll")] static extern uint FwpmProviderAdd0(IntPtr h, IntPtr provider, IntPtr sd);
    [DllImport("fwpuclnt.dll")] static extern uint FwpmProviderDeleteByKey0(IntPtr h, ref Guid key);
    [DllImport("fwpuclnt.dll")] static extern uint FwpmSubLayerAdd0(IntPtr h, IntPtr subLayer, IntPtr sd);
    [DllImport("fwpuclnt.dll")] static extern uint FwpmSubLayerDeleteByKey0(IntPtr h, ref Guid key);
    [DllImport("fwpuclnt.dll")] static extern uint FwpmFilterAdd0(IntPtr h, IntPtr filter, IntPtr sd, out ulong id);
    [DllImport("fwpuclnt.dll")] static extern uint FwpmFilterDeleteByKey0(IntPtr h, ref Guid key);
    [DllImport("fwpuclnt.dll")] static extern uint FwpmFilterGetByKey0(IntPtr h, ref Guid key, out IntPtr filter);
    [DllImport("fwpuclnt.dll", CharSet = CharSet.Unicode)] static extern uint FwpmGetAppIdFromFileName0(string fileName, out IntPtr appId);
    [DllImport("fwpuclnt.dll")] static extern void FwpmFreeMemory0(ref IntPtr p);
    [DllImport("fwpuclnt.dll")] static extern uint FwpmFilterCreateEnumHandle0(IntPtr h, IntPtr template, out IntPtr e);
    [DllImport("fwpuclnt.dll")] static extern uint FwpmFilterEnum0(IntPtr h, IntPtr e, uint n, out IntPtr entries, out uint got);
    [DllImport("fwpuclnt.dll")] static extern uint FwpmFilterDestroyEnumHandle0(IntPtr h, IntPtr e);
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)] static extern uint QueryDosDeviceW(string deviceName, System.Text.StringBuilder targetPath, int max);

    public static readonly Guid LayerConnectV4 = new Guid("c38d57d1-05a7-4c33-904f-7fbceee60e82");
    public static readonly Guid LayerConnectV6 = new Guid("4a72393b-319f-44bc-84c3-ba54dcb3b6b4");
    static readonly Guid CondAppId = new Guid("d78e1e87-8644-4ea5-9437-d809ecefc971");
    static readonly Guid CondFlags = new Guid("632ce23b-5167-435c-86d7-e903684aa80c");
    const uint E_FILTER_NOT_FOUND = 0x80320003, E_PROVIDER_NOT_FOUND = 0x80320005, E_SUBLAYER_NOT_FOUND = 0x80320007, E_ALREADY_EXISTS = 0x80320009;

    static void Check(uint r, string what) { if (r != 0) throw new Exception(what + ": 0x" + r.ToString("X8")); }
    static IntPtr Alloc(int n, List<IntPtr> bag) { IntPtr p = Marshal.AllocHGlobal(n); for (int i = 0; i < n; i++) Marshal.WriteByte(p, i, 0); bag.Add(p); return p; }
    static IntPtr Str(string s, List<IntPtr> bag) { IntPtr p = Marshal.StringToHGlobalUni(s); bag.Add(p); return p; }
    static IntPtr GuidPtr(Guid g, List<IntPtr> bag) { IntPtr p = Alloc(16, bag); PutGuid(p, 0, g); return p; }
    static void PutGuid(IntPtr p, int off, Guid g) { Marshal.Copy(g.ToByteArray(), 0, IntPtr.Add(p, off), 16); }
    static void Free(List<IntPtr> bag) { foreach (IntPtr p in bag) Marshal.FreeHGlobal(p); }

    // FwpmGetAppIdFromFileName0 needs an existing file. For a program that is not installed yet the same id is built by
    // hand: the NT device path of the file in lower case with the terminating zero (FWP_BYTE_BLOB).
    // The guard renews such a block with the id from Windows once the file appears.
    static IntPtr AppIdByHand(string path, List<IntPtr> bag) {
        string full = System.IO.Path.GetFullPath(path);
        if (full.Length < 4 || full[1] != ':' || full[2] != '\\') throw new Exception("not a local path: " + path);
        System.Text.StringBuilder dev = new System.Text.StringBuilder(1024);
        if (QueryDosDeviceW(full.Substring(0, 2), dev, dev.Capacity) == 0) throw new Exception("QueryDosDevice " + full.Substring(0, 2) + ": " + Marshal.GetLastWin32Error());
        byte[] b = System.Text.Encoding.Unicode.GetBytes((dev.ToString() + full.Substring(2)).ToLowerInvariant() + "\0");
        IntPtr data = Alloc(b.Length, bag);
        Marshal.Copy(b, 0, data, b.Length);
        IntPtr blob = Alloc(16, bag);                        // FWP_BYTE_BLOB: UINT32 size, UINT8* data
        Marshal.WriteInt32(blob, 0, b.Length);
        Marshal.WriteIntPtr(blob, 8, data);
        return blob;
    }

    // dynamic = true: everything added through this handle disappears when the handle closes or the process dies.
    public static IntPtr Open(bool dynamic) {
        if (IntPtr.Size != 8) throw new Exception("64-bit PowerShell required");
        List<IntPtr> bag = new List<IntPtr>();
        try {
            IntPtr s = Alloc(72, bag);                       // FWPM_SESSION0
            Marshal.WriteIntPtr(s, 16, Str("VPN Soft", bag));
            Marshal.WriteInt32(s, 32, dynamic ? 1 : 0);      // FWPM_SESSION_FLAG_DYNAMIC
            IntPtr h;
            Check(FwpmEngineOpen0(null, 10, IntPtr.Zero, s, out h), "FwpmEngineOpen0");
            return h;
        } finally { Free(bag); }
    }
    public static void Close(IntPtr h) { if (h != IntPtr.Zero) FwpmEngineClose0(h); }
    public static void Begin(IntPtr h) { Check(FwpmTransactionBegin0(h, 0), "FwpmTransactionBegin0"); }
    public static void Commit(IntPtr h) { Check(FwpmTransactionCommit0(h), "FwpmTransactionCommit0"); }
    public static void Abort(IntPtr h) { FwpmTransactionAbort0(h); }

    public static void EnsureProvider(IntPtr h, Guid key, string name) {
        List<IntPtr> bag = new List<IntPtr>();
        try {
            IntPtr p = Alloc(64, bag);                       // FWPM_PROVIDER0
            PutGuid(p, 0, key);
            Marshal.WriteIntPtr(p, 16, Str(name, bag));
            Marshal.WriteInt32(p, 32, 1);                    // FWPM_PROVIDER_FLAG_PERSISTENT
            uint r = FwpmProviderAdd0(h, p, IntPtr.Zero);
            if (r != E_ALREADY_EXISTS) Check(r, "FwpmProviderAdd0");
        } finally { Free(bag); }
    }
    public static void EnsureSublayer(IntPtr h, Guid key, Guid provider, string name, ushort weight) {
        List<IntPtr> bag = new List<IntPtr>();
        try {
            IntPtr s = Alloc(72, bag);                       // FWPM_SUBLAYER0
            PutGuid(s, 0, key);
            Marshal.WriteIntPtr(s, 16, Str(name, bag));
            Marshal.WriteInt32(s, 32, 1);                    // FWPM_SUBLAYER_FLAG_PERSISTENT
            Marshal.WriteIntPtr(s, 40, GuidPtr(provider, bag));
            Marshal.WriteInt16(s, 64, unchecked((short)weight));
            uint r = FwpmSubLayerAdd0(h, s, IntPtr.Zero);
            if (r != E_ALREADY_EXISTS) Check(r, "FwpmSubLayerAdd0");
        } finally { Free(bag); }
    }

    // block = true: hard block of everything except loopback for appPath (persistent if asked).
    // block = false: permit (appPath may be null = any program) - used as the dynamic "Guard says OK".
    public static ulong AddFilter(IntPtr h, Guid key, string name, Guid layer, Guid sublayer, Guid provider,
                                  bool persistent, bool block, byte weight, string appPath) {
        if (string.IsNullOrEmpty(appPath)) appPath = null;
        List<IntPtr> bag = new List<IntPtr>();
        IntPtr appId = IntPtr.Zero;
        try {
            int count = (appPath != null ? 1 : 0) + (block ? 1 : 0);
            IntPtr conds = count > 0 ? Alloc(40 * count, bag) : IntPtr.Zero;   // FWPM_FILTER_CONDITION0[]
            int i = 0;
            if (appPath != null) {
                IntPtr idBlob;
                if (System.IO.File.Exists(appPath)) { Check(FwpmGetAppIdFromFileName0(appPath, out appId), "FwpmGetAppIdFromFileName0"); idBlob = appId; }
                else idBlob = AppIdByHand(appPath, bag);     // not installed yet: blocked in advance
                IntPtr c = IntPtr.Add(conds, 40 * i++);
                PutGuid(c, 0, CondAppId);
                Marshal.WriteInt32(c, 16, 0);                // FWP_MATCH_EQUAL
                Marshal.WriteInt32(c, 24, 12);               // FWP_BYTE_BLOB_TYPE
                Marshal.WriteIntPtr(c, 32, idBlob);
            }
            if (block) {
                IntPtr c = IntPtr.Add(conds, 40 * i++);
                PutGuid(c, 0, CondFlags);
                Marshal.WriteInt32(c, 16, 8);                // FWP_MATCH_FLAGS_NONE_SET
                Marshal.WriteInt32(c, 24, 3);                // FWP_UINT32
                Marshal.WriteInt32(c, 32, 1);                // FWP_CONDITION_FLAG_IS_LOOPBACK
            }
            IntPtr f = Alloc(200, bag);                      // FWPM_FILTER0
            PutGuid(f, 0, key);
            Marshal.WriteIntPtr(f, 16, Str(name, bag));
            int flags = (persistent ? 1 : 0) | (block ? 8 : 0);   // PERSISTENT, CLEAR_ACTION_RIGHT
            Marshal.WriteInt32(f, 32, flags);
            Marshal.WriteIntPtr(f, 40, GuidPtr(provider, bag));
            PutGuid(f, 64, layer);
            PutGuid(f, 80, sublayer);
            Marshal.WriteInt32(f, 96, 1);                    // weight: FWP_UINT8
            Marshal.WriteByte(f, 104, weight);
            Marshal.WriteInt32(f, 112, count);
            Marshal.WriteIntPtr(f, 120, conds);
            Marshal.WriteInt32(f, 128, block ? 0x1001 : 0x1002);  // FWP_ACTION_BLOCK / FWP_ACTION_PERMIT
            ulong id;
            Check(FwpmFilterAdd0(h, f, IntPtr.Zero, out id), "FwpmFilterAdd0");
            return id;
        } finally {
            if (appId != IntPtr.Zero) FwpmFreeMemory0(ref appId);
            Free(bag);
        }
    }

    // -1 = no such filter, otherwise the filter flags (1 = persistent)
    public static int FilterFlags(IntPtr h, Guid key) {
        IntPtr f;
        uint r = FwpmFilterGetByKey0(h, ref key, out f);
        if (r == E_FILTER_NOT_FOUND) return -1;
        Check(r, "FwpmFilterGetByKey0");
        int flags = Marshal.ReadInt32(f, 32);
        FwpmFreeMemory0(ref f);
        return flags;
    }
    public static bool DeleteFilter(IntPtr h, Guid key) {
        uint r = FwpmFilterDeleteByKey0(h, ref key);
        if (r == E_FILTER_NOT_FOUND) return false;
        Check(r, "FwpmFilterDeleteByKey0");
        return true;
    }
    public static void DeleteSublayer(IntPtr h, Guid key) {
        uint r = FwpmSubLayerDeleteByKey0(h, ref key);
        if (r != E_SUBLAYER_NOT_FOUND) Check(r, "FwpmSubLayerDeleteByKey0");
    }
    public static void DeleteProvider(IntPtr h, Guid key) {
        uint r = FwpmProviderDeleteByKey0(h, ref key);
        if (r != E_PROVIDER_NOT_FOUND) Check(r, "FwpmProviderDeleteByKey0");
    }
    // Chrome, Edge and Yandex read their policy again when Windows says the computer policy was applied
    [DllImport("userenv.dll", SetLastError = true)] static extern bool RefreshPolicyEx(bool machine, uint options);
    [DllImport("userenv.dll", SetLastError = true)] static extern bool RegisterGPNotification(IntPtr ev, bool machine);
    [DllImport("userenv.dll", SetLastError = true)] static extern bool UnregisterGPNotification(IntPtr ev);
    public static bool RefreshPolicy(int waitMs) {      // true: Windows did say it (the same event the browsers wait for)
        using (System.Threading.AutoResetEvent ev = new System.Threading.AutoResetEvent(false)) {
            IntPtr h = ev.SafeWaitHandle.DangerousGetHandle();
            bool listen = RegisterGPNotification(h, true);
            try { return RefreshPolicyEx(true, 1) && listen && ev.WaitOne(waitMs); }      // 1 = RP_FORCE: without it Windows stays silent
            finally { if (listen) UnregisterGPNotification(h); }
        }
    }

    // Drops the open TCP connections (IPv4, not loopback) of these processes: they see a closed connection and connect again.
    // Returns how many were dropped, or minus the number of those that stayed.
    [DllImport("iphlpapi.dll")] static extern uint GetExtendedTcpTable(IntPtr table, ref int size, bool order, int family, int cls, uint reserved);
    [DllImport("iphlpapi.dll")] static extern uint SetTcpEntry(IntPtr row);
    public static int DropTcp(int[] pids) {
        Dictionary<int, bool> want = new Dictionary<int, bool>();
        foreach (int p in pids) want[p] = true;
        int done = 0, left = 0;
        for (int pass = 0; pass < 3; pass++) {
            left = 0;
            IntPtr buf = IntPtr.Zero;
            try {
                int size = 65536; uint r = 122;
                for (int i = 0; i < 6 && r == 122; i++) {      // ERROR_INSUFFICIENT_BUFFER: the table grew
                    if (buf != IntPtr.Zero) Marshal.FreeHGlobal(buf);
                    size += 16384; buf = Marshal.AllocHGlobal(size);
                    r = GetExtendedTcpTable(buf, ref size, false, 2, 4, 0);      // AF_INET, TCP_TABLE_OWNER_PID_CONNECTIONS
                }
                Check(r, "GetExtendedTcpTable");
                int count = Marshal.ReadInt32(buf, 0);
                for (int i = 0; i < count; i++) {
                    IntPtr row = IntPtr.Add(buf, 4 + 24 * i);      // state, local address and port, remote address and port, process id
                    if (!want.ContainsKey(Marshal.ReadInt32(row, 20)) || (Marshal.ReadInt32(row, 12) & 255) == 127 || Marshal.ReadInt32(row, 0) == 11) continue;
                    Marshal.WriteInt32(row, 0, 12);                // MIB_TCP_STATE_DELETE_TCB
                    if (SetTcpEntry(row) == 0) done++; else left++;
                }
            } finally { if (buf != IntPtr.Zero) Marshal.FreeHGlobal(buf); }
            if (left == 0) break;
        }
        return left == 0 ? done : -left;
    }
    static Guid ReadGuid(IntPtr p, int off) { byte[] b = new byte[16]; Marshal.Copy(IntPtr.Add(p, off), b, 0, 16); return new Guid(b); }
    // all filters of one sublayer as "key|name"
    public static string[] SublayerFilters(IntPtr h, Guid sub) {
        List<string> res = new List<string>();
        IntPtr e;
        Check(FwpmFilterCreateEnumHandle0(h, IntPtr.Zero, out e), "FwpmFilterCreateEnumHandle0");
        try {
            while (true) {
                IntPtr entries; uint got;
                Check(FwpmFilterEnum0(h, e, 1000, out entries, out got), "FwpmFilterEnum0");
                try {
                    for (int i = 0; i < got; i++) {
                        IntPtr f = Marshal.ReadIntPtr(entries, i * IntPtr.Size);
                        if (ReadGuid(f, 80) != sub) continue;
                        IntPtr np = Marshal.ReadIntPtr(f, 16);
                        res.Add(ReadGuid(f, 0).ToString() + "|" + (np == IntPtr.Zero ? "" : Marshal.PtrToStringUni(np)));
                    }
                } finally { if (entries != IntPtr.Zero) FwpmFreeMemory0(ref entries); }
                if (got < 1000) break;
            }
        } finally { FwpmFilterDestroyEnumHandle0(h, e); }
        return res.ToArray();
    }
    // stable filter key for (purpose, exe path, layer)
    public static Guid KeyFor(string purpose, string path, Guid layer) {
        using (System.Security.Cryptography.MD5 md5 = System.Security.Cryptography.MD5.Create()) {
            byte[] b = md5.ComputeHash(System.Text.Encoding.UTF8.GetBytes(purpose + "|" + (path ?? "").ToLowerInvariant() + "|" + layer.ToString()));
            return new Guid(b);
        }
    }
}
'@
function Import-Wfp { if (-not ('VkWfp' -as [type])) { Add-Type -TypeDefinition $WfpCode } }


function Invoke-Exe([string]$exe, [string]$arguments, [int]$waitMs = 30000) {
    $psi = New-Object System.Diagnostics.ProcessStartInfo $exe, $arguments
    $psi.UseShellExecute = $false; $psi.RedirectStandardOutput = $true; $psi.RedirectStandardError = $true; $psi.CreateNoWindow = $true
    $pr = [System.Diagnostics.Process]::Start($psi)
    $out = $pr.StandardOutput.ReadToEndAsync(); $err = $pr.StandardError.ReadToEndAsync()
    try {
        if (!$pr.WaitForExit($waitMs)) {
            try { $pr.Kill() } catch {}
            Write-Journal "      $(Split-Path $exe -Leaf): не ответил за $($waitMs / 1000) с"
            return [pscustomobject]@{ Code=28; Out=''; Err='timeout' }
        }
        if ($pr.ExitCode) { Write-Journal "      $(Split-Path $exe -Leaf): код $($pr.ExitCode) $($err.Result.Trim())" }
        [pscustomobject]@{ Code = $pr.ExitCode; Out = $out.Result.Trim(); Err = ($err.Result.Trim() -replace '\s+', ' ') }
    } finally { $pr.Dispose() }
}

# состояние рабочего запрета (меню запущено с правами администратора)
function Get-WfpState {
    try {
        Import-Wfp
        $h = [VkWfp]::Open($false)
        try {
            $files = (Get-WfpBlocks $h).Count
            $permit = [VkWfp]::FilterFlags($h, [VkWfp]::KeyFor('permit', '', [VkWfp]::LayerConnectV4)) -ge 0
        } finally { [VkWfp]::Close($h) }
        return [pscustomobject]@{ Ok = $true; Files = $files; Permit = $permit; Err = '' }
    } catch { return [pscustomobject]@{ Ok = $false; Files = 0; Permit = $false; Err = (Get-ErrText $_) } }
}
# запрет на файлы программ (меню ставит его до Стража, чтобы запрет был сразу). Файла может ещё не быть - тогда
# запрет ставится заранее, на место, куда программа установится.
function Add-WfpBlocksFor($paths) {
    $paths = @($paths | Where-Object { $_ } | Sort-Object -Unique)
    if (!$paths.Count) { return }
    try {
        Import-Wfp
        $h = [VkWfp]::Open($false)
        $n = 0; $miss = 0; $err = @()
        try {
            Initialize-Wfp $h
            $have = Get-WfpBlocks $h
            foreach ($p in $paths) {
                if ($have.ContainsKey($p)) { continue }
                try { [void](Add-WfpBlock $h $p); $n++; if (-not (Test-Path -LiteralPath $p)) { $miss++ } }
                catch { $err += "$p - $(Get-ErrText $_)" }
            }
        } finally { [VkWfp]::Close($h) }
        if ($n) { Ok "запрет Windows поставлен ещё на $n файлов программ$(if ($miss) { " (из них $miss - заранее: программ там пока нет)" })" }
        foreach ($e in ($err | Select-Object -First 5)) { Bad "запрет Windows не поставился: $e" }
    } catch { Bad "запрет Windows не поставился: $(Get-ErrText $_)" }
}
# файлы программ из списка, которые надо держать под запретом: открытые сейчас, найденные на диске и места установки
function Get-BlockPaths($names) {
    $names = @($names)
    $open = @(Get-Process -ErrorAction SilentlyContinue | Where-Object { $_.Path -and ($never -notcontains $_.Name) -and (Test-Match $_.Path $names) } | ForEach-Object { $_.Path })
    $scan = Get-ScanArgs $names
    $disk = @(Find-ProgramExe $scan[0] $scan[1] | Where-Object { Test-Blockable $_ $names })
    return @(@($open) + @($disk) | Where-Object { $_ } | Sort-Object -Unique)
}
function Remove-WfpAll {
    try {
        Import-Wfp
        for ($try = 1; ; $try++) {
            $h = [VkWfp]::Open($false)
            try {
                foreach ($e in [VkWfp]::SublayerFilters($h, $wfpSub)) { [void][VkWfp]::DeleteFilter($h, [guid]($e.Split('|')[0])) }
                [VkWfp]::DeleteSublayer($h, $wfpSub)
                [VkWfp]::DeleteProvider($h, $wfpProv)
                break
            } catch { if ($try -ge 6) { throw } } finally { [VkWfp]::Close($h) }
            Start-Sleep -Seconds 1      # разрешение остановленного Стража Windows снимает не мгновенно
        }
        Ok 'запрет Windows снят'
    } catch { Bad "запрет Windows не снялся: $(Get-ErrText $_)" }
}

# Проверка сразу после установки, когда программы из списка и так закрыты: на настоящем запрете и Страже.
# Контрольная программа (копия curl с именем из правила) под запретом должна:
# выходить через VPN, когда всё работает; оставаться без связи, если Страж остановлен; без связи, если ProxiFyre остановлен.
function Invoke-DeployCheck {
    Title 'Проверка запрета Windows (программы из списка пока НЕ открывайте)'
    $lines = New-Object System.Collections.Generic.List[string]
    $script:deployFail = 0
    $script:deployWarn = 0
    $check = {
        param($ok, $t)
        if ($null -eq $ok) { Info $t; $m = '??'; $script:deployWarn++ }
        elseif ($ok) { Ok $t; $m = 'OK' } else { Bad $t; $m = '!!'; $script:deployFail++ }
        $lines.Add("$(Get-Date -Format HH:mm:ss.fff) [$m] $t")
    }
    $isIp = { param($s) $s -match '^\d{1,3}(\.\d{1,3}){3}$' }
    $curl = "$env:SystemRoot\System32\curl.exe"
    $dir = Join-Path $env:TEMP $Probe
    $probe = Join-Path $dir "$Probe.exe"
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
    Copy-Item $curl $probe -Force
    Add-WfpBlocksFor @($probe)
    $waitPermit = { param($sec) $u = (Get-Date).AddSeconds($sec); do { if ((Get-WfpState).Permit) { return $true }; Start-Sleep -Milliseconds 500 } while ((Get-Date) -lt $u); return $false }
    # '' = связи нет именно из-за запрета (curl: код 7 за миллисекунды); иначе - что получилось
    $blocked = {
        for ($i = 0; $i -lt 5; $i++) {
            $r = Invoke-Exe $probe '-q -4 -fsS --noproxy * --max-time 10 https://api.ipify.org'
            if (& $isIp $r.Out) { return "УТЕЧКА: вышла с IP $($r.Out)" }
            if ($r.Code -eq 7) { return '' }
            Start-Sleep -Milliseconds 300       # программу мог закрыть Страж до ответа - пробуем ещё
        }
        return "непонятный ответ: код $($r.Code) $($r.Err)"
    }
    try {
      do {
        $first = Wait-ClientReady $probe      # до 4 кругов: сервис проверки адреса может не ответить
        & $check ($first.State -eq 'OK') "1. Начальная проверка. $($first.Detail)"
        if ($first.State -ne 'OK') { break }

        # 1б. Общий VPN компьютера может выходить там же - тогда IP не отличит ProxiFyre от Happ. Отличает остановка клиента:
        # программу ведёт ProxiFyre -> без клиента связи нет; пошла бы через Happ -> IP был бы.
        try {
            Stop-ScheduledTask -TaskName $SgcTask -ErrorAction Stop
            Get-Process sg-client -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
            Start-Sleep -Seconds 1
            if (Get-NetTCPConnection -State Listen -LocalPort $Port -ErrorAction SilentlyContinue) { throw 'Порт остался открыт' }
            $since = Get-Date
            $r = Request-ExitIp $probe $false '' 1
            $until = (Get-Date).AddSeconds(2)
            $ordinary = Request-ExitIp $curl $false '' 1
            if ((Get-Date) -lt $until) { Start-Sleep -Milliseconds 2000 }
            $closed = !(Get-NetTCPConnection -State Listen -LocalPort $Port -ErrorAction SilentlyContinue)
            $refused = $false
            try {
                $logPath = Join-Path (Split-Path (Get-PfConfigPath) -Parent) 'logs\logfile.txt'
                $recent = Get-Content -LiteralPath $logPath -Tail 150 -ErrorAction Stop
                $refused = Test-RecentRefusal $recent $since $until
            } catch {}
            $outcome,$detail = Resolve-StoppedProbe $r $closed ($ordinary.State -eq 'OK') $refused
            $score = if ($outcome -ne 'Unknown') { $outcome -eq 'Denied' }
            & $check $score "1б. $detail"
        } finally {
            if (!(Test-SgClientDisabled)) { Start-ScheduledTask -TaskName $SgcTask -ErrorAction Stop }
        }
        $ready = Wait-ClientReady $probe
        & $check ($ready.State -eq 'OK') "Восстановление после 1б. $($ready.Detail)"
        if ($ready.State -ne 'OK' -or $outcome -eq 'Error') { break }

        Stop-ScheduledTask -TaskName $GuardTask -ErrorAction SilentlyContinue
        $u = (Get-Date).AddSeconds(15)
        while ((Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { $_.CommandLine -like '*ChatGPT-Guard\guard.ps1*' }) -and (Get-Date) -lt $u) { Start-Sleep -Milliseconds 300 }
        Start-Sleep -Milliseconds 500
        $net = (Get-ExitSample $curl $false '').IP
        $x = & $blocked
        & $check (-not $x -and $net) "2. Страж остановлен: контрольная программа без связи, хотя интернет есть ($net) $x"
        Start-ScheduledTask -TaskName $GuardTask
        & $check (& $waitPermit 40) '   Страж снова запущен и выдал разрешение'

        $names = Get-RuleNames
        Set-GuardPause $true
        & sc.exe stop $PfSvc | Out-Null
        $u = (Get-Date).AddSeconds(30)
        while ((Get-Service $PfSvc).Status -ne 'Stopped' -and (Get-Date) -lt $u) { [void](Close-Listed $names); Start-Sleep -Milliseconds 200 }
        if ((Get-Service $PfSvc).Status -eq 'Stopped') {
            $net = (Get-ExitSample $curl $false '').IP
            $x = & $blocked
            & $check (-not $x -and $net) "3. ProxiFyre остановлен: контрольная программа без связи, мимо $ExitName не выходит ($net у остальных) $x"
        } else { & $check $false '3. ProxiFyre не остановился за 30 с - проверка пропущена' }
        [void](Restart-Pf)
        & $check (& $waitPermit 40) '4. ProxiFyre снова работает, Страж выдал разрешение'
        $ready = Wait-ClientReady $probe
        & $check ($ready.State -eq 'OK') "5. Повторная проверка. $($ready.Detail)"
      } while ($false)
    } catch { & $check $false ('ошибка проверки: ' + (Get-ErrText $_)) }
    finally { Set-GuardPause $false }
    Remove-Item $dir -Recurse -Force -ErrorAction SilentlyContinue
    Write-Host ''
    $sum = Get-DeploySummary $script:deployFail $script:deployWarn
    if ($script:deployFail) { Bad $sum } elseif ($script:deployWarn) { Info $sum } else { Ok $sum }
    $lines.Add($sum)
    New-Item -ItemType Directory -Force -Path $TrayDir | Out-Null
    [IO.File]::WriteAllLines((Join-Path $TrayDir 'deploy-check.log'), $lines)
}

function Invoke-WfpTest {
    Title 'Тест системного запрета Windows (на программе-пустышке)'
    Info 'Claude, ChatGPT и другие программы НЕ закрываются, ProxiFyre не перезапускается.'
    Info 'Проверяется настоящий код Стража, но запрет ставится только на пустышку (копия curl) и снимается в конце. Около минуты.'
    New-Item -ItemType Directory -Force -Path $TrayDir | Out-Null
    $log = Join-Path $TrayDir 'wfp-test.log'
    $lines = New-Object System.Collections.Generic.List[string]
    $script:wfpFail = 0
    $say = {
        param($ok, $t)
        if ($null -eq $ok) { Info $t; $m = 'i ' } elseif ($ok) { Ok $t; $m = 'OK' } else { Bad $t; $m = '!!'; $script:wfpFail++ }
        $lines.Add("$(Get-Date -Format HH:mm:ss.fff) [$m] $t")
    }
    $isIp = { param($s) $s -match '^\d{1,3}(\.\d{1,3}){3}$' }
    $curl = "$env:SystemRoot\System32\curl.exe"
    # тестовые ключи: функции запрета (Add-WfpBlock, Get-WfpBlocks...) берут $wfpProv/$wfpSub отсюда, рабочий запрет не трогается
    $prov = [guid]'5b0e7f3a-8c1d-4e52-9a61-3f2d7c4b9e10'
    $sub  = [guid]'5b0e7f3a-8c1d-4e52-9a61-3f2d7c4b9e11'
    $wfpProv = $prov; $wfpSub = $sub
    $dir = Join-Path $env:TEMP 'vk-wfp-test'
    $dummy = Join-Path $dir "$Probe.exe"
    $ready = Join-Path $dir 'permit.ready'
    $glog = Join-Path $dir 'guard-test.log'
    $helper = $null; $dl = $null; $idle = $null; $listener = $null
    $removeTest = {
        Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" -ErrorAction SilentlyContinue |
            Where-Object { $_.CommandLine -like '*vk-wfp-test*guard-test.ps1*' } |
            ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
        for ($try = 1; ; $try++) {
            $h = [VkWfp]::Open($false)
            try {
                foreach ($e in [VkWfp]::SublayerFilters($h, $sub)) { [void][VkWfp]::DeleteFilter($h, [guid]($e.Split('|')[0])) }
                [VkWfp]::DeleteSublayer($h, $sub)
                [VkWfp]::DeleteProvider($h, $prov)
                break
            } catch { if ($try -ge 6) { throw } } finally { [VkWfp]::Close($h) }
            Start-Sleep -Seconds 1     # разрешение убитого Стража Windows снимает не мгновенно
        }
    }
    try {
        Import-Wfp
        $pf = Get-Service $PfSvc -ErrorAction SilentlyContinue
        if (-not $pf -or $pf.Status -ne 'Running') { & $say $false 'ProxiFyre не работает - тест не имеет смысла'; return }
        $r = Get-ClientSample
        if ($r.State -ne 'OK') { & $say $false "Клиент — $($r.Detail). Тест остановлен."; return }

        & $removeTest
        Remove-Item $dir -Recurse -Force -ErrorAction SilentlyContinue
        New-Item -ItemType Directory -Force -Path $dir | Out-Null
        Copy-Item $curl $dummy -Force

        # 1. без запрета пустышку ведёт ProxiFyre
        $r = Get-ExitSample $dummy $false $ExitIp
        $other = (Get-ExitSample $curl $false '').IP
        $how = if (!$other) { 'Сравнение недоступно' } elseif ($other -eq $ExitIp) { 'Обычный curl получил тот же IP' } else { 'IP отличается от обычного curl' }
        if ($r.IP -eq $ExitIp) { & $say $true "1. без запрета: пустышка выходит через $ExitName ($($r.IP)) $how" }
        else { & $say $false "1. без запрета пустышка вышла не через $ExitName ($($r.IP) $($r.Detail)) - тест остановлен"; return }

        # 2. тестовый Страж: тот же код, что в guard.ps1 (кусок «Windows block»), только с тестовыми ключами
        $listener = New-Object System.Net.Sockets.TcpListener ([Net.IPAddress]::Loopback, 0)
        $listener.Start()
        $lp = $listener.LocalEndpoint.Port
        $idle = Start-Process $dummy -ArgumentList "-s -o NUL --max-time 40 http://127.0.0.1:$lp/" -PassThru -WindowStyle Hidden   # висит, сеть не нужна
        Start-Sleep -Milliseconds 700
        $g = $GuardCode.Replace("`r`n", "`n")
        $a = $g.IndexOf('# ---- Windows block (WFP)'); $b = $g.IndexOf("Write-Log 'guard started'")
        if ($a -lt 0 -or $b -lt $a) { & $say $false '2. в коде Стража не найден кусок «Windows block»'; return }
        $text = @'
param([string]$dir, [string]$name, [string]$sub, [string]$prov)
$log = Join-Path $dir 'guard-test.log'
function Write-Log([string]$t) { Add-Content -Path $log -Value "$(Get-Date -Format 'HH:mm:ss.fff') $t" }
'@ + "`n" + $MatchCode + "`n`$wfpCs = @'`n" + $WfpCode + "`n'@`n" + $g.Substring($a, $b - $a) + "`n" + @'
$wfpProv = [guid]$prov; $wfpSub = [guid]$sub
$ready = Join-Path $dir 'permit.ready'
Open-Wfp
if (-not $script:wfpOn) { Set-Content -LiteralPath $ready -Value 'error: Open-Wfp'; exit 1 }
Update-Blocks @($name)
Set-Permit $true ''
if (-not $script:permitOn) { Set-Content -LiteralPath $ready -Value 'error: Set-Permit'; exit 1 }
Set-Content -LiteralPath $ready -Value ('ok|' + $script:blocked.Count)
while ($true) { Start-Sleep -Seconds 1 }
'@
        $hs = Join-Path $dir 'guard-test.ps1'
        [IO.File]::WriteAllText($hs, $text, [Text.Encoding]::ASCII)
        $helper = Start-Process powershell.exe -PassThru -WindowStyle Hidden -ArgumentList @(
            '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$hs`"", '-dir', "`"$dir`"", '-name', $Probe, '-sub', "$sub", '-prov', "$prov")
        $until = (Get-Date).AddSeconds(40)
        while (-not (Test-Path $ready) -and (Get-Date) -lt $until -and -not $helper.HasExited) { Start-Sleep -Milliseconds 200 }
        Start-Sleep -Milliseconds 300
        $st = if (Test-Path $ready) { (Get-Content -LiteralPath $ready -Raw).Trim() } else { 'Страж не ответил' }
        if (-not $st.StartsWith('ok|')) { & $say $false "2. тестовый Страж не запустил запрет: $st"; return }
        $h = [VkWfp]::Open($false)
        try {
            $blocks = Get-WfpBlocks $h
            $fl = @(foreach ($l in (Get-WfpLayers)) { [VkWfp]::FilterFlags($h, [VkWfp]::KeyFor('block', $dummy, $l)) })
            $permit = [VkWfp]::FilterFlags($h, [VkWfp]::KeyFor('permit', '', [VkWfp]::LayerConnectV4)) -ge 0
        } finally { [VkWfp]::Close($h) }
        if ($blocks.ContainsKey($dummy) -and @($fl | Where-Object { $_ -lt 0 -or ($_ -band 1) -eq 0 }).Count -eq 0) {
            & $say $true "2. Страж увидел запущенную пустышку и поставил на её файл постоянный запрет Windows (флаги $($fl -join ','))"
        } else { & $say $false "2. запрета на файл пустышки нет (файлы под запретом: $(@($blocks.Keys) -join '; '); флаги $($fl -join ','))" }
        if ($permit) { & $say $true '3. меню видит разрешение Стража' } else { & $say $false '3. меню не видит разрешение Стража (меню покажет красное, хотя всё работает)' }

        $r = Get-ExitSample $dummy $false $ExitIp
        if ($r.IP -eq $ExitIp) { & $say $true "4. с разрешением Стража: пустышка выходит через $ExitName ($($r.IP))" }
        else { & $say $false "4. с разрешением Стража пустышка не вышла через $ExitName ($($r.IP) $($r.Detail))" }

        # 5. долгая загрузка, во время которой Страж «падает»
        $psi = New-Object System.Diagnostics.ProcessStartInfo $dummy, '-s -o NUL -w "%{size_download}" --limit-rate 100k --max-time 30 --speed-limit 1000 --speed-time 6 "https://speed.cloudflare.com/__down?bytes=5000000"'
        $psi.UseShellExecute = $false; $psi.RedirectStandardOutput = $true; $psi.CreateNoWindow = $true
        $dl = [System.Diagnostics.Process]::Start($psi); $dlText = $dl.StandardOutput.ReadToEndAsync()
        Start-Sleep -Seconds 4
        $t0 = Get-Date
        Stop-Process -Id $helper.Id -Force
        $gone = $null
        for ($i = 0; $i -lt 20; $i++) {
            $r = Invoke-Exe $dummy '-sS --max-time 4 https://api.ipify.org'
            if ($r.Code -eq 7) { $gone = (Get-Date) - $t0; break }
            if ($r.Code -ne 0) { break }
            Start-Sleep -Milliseconds 250
        }
        if ($gone) { & $say $true ("5. Страж убит: Windows сам вернул запрет, пустышка без связи через {0:N1} с ($($r.Err))" -f $gone.TotalSeconds) }
        else { & $say $false "5. Блокировка не подтверждена (curl $($r.Code))" }

        $r = Get-ExitSample $curl $false ''
        if ($r.IP) { & $say $true "6. остальные программы не задеты: обычный curl вышел с IP $($r.IP)" }
        else { & $say $false "6. Обычный curl — $($r.Detail)" }

        $r = Get-ExitSample $dummy $true $ExitIp
        if ($r.IP -eq $ExitIp) { & $say $true "7. под запретом свой ПК доступен: пустышка достаёт до локального клиента -> $ExitName" }
        else { & $say $false "7. под запретом пустышка не достучалась до локального клиента ($($r.IP) $($r.Detail))" }

        if (-not $dl.WaitForExit(40000)) { try { $dl.Kill() } catch {} }
        $size = 0; if ($dlText.Result -match '^\s*(\d+)') { $size = [long]$Matches[1] }
        $secs = ($dl.ExitTime - $dl.StartTime).TotalSeconds
        if ($size -le 0) { & $say $null '8. долгая загрузка не началась - проверка открытых соединений пропущена' }
        elseif ($size -lt 1500000 -and $secs -lt 25) { & $say $true ("8. открытое соединение оборвалось вместе с разрешением (скачано {0:N0} КБ за {1:N0} с)" -f ($size / 1KB), $secs) }
        else { & $say $null ("8. открытое соединение НЕ оборвалось (скачано {0:N0} КБ за {1:N0} с)" -f ($size / 1KB), $secs) }
    } catch {
        & $say $false ('ошибка теста: ' + (Get-ErrText $_))
    } finally {
        foreach ($x in @($helper, $idle)) { if ($x -and -not $x.HasExited) { Stop-Process -Id $x.Id -Force -ErrorAction SilentlyContinue } }
        if ($dl -and -not $dl.HasExited) { try { $dl.Kill() } catch {} }
        if ($listener) { try { $listener.Stop() } catch {} }
        if (Test-Path $glog) { foreach ($l in (Get-Content -LiteralPath $glog)) { $lines.Add("    Страж: $l") } }
        if ('VkWfp' -as [type]) {
            try {
                & $removeTest
                $h = [VkWfp]::Open($false)
                try { $left = @([VkWfp]::SublayerFilters($h, $sub)) } finally { [VkWfp]::Close($h) }
                if ($left.Count) { & $say $false 'тестовый запрет не удалился' } else { & $say $true 'тестовый запрет снят, в Windows ничего не осталось' }
            } catch { & $say $false ('не удалось снять тестовый запрет: ' + (Get-ErrText $_)) }
        }
        Start-Sleep -Milliseconds 300
        Remove-Item $dir -Recurse -Force -ErrorAction SilentlyContinue
        $sum = if ($script:wfpFail -eq 0) { 'ТЕСТ ПРОЙДЕН: запрет Windows вместе с кодом Стража работает.' } else { "ТЕСТ НЕ ПРОЙДЕН: ошибок $($script:wfpFail)." }
        $lines.Add($sum)
        Write-Host ''
        if ($script:wfpFail -eq 0) { Ok $sum } else { Bad $sum }
        [IO.File]::WriteAllLines($log, $lines)
        Info "Результат записан в $log - Claude его прочитает сам."
    }
}

# ---------------------------------------------------------------- сервер выхода: свой по ссылке vless:// или стандартный
# Ссылка как в Happ: vless://ID@адрес:порт?type=..&security=reality|tls&pbk=..&sid=..&sni=..&fp=..&flow=..&path=..#имя
# Из неё собираются настройки клиента на основе sg-client\config.json, а если его нет - New-BaseConfig (порт, правила, блокировки остаются те же).
function New-BaseConfig {      # один вход, один выход, остальное закрыто: домашняя сеть, IPv6, торренты, UDP 443 (сайты уходят на TCP)
    return '{"log":{"loglevel":"warning","access":"none","dnsLog":false},
        "inbounds":[{"tag":"apps-in","listen":"127.0.0.1","port":10818,"protocol":"socks","settings":{"auth":"noauth","udp":true},
            "sniffing":{"enabled":true,"destOverride":["http","tls"],"routeOnly":true}}],
        "outbounds":[{"tag":"exit","protocol":"vless"},{"tag":"block","protocol":"blackhole","settings":{}}],
        "routing":{"domainStrategy":"AsIs","rules":[
            {"type":"field","ip":["0.0.0.0/8","10.0.0.0/8","100.64.0.0/10","127.0.0.0/8","169.254.0.0/16","172.16.0.0/12","192.168.0.0/16","224.0.0.0/4","255.255.255.255/32","::/0"],"outboundTag":"block"},
            {"type":"field","protocol":["bittorrent"],"outboundTag":"block"},
            {"type":"field","network":"udp","port":"443","outboundTag":"block"},
            {"type":"field","inboundTag":["apps-in"],"outboundTag":"exit"}]}}' | ConvertFrom-Json
}
function ConvertTo-ClientConfig([string]$url) {
    if ($url -notmatch '^vless://([^@]+)@(\[[^\]]+\]|[^:/?#\[\]]+):(\d+)/?(?:\?([^#]*))?(?:#(.*))?$') { throw 'это не ссылка вида vless://ID@адрес:порт?...' }
    $id = [Uri]::UnescapeDataString($Matches[1]); $addr = $Matches[2].Trim('[', ']'); $port = [int]$Matches[3]
    $query = $Matches[4]; $label = if ($Matches[5]) { [Uri]::UnescapeDataString($Matches[5]).Trim() } else { '' }
    $q = @{}
    foreach ($kv in ("$query" -split '&')) {
        $i = $kv.IndexOf('=')
        if ($i -gt 0) { $q[$kv.Substring(0, $i)] = [Uri]::UnescapeDataString($kv.Substring($i + 1).Replace('+', ' ')) }
    }
    $net = if ($q['type']) { $q['type'].ToLower() } else { 'tcp' }
    if ($net -eq 'tcp') { $net = 'raw' }
    if ($net -notin 'raw', 'xhttp', 'ws', 'grpc') { throw "тип соединения «$net» не поддерживается (нужен tcp, xhttp, ws или grpc)" }
    $sec = if ($q['security']) { $q['security'].ToLower() } else { 'none' }
    $user = [ordered]@{ id = $id; encryption = 'none' }
    if ($q['flow'] -and $net -eq 'raw') { $user.flow = $q['flow'] }      # flow (vision) только для tcp/raw
    $ss = [ordered]@{ network = $net; security = $sec }
    if ($sec -eq 'reality') {
        if (-not $q['pbk']) { throw 'в ссылке нет pbk (открытый ключ Reality)' }
        $ss.realitySettings = [ordered]@{
            serverName = "$($q['sni'])"; fingerprint = $(if ($q['fp']) { $q['fp'] } else { 'chrome' })
            publicKey = $q['pbk']; shortId = "$($q['sid'])"; spiderX = $(if ($q['spx']) { $q['spx'] } else { '/' }) }
    } elseif ($sec -eq 'tls') {
        $t = [ordered]@{ serverName = $(if ($q['sni']) { $q['sni'] } else { $addr }) }
        if ($q['fp']) { $t.fingerprint = $q['fp'] }
        if ($q['alpn']) { $t.alpn = @($q['alpn'] -split ',') }
        $ss.tlsSettings = $t
    } elseif ($sec -ne 'none') { throw "защита «$sec» не поддерживается (нужна reality или tls)" }
    if ($net -eq 'xhttp') {
        $x = [ordered]@{ path = $(if ($q['path']) { $q['path'] } else { '/' }); mode = $(if ($q['mode']) { $q['mode'] } else { 'auto' }) }
        if ($q['host']) { $x.host = $q['host'] }
        $ss.xhttpSettings = $x
    }
    if ($net -eq 'ws') { $x = [ordered]@{ path = $(if ($q['path']) { $q['path'] } else { '/' }) }; if ($q['host']) { $x.host = $q['host'] }; $ss.wsSettings = $x }
    if ($net -eq 'grpc') { $ss.grpcSettings = [ordered]@{ serviceName = "$($q['serviceName'])" } }
    $file = Join-Path $Root 'sg-client\config.json'
    $base = if (Test-Path -LiteralPath $file) { Get-Content -LiteralPath $file -Raw -Encoding UTF8 | ConvertFrom-Json } else { New-BaseConfig }
    $out = [pscustomobject][ordered]@{ tag = [string]@($base.outbounds | Where-Object { $_.protocol -eq 'vless' })[0].tag; protocol = 'vless'
        settings = [ordered]@{ vnext = @([ordered]@{ address = $addr; port = $port; users = @($user) }) }; streamSettings = $ss }
    $base.outbounds = @($out) + @($base.outbounds | Where-Object { $_.protocol -ne 'vless' })
    return [pscustomobject]@{ Json = ($base | ConvertTo-Json -Depth 30); Label = $label; Address = $addr }
}
# пишет настройки клиента, перезапускает его и возвращает IP выхода (или $null)
function Switch-ClientConfig([string]$json) {
    Stop-ScheduledTask -TaskName $SgcTask -ErrorAction SilentlyContinue
    Get-Process sg-client -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
    Start-Sleep -Milliseconds 500
    [IO.File]::WriteAllText("$SgcData\config.json", $json)
    Enable-ScheduledTask -TaskName $SgcTask -ErrorAction SilentlyContinue | Out-Null      # если его выключил Страж
    Start-ScheduledTask -TaskName $SgcTask
    $r = Wait-ClientReady -expected ''
    if ($r.State -eq 'OK') { return $r.IP }
    Bad $r.Detail
    return $null
}
function Save-Exit([string]$ip, [string]$name) {
    New-Item -ItemType Directory -Force -Path $GuardDir | Out-Null
    [IO.File]::WriteAllText($ExitFile, ([pscustomobject]@{ ip = $ip; name = $name } | ConvertTo-Json))
    $script:ExitIp = $ip; $script:ExitName = $name
}
function Invoke-SetExit {
    Title 'Сервер выхода'
    if (Test-Off) { Info 'VPN Soft выключен. Сначала включите его.'; return }
    if (-not (Get-ScheduledTask -TaskName $SgcTask -ErrorAction SilentlyContinue)) { Bad 'клиент не установлен'; return }
    $custom = Test-Path $CustomCfg
    Info "сейчас: $ExitName ($ExitIp) - $(if ($custom) { 'свой сервер' } else { 'стандартный, из папки sg-client' })"
    Write-Host '  Вставьте ссылку vless://... (в этом окне вставка - правой кнопкой мыши) и нажмите Enter.'
    if ($custom) { Write-Host '  с - вернуть стандартный выход.' }
    Write-Host '  Просто Enter - отмена.'
    $s = Read-Hidden '  Ссылка'
    if (!$s) { return }
    $old = Get-Content "$SgcData\config.json" -Raw -ErrorAction SilentlyContinue
    if ($custom -and $s.ToLower() -in 'с', 'c') {
        Info 'на время смены у программ из списка не будет связи (они не закрываются, мимо выхода не уйдут)'
        Stop-ScheduledTask -TaskName $GuardTask -ErrorAction SilentlyContinue   # иначе Страж выключит клиент: IP выхода сменится
        $ip = Switch-ClientConfig (Get-Content (Join-Path $Root 'sg-client\config.json') -Raw -Encoding UTF8)
        Remove-Item $CustomCfg, $ExitFile -Force -ErrorAction SilentlyContinue
        $script:ExitIp = $StdIp; $script:ExitName = $StdName
        if ($ip -ne $StdIp) { Bad "стандартный выход дал IP $ip, а ждали $StdIp" }
        Install-Guard; Install-Tray; [void](Update-Sites); [void](Test-SgExit)
        return
    }
    try { $cfg = ConvertTo-ClientConfig $s } catch { Bad "ссылка не подошла: $(Get-ErrText $_)"; return }
    $tmp = Join-Path $SgcData 'test-config.json'      # сначала настройки проверяет сам клиент
    [IO.File]::WriteAllText($tmp, $cfg.Json)
    $t = Invoke-Exe "$SgcProg\sg-client.exe" "run -test -c `"$tmp`""
    Remove-Item $tmp -Force -ErrorAction SilentlyContinue
    if ($t.Code -ne 0) { Bad 'клиент не принял эту ссылку'; return }
    Info 'на время смены у программ из списка не будет связи (они не закрываются, мимо выхода не уйдут)'
    Stop-ScheduledTask -TaskName $GuardTask -ErrorAction SilentlyContinue   # иначе Страж выключит клиент: IP выхода сменится
    $ip = Switch-ClientConfig $cfg.Json
    $keep = $false
    if (-not $ip) { Bad "через новый сервер нет связи - возвращаю прежний выход" }
    else {
        $cc = (Invoke-Exe "$env:SystemRoot\System32\curl.exe" "-s --max-time 10 --socks5-hostname 127.0.0.1:$Port https://ipinfo.io/country").Out
        $def = if ($cfg.Label) { $cfg.Label } elseif ($cc) { $cc } else { $ip }
        Ok "через новый сервер выход с IP $ip $(if ($cc) { "(страна $cc)" })"
        $name = (Read-Host "  Как назвать этот выход? (Enter = $def)").Trim()
        if (!$name) { $name = $def }
        $keep = Ask-Yes "  Сохранить выход «$name» ($ip)?"
    }
    if (-not $keep) {
        if ($old) { [void](Switch-ClientConfig $old) }
        Start-ScheduledTask -TaskName $GuardTask
        Info "оставлен прежний выход: $ExitName ($ExitIp)"
        return
    }
    [IO.File]::WriteAllText($CustomCfg, $cfg.Json)
    Save-Exit $ip $name
    Install-Guard
    Install-Tray
    [void](Update-Sites)      # адрес нового сервера попадает в исключения
    if (Test-SgExit) { Ok "выход сменён: программы из списка теперь выходят через $name ($ip)" }
}

# ---------------------------------------------------------------- подменю
function Invoke-AppsMenu {      # остаётся на экране, пока не нажмут просто Enter
    while ($true) {
        try { $selected = Get-SelectedApps } catch { Bad 'Список программ не читается.'; Wait-Menu; return }
        if ($null -eq $selected) { Bad 'Сначала установите VPN Soft.'; Wait-Menu; return }
        $stopped = (Test-Off) -or (Test-SgClientDisabled)
        Show-Page 'Программы и сайты' @($(if ($stopped) { 'VPN Soft выключен: всё, что здесь включено, сейчас без интернета.' } else { "Включённое идёт в интернет только через $ExitName, остальное как обычно." }))
        $do = New-Object System.Collections.ArrayList      # номер строки -> что сделать
        $show = { param($on, $name, $note, $act)
            [void]$do.Add($act)
            $word, $color = if ("$on" -eq 'part') { 'часть', 'Yellow' } elseif ($on) { 'вкл', 'Green' } else { 'выкл', 'Gray' }
            Write-Host ('  {0,2}  ' -f $do.Count) -NoNewline; Write-Host ('{0,-6}' -f $word) -NoNewline -ForegroundColor $color
            Write-Host ('{0,-24}' -f $name) -NoNewline; Write-Host "  $note" -ForegroundColor DarkGray }
        $gone = (Get-WebState) -in 'old', 'browser' -and (Get-YtState) -eq 'off' -and (Get-SiteState).State -in 'old', 'none'      # настройки сайтов убраны в меню или кем-то другим
        $rows = @(Get-AppRows $selected)
        $draw = { param($r)
            $on = if ($gone -and (Test-SiteOnly $r.Members)) { $false } elseif ($r.Active) { $true } elseif ($r.Included.Count) { 'part' } else { $false }
            $note = if ("$on" -eq 'part') { "сейчас только $($r.Included -join ', ')" } elseif ("$($r.Members[0])".StartsWith($OwnMark)) { 'добавлен вами, номер уберёт его' } else { '' }
            & $show $on $r.Label $note $(if ($gone -and $r.Active -and !$on) { ,@('sites', $true) } else { ,@('app', $r) }) }
        Write-Host '  ПРОГРАММЫ вместе с их сайтами' -ForegroundColor Cyan
        foreach ($r in $rows) { if (!(Test-SiteOnly $r.Members)) { & $draw $r } }
        if (Test-DirectHere) { $d = (Get-DirectState) -eq 'on'; & $show $d $DirectApp $(if ($d) { 'напрямую, мимо VPN' } else { 'как весь компьютер' }) @('direct', !$d) }
        Write-Host ''
        Write-Host '  ТОЛЬКО САЙТЫ' -ForegroundColor Cyan
        if ($gone) { Write-Host '  Настройки сайтов убраны, сайты идут как весь компьютер. Номер любого сайта вернёт их все.' -ForegroundColor Yellow }
        $y = (Read-YtFile).on -and !$gone
        & $show $y 'YouTube' $(if ($y -and (Get-YtState) -eq 'foreign') { 'в Chrome или Edge мешает чужая настройка прокси' }) @('youtube', !$y)
        foreach ($r in $rows) { if (Test-SiteOnly $r.Members) { & $draw $r } }
        Write-Host ''
        Show-Item '0' $(if ($stopped) { 'Включить всё' } else { 'Выключить всё' }) $(if (!$stopped) { 'программы и сайты из списка останутся без интернета, но не закроются' })
        Write-Host ''
        Write-Host '  Закроется только программа, которую переключаете. У остальных связь пропадёт на 5-10 секунд.' -ForegroundColor DarkGray
        $a = (Read-Host '  Номер, чтобы включить или выключить (просто Enter - назад)').Trim()
        if (!$a) { return }
        $index = 0
        if (![int]::TryParse($a, [ref]$index) -or $index -lt 0 -or $index -gt $do.Count) { continue }
        if (!$index) { if (@(Set-Power $stopped)[-1] -eq $true) { return }; Wait-Menu; continue }      # получилось - видно в строке состояния
        $what, $x = $do[$index - 1]
        switch ($what) {
            'direct' { Set-DirectApp $x }
            'youtube' { Set-Youtube $x }
            'sites' { if (Update-Sites) { Ok "Сайты из списка снова идут через $ExitName." } }
            'app' { if ($x.Active) { Invoke-RemoveApp $x.Members } else { Invoke-AddApp $x.Members } }
        }
        Write-Host ''; [void](Read-Host 'Enter - к списку')
    }
}
# ---------------------------------------------------------------- выключить и включить
# Выключено: клиент остановлен, а Страж не даёт разрешения Windows. Программы открыты, но без интернета, сайты из списка не открываются.
# Метка и выключенная задача клиента переживают перезагрузку. Прямого выхода это не касается: у него свой клиент.
function Set-Power([bool]$on) {      # $true - получилось; без вопроса: действие обратимое
    Title $(if ($on) { 'Включить' } else { 'Выключить' })
    $knows = (Get-InstalledBuild) -ge 9      # Страж прежних сборок метки не знает, тогда связь закрывает остановленный клиент
    if (!$on) {
        [IO.File]::WriteAllText($OffFile, '')
        Stop-SgClient
        $until = (Get-Date).AddSeconds(15)
        do { Start-Sleep -Milliseconds 300; $w = Get-WfpState; $open = (Test-Port $Port) -or ($knows -and $w.Permit) } while ($open -and (Get-Date) -lt $until)
        if ($open) { Bad 'Выключилось не полностью: клиент или разрешение Windows ещё действует. Повторите.' }
        else { Ok 'Выключено. Программы и сайты из списка без интернета.'; return $true }
        return
    }
    if ((Get-ScheduledTask -TaskName $GuardTask -ErrorAction SilentlyContinue).State -ne 'Running') { Start-ScheduledTask -TaskName $GuardTask -ErrorAction SilentlyContinue }
    Enable-ScheduledTask -TaskName $SgcTask -ErrorAction SilentlyContinue | Out-Null
    Start-ScheduledTask -TaskName $SgcTask -ErrorAction SilentlyContinue
    $r = Wait-ClientReady
    if ($r.State -eq 'Mismatch' -or !(Test-ClientListener)) {
        Stop-SgClient      # метка остаётся: программы по-прежнему без связи
        Bad "Не включилось: $(if ($r.State -eq 'Mismatch') { 'выход идёт не через ваш сервер' } else { $r.Detail }). Программы из списка остаются без интернета."
        return
    }
    Remove-Item -LiteralPath $OffFile -Force -ErrorAction SilentlyContinue
    $until = (Get-Date).AddSeconds(15)
    do { Start-Sleep -Milliseconds 300; $w = Get-WfpState } while ($w.Ok -and !$w.Permit -and (Get-Date) -lt $until)
    if ($r.State -eq 'OK' -and $w.Permit) { Ok "Включено, выход: $ExitName."; return $true }
    elseif ($w.Permit) { Info 'Включено, но выход пока не подтверждён. Подождите минуту.' }
    else { Bad 'Клиент включён, но Страж не дал разрешения: программы из списка без интернета. Поставьте VPN Soft заново (1, затем 1).' }
}

# ---------------------------------------------------------------- обновление с GitHub
# version.json на странице: info - описание (номер, имя, SHA-256 и состав архива) и sig - его подпись ключом автора (RSA, SHA-256), всё в Base64.
# Они в одном файле, а в имени архива есть номер: страница отдаёт файлы с задержкой, и разные версии не должны смешаться.
# Имена файлов и адрес архива из интернета не берутся, пока подпись не сошлась. Любое несовпадение - ничего не меняется.
$UpdateNames = '^(Запустить VPN Soft\.cmd|files/(?!\.)[^/\\:*?"<>|]{1,80}\.(ps1|cmd|txt))$'
function Receive-File([string]$url, [int]$max, [int]$sec, [int]$port) {      # байты или $null: сначала обычным путём, потом через клиент
    $tmp = [IO.Path]::GetTempFileName()
    try {
        foreach ($way in @('--noproxy', '*'), @('--socks5-hostname', "127.0.0.1:$port")) {
            & "$env:SystemRoot\System32\curl.exe" -q -fsL --proto '=https' --proto-redir '=https' --max-time $sec --max-filesize $max @way -o $tmp $url
            if ($LASTEXITCODE -eq 0 -and (Get-Item -LiteralPath $tmp).Length -in 1..$max) { return ,[IO.File]::ReadAllBytes($tmp) }
        }
        return $null
    } finally { Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue }
}
function Assert-Signed([byte[]]$json, [byte[]]$sig, [string]$key) {      # подпись автора; не сошлась - ошибка
    $rsa = New-Object Security.Cryptography.RSACryptoServiceProvider
    try {
        $rsa.PersistKeyInCsp = $false
        $rsa.FromXmlString($key)
        if ($rsa.KeySize -lt 3072) { throw 'слабый ключ' }
        try { $raw = [Convert]::FromBase64String([Text.Encoding]::ASCII.GetString($sig).Trim()) } catch { throw 'подпись не читается' }
        if (!$rsa.VerifyData($json, 'SHA256', $raw)) { throw 'подпись не сошлась' }
    } finally { $rsa.Dispose() }
}
function Read-UpdateInfo([byte[]]$json, [byte[]]$sig, [string]$key, [string]$allowed) {      # проверенное описание выпуска; не сошлось - ошибка
    Assert-Signed $json $sig $key
    $j = [Text.Encoding]::UTF8.GetString($json) | ConvertFrom-Json
    $files = @($j.files | ForEach-Object { [string]$_ })
    if ("$($j.build)" -notmatch '^\d{1,6}$' -or "$($j.sha256)" -notmatch '^[0-9A-Fa-f]{64}$' -or !$files.Count -or 'files/VPN Soft.ps1' -notin $files) { throw 'описание выпуска неполное' }
    if (@($files | Where-Object { $_ -notmatch $allowed }).Count -or @($files | Sort-Object -Unique).Count -ne $files.Count) { throw 'в выпуске лишние файлы' }
    if ("$($j.file)" -cne "VPN-Soft-$($j.build).zip") { throw 'имя архива не то' }
    return [pscustomobject]@{ Build = [int]$j.build; File = [string]$j.file; Sha = ([string]$j.sha256).ToUpper(); Files = $files }
}
function Test-Online([string]$url, [int]$port) {
    foreach ($way in @('--noproxy', '*'), @('--socks5-hostname', "127.0.0.1:$port")) {
        & "$env:SystemRoot\System32\curl.exe" -q -fsLI --proto '=https' --proto-redir '=https' --max-time 5 @way -o NUL $url
        if ($LASTEXITCODE -eq 0) { return $true }
    }
    return $false
}
function Get-Release([string]$repo, [string]$key, [int]$port, [string]$allowed) {      # $null - нет связи; иначе проверенное описание
    $at = "https://raw.githubusercontent.com/$repo/main"
    $raw = Receive-File "$at/version.json" 32768 5 $port
    if (!$raw) { return $null }
    try { $j = [Text.Encoding]::UTF8.GetString($raw) | ConvertFrom-Json; $json = [Convert]::FromBase64String([string]$j.info) } catch { throw 'описание выпуска не читается' }
    $info = Read-UpdateInfo $json ([Text.Encoding]::ASCII.GetBytes([string]$j.sig)) $key $allowed
    if (!(Test-Online "$at/download/$($info.File)" $port)) { throw 'новая версия ещё выкладывается' }
    return $info
}
function Start-ReleaseCheck {      # в фоне: меню не ждёт
    if (!$Repo -or !$UpdateKey) { return $null }
    $code = (@('Receive-File', 'Test-Online', 'Assert-Signed', 'Read-UpdateInfo', 'Get-Release', 'Read-List', 'Get-List') | ForEach-Object { "function $_ {" + (Get-Item "function:$_").Definition + '}' }) -join "`n"
    $ps = [powershell]::Create()
    [void]$ps.AddScript('param($repo, $key, $port, $allowed)' + "`n$code`n`$b = 0; try { `$b = [int](Get-Release `$repo `$key `$port `$allowed).Build } catch {}; `$l = `$null; try { `$l = Get-List `$repo `$key `$port } catch {}; [pscustomobject]@{ Build = `$b; List = `$l }").AddArgument($Repo).AddArgument($UpdateKey).AddArgument($Port).AddArgument($UpdateNames)
    return @{ Ps = $ps; Ar = $ps.BeginInvoke() }
}
function Complete-ReleaseCheck($job) {      # номер выпуска или 0; ошибки не показываются: строки о новой версии просто нет
    try { $r = @($job.Ps.EndInvoke($job.Ar)) | Select-Object -Last 1; $script:newList = $r.List; return [int]$r.Build } catch { return 0 } finally { $job.Ps.Dispose() }
}
function Read-UpdateZip([byte[]]$zip, $info) {      # имя -> байты; состав архива должен точно совпасть с подписанным
    if ((Get-BytesSha $zip) -ne $info.Sha) { throw 'архив не тот: не совпала контрольная сумма' }
    Add-Type -AssemblyName System.IO.Compression
    $z = New-Object IO.Compression.ZipArchive (New-Object IO.MemoryStream (,$zip)), ([IO.Compression.ZipArchiveMode]::Read)
    $out = [ordered]@{}
    try {
        foreach ($e in $z.Entries) {
            if ($e.FullName -cnotin $info.Files -or $out.Contains($e.FullName) -or $e.Length -gt 60MB) { throw 'в архиве не те файлы' }
            $m = New-Object IO.MemoryStream; $st = $e.Open()
            try { $st.CopyTo($m) } finally { $st.Dispose() }
            $out[$e.FullName] = $m.ToArray()
        }
    } finally { $z.Dispose() }
    if ($out.Count -ne $info.Files.Count) { throw 'в архиве не те файлы' }
    if ([Text.Encoding]::UTF8.GetString($out['files/VPN Soft.ps1']) -notmatch "(?m)^\`$Num\s+= $($info.Build)\s*$") { throw 'номер внутри программы другой' }
    return $out
}
function Save-CurrentFiles($names) {      # прежние файлы - в «Прежняя сборка N.zip»; повтор после обрыва готовый архив не портит
    Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
    $top = Split-Path $Root -Parent
    $zip = Join-Path $Root "Прежняя сборка $Num.zip"
    if (Test-Path -LiteralPath $zip) { return }
    $new = "$zip.new"
    if (Test-Path -LiteralPath $new) { Remove-Item -LiteralPath $new -Force -ErrorAction Stop }
    $z = [IO.Compression.ZipFile]::Open($new, 'Create')
    try { foreach ($n in $names) { $p = Join-Path $top $n; if (Test-Path -LiteralPath $p) { [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($z, $p, $n) } } } finally { $z.Dispose() }
    [IO.File]::Move($new, $zip)
}
function Write-UpdateFiles($files) {      # сначала все новые файлы рядом, потом замена; сама программа - последней. Ошибка - всё возвращается
    $top = Split-Path $Root -Parent
    $order = @($files.Keys | Where-Object { $_ -ne 'files/VPN Soft.ps1' }) + 'files/VPN Soft.ps1'
    $old = @{}; $done = @()
    try {
        foreach ($n in $order) {
            $p = Join-Path $top $n
            if (Test-Path -LiteralPath $p) { $old[$n] = [IO.File]::ReadAllBytes($p) }
            [IO.File]::WriteAllBytes("$p.new", $files[$n])
            if ((Get-Sha "$p.new") -ne (Get-BytesSha $files[$n])) { throw "не записался $n" }
        }
        foreach ($n in $order) {
            $p = Join-Path $top $n
            $done += $n
            Move-Item -LiteralPath "$p.new" $p -Force -ErrorAction Stop
        }
    } catch {
        $why = Get-ErrText $_
        foreach ($n in $done) { $p = Join-Path $top $n; try { if ($old.ContainsKey($n)) { [IO.File]::WriteAllBytes($p, $old[$n]) } else { [IO.File]::Delete($p) } } catch { $why += "; не вернулся $n" } }
        throw $why
    } finally { foreach ($n in $order) { Remove-Item -LiteralPath (Join-Path $top "$n.new") -Force -ErrorAction SilentlyContinue } }
}
function Start-NewInstaller { Start-Process powershell.exe -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$(Join-Path $Root 'VPN Soft.ps1')`" -Install" }
function Invoke-Update {      # $true - файлы заменены, установка идёт в новом окне
    Title 'Обновление'
    $extra = Get-InstallApps
    Info "Закроются: $(Get-AppText $extra). Займёт 3-5 минут."      # без вопроса: предупреждение стоит в строке меню
    try {
        $info = Get-Release $Repo $UpdateKey $Port $UpdateNames
        if (!$info) { throw 'нет связи с GitHub' }
        if ($info.Build -le $Num -or $info.Build -le (Get-InstalledBuild)) { throw 'версия в интернете не новее этой' }
        $zip = Receive-File "https://raw.githubusercontent.com/$Repo/main/download/$($info.File)" 60MB 180 $Port
        if (!$zip) { throw 'архив не скачался' }
        $files = Read-UpdateZip $zip $info
        Save-CurrentFiles $info.Files
        Write-UpdateFiles $files
    } catch { Bad "Обновление не поставлено: $(Get-ErrText $_). Ничего не изменилось."; return $false }
    Ok "Сборка $($info.Build) скачана и проверена. Установка продолжится в новом окне."
    Start-NewInstaller
    return $true
}

# ---------------------------------------------------------------- список программ и сайтов со страницы
# list.json устроен как version.json: info - описание (list - номер, need - с какой сборки понятен, apps - записи) и sig - подпись того же автора.
# Запись: name, masks (части пути; нет их - это только сайт), known (обычные места в профиле), sites, voice, human. Имя уже есть здесь -
# запись дополняет его. Имена со страницы в путях не ищутся, только masks. Убирать запись из списка нельзя: у кого программа стоит, для
# того она стала бы чужим именем.
function Read-List([byte[]]$raw, [string]$key) {      # проверенный список; одна непонятная запись - ошибка, и действует прежний
    try { $j = [Text.Encoding]::UTF8.GetString($raw) | ConvertFrom-Json; $json = [Convert]::FromBase64String([string]$j.info) } catch { throw 'список не читается' }
    Assert-Signed $json ([Text.Encoding]::ASCII.GetBytes([string]$j.sig)) $key
    $l = [Text.Encoding]::UTF8.GetString($json) | ConvertFrom-Json
    if ("$($l.list)" -notmatch '^\d{1,6}$' -or "$($l.need)" -notmatch '^\d{1,6}$') { throw 'список неполный' }
    $wide = 'windows', 'system32', 'syswow64', 'program files', 'program files (x86)', 'windowsapps', 'programdata', 'users', 'appdata', 'local', 'roaming', 'programs', 'downloads', 'desktop', 'documents', 'microsoft', 'temp', 'google', 'bin'
    $apps = @(foreach ($a in @($l.apps | Where-Object { $_ })) {
        $x = [pscustomobject]@{ Name = [string]$a.name; Human = $a.human -eq $true; Masks = @(); Known = @(); Sites = @(); Voice = @() }
        foreach ($f in 'Masks', 'Known', 'Sites', 'Voice') { $x.$f = @($a.$f | Where-Object { $_ } | ForEach-Object { [string]$_ }) }
        if ($x.Name -notmatch '^[A-Za-z0-9][A-Za-z0-9 .+-]{2,38}[A-Za-z0-9+]$') { throw "имя в списке не то: $($x.Name)" }
        foreach ($m in $x.Masks) { if ($m -notmatch '^\\[^/:*?"<>|]{4,120}$' -or $m.Trim('\').Length -lt 4 -or $m.Trim('\') -in $wide) { throw "папка в списке не та: $m" } }
        foreach ($k in $x.Known) { if ($k -notmatch '^(AppData|\.local)\\[^/:*?"<>|]{4,200}\.exe$') { throw "место программы в списке не то: $k" } }
        foreach ($d in $x.Sites + $x.Voice) { if ($d -cnotmatch '^([a-z0-9-]{1,63}\.)+[a-z0-9-]{2,63}$' -or $d -match '^[\d.]+$') { throw "сайт в списке не тот: $d" } }
        if (!$x.Masks.Count -and !$x.Sites.Count) { throw "пустая запись в списке: $($x.Name)" }
        $x
    })
    return [pscustomobject]@{ List = [int]$l.list; Need = [int]$l.need; Apps = $apps; Raw = $raw }
}
function Get-List([string]$repo, [string]$key, [int]$port) {      # $null - нет связи или списка на странице
    $raw = Receive-File "https://raw.githubusercontent.com/$repo/main/list.json" 65536 5 $port
    if ($raw) { return Read-List $raw $key }
}
function Import-List($l) {      # записи списка - в таблицы программы и в выписку для Стража
    if (@($l.Apps | Where-Object { $_.Name -in ($Forbidden + $Browsers + $DirectApp) }).Count) { throw 'в списке служебное имя' }
    $join = { param($a, $b) return ,@(@($a) + @($b) | Where-Object { $_ } | Select-Object -Unique) }
    $text = @($l.Apps | Where-Object { $_.Name -notin $BaseApps } | ForEach-Object { $_.Name }) + @($l.Apps | ForEach-Object { $_.Known } | Where-Object { $_ })
    New-Item -ItemType Directory -Force -Path $GuardDir -ErrorAction Stop | Out-Null
    [IO.File]::WriteAllLines($ListGuard, [string[]]$text, (New-Object Text.UTF8Encoding $false))      # раньше правила: Страж не должен искать имя в путях
    foreach ($a in $l.Apps) {
        $n = @($DefaultApps -eq $a.Name)[0]
        if (!$n) {
            $n = $a.Name
            $script:AppGroups += ,@($n); $script:DefaultApps += $n; $script:NewApps += $n; $script:PlainApps += $n
            if (!$a.Masks.Count) { $script:SiteOnly += $n }
        } elseif ($a.Masks.Count) { $script:SiteOnly = @($SiteOnly | Where-Object { $_ -ne $n }) }
        if ($a.Masks.Count) { $AppMasks[$n] = & $join $AppMasks[$n] $a.Masks }
        if ($a.Sites.Count) { $SiteDomains[$n] = & $join $SiteDomains[$n] $a.Sites }
        if ($a.Voice.Count) { $VoicePages[$n] = & $join $VoicePages[$n] $a.Voice }
        if ($a.Human -and $n -notin $HumanApps) { $script:HumanApps += $n }
    }
    $script:AllMasks = @($AppMasks.Values | ForEach-Object { $_ } | Select-Object -Unique)
    $script:ListNum = $l.List
    Update-ListData
}
function Save-List($l) { Import-List $l; [IO.File]::WriteAllBytes("$ListFile.new", $l.Raw); Move-Item -LiteralPath "$ListFile.new" $ListFile -Force -ErrorAction Stop }
function Sync-List {      # установка: новое в списке ставится сразу. Нет связи - позже предложит меню
    if (!$Repo -or !$UpdateKey) { return }
    try { $l = Get-List $Repo $UpdateKey $Port; if ($l -and $l.List -gt $ListNum -and $l.Need -le $Num) { Save-List $l } } catch { Info "Новый список программ не взят: $(Get-ErrText $_)" }
}
function Get-ListNews($l) {      # что в списке нового для этого компьютера: имена и перезапустится ли ProxiFyre. $null - ничего
    if (!$l -or $l.List -le $ListNum -or $l.Need -gt $Num) { return $null }
    $sel = @(try { Get-SelectedApps | ForEach-Object { $_ } } catch {})
    $new = @($l.Apps | Where-Object { $_.Name -notin $DefaultApps })
    $old = @($l.Apps | Where-Object { $_.Name -in $sel -and $_.Name -in $DefaultApps })
    $masks = @($new | ForEach-Object { $_.Masks }) + @($old | ForEach-Object { $_.Masks } | Where-Object { $_ -notin $AllMasks })
    $sites = @(foreach ($a in $old) { @($a.Sites | Where-Object { $_ -notin $SiteDomains[$a.Name] }) + @($a.Voice | Where-Object { $_ -notin $VoicePages[$a.Name] }) })
    if (!$new.Count -and !$masks.Count -and !$sites.Count) { return $null }
    return @{ Names = @($new | ForEach-Object { $_.Name }); Close = [bool]$masks.Count }
}
function Invoke-UpdateList($l) {
    Title 'Новое в списке'
    try {
        $was = @(Get-SelectedApps | ForEach-Object { $_ })
        Save-List $l
        $apps = Get-InstallApps
        $new = @($apps | Where-Object { $_ -notin $was })
        if (!(Set-Apps $apps $new)) { return $false }
    } catch { Bad "Не добавлено: $(Get-ErrText $_). Повторить можно в меню, 1."; return $false }
    Ok "$(if ($new.Count) { "Добавлено: $($new -join ', ')" } else { 'Список обновлён' })."
    return $true
}

# ---------------------------------------------------------------- меню
function Get-StateLine($s) {      # одна строка: цвет и текст
    if (!$s.Pf -and !$s.Guard -and !$s.ClientTask) { return @('Yellow', 'Не установлено') }
    if ($s.Off) { return @('Yellow', 'Выключено. Программы и сайты из списка без интернета. Включить: нажмите 2, потом 0') }
    if ($s.ClientTask -eq 'Disabled') { return @('Red', 'Остановлено: выход шёл не через ваш сервер') }
    $rows = @(foreach ($k in @('pf', 'client', 'guard', 'wfp', 'exit') + $(if ($s.Direct -eq 'on') { 'direct' }) + $(if ($s.WebOn) { 'web' })) { if ($k) { ,(Get-StatusRow $k $s) } })
    $bad = @($rows | Where-Object { $_[1] -eq 'Red' } | ForEach-Object { $_[0] })
    if ($bad.Count) { return @('Red', "Не работает: $($bad -join ', ')") }
    if ($s.Exit -eq 'Pending') { return @('Yellow', 'Запущено, проверяю выход...') }
    $unsure = @($rows | Where-Object { $_[1] -eq 'Yellow' } | ForEach-Object { $_[0] })
    if ($unsure.Count) { return @('Yellow', "Запущено, не подтверждено: $($unsure -join ', ')") }
    return @('Green', "Работает. Программы и сайты из списка идут через $ExitName")
}
function Get-NewBuild([int]$installed, [int]$remote) {      # о какой новой версии сказать: из интернета или уже лежащей в папке
    if ($remote -gt $Num -and $remote -gt $installed) { return $remote }
    if ($installed -ne 0 -and $installed -lt $Num) { return $Num }
    return 0
}
function Get-MenuLines($s, [int]$installed, [int]$remote, $news) {      # строки: цвет, текст, пояснение серым
    $color, $text = Get-StateLine $s
    $new = Get-NewBuild $installed $remote
    $item = { param($key, $name, $note) ,@('White', ('  {0}  {1,-28}' -f $key, $name), "  $note") }
    ,@('Cyan', "  VPN SOFT, сборка $(if ($installed -gt 0) { $installed } else { $Num })")
    ,@($color, "  $text")
    if ($color -eq 'Red' -and $installed -and !$new) { ,@('Gray', "  Подождите минуту. Не прошло - нажмите $(if ($news) { 0 } else { 1 }), потом 1 «Поставить заново»") }
    if ($new -and $installed) { ,@('Yellow', "  Вышла новая сборка $new") }
    elseif ($news -and $installed) { ,@('Yellow', "  $(if ($news.Names.Count) { "Новое в списке: $($news.Names -join ', ')" } else { 'Список программ и сайтов обновился' })") }
    ,@('Gray', '')
    $busy = !$installed -or $new -or $news      # место 1 занято
    if (!$installed) { & $item 1 'Установить' 'понадобится ваша ссылка доступа, 2-4 минуты' }
    elseif ($new) { & $item 1 'Обновить' 'закроет программы из списка, 3-5 минут' }
    elseif ($news) { & $item 1 $(if ($news.Names.Count) { 'Добавить новое' } else { 'Обновить список' }) $(if ($news.Close) { 'у программ из списка связь пропадёт на 5-10 секунд' } else { 'сразу, ничего не закроется' }) }
    else { & $item 1 'Установка и удаление' 'поставить заново, вернуть прежнюю сборку, удалить' }
    if ($installed) {
        & $item 2 'Программы и сайты' 'посмотреть список, включить или выключить'
        & $item 3 'Добавить сайт или программу' 'сайт просто по его адресу'
    }
    & $item 4 'Выход' $(if ($installed) { 'VPN Soft продолжит работать' })
    if ($busy) { & $item 0 'Установка и удаление' 'проверить, вернуть прежнюю сборку, удалить' }
    ,@('Gray', '')
    ,@('DarkGray', '  Нажмите цифру.')
}
function Start-ExitProbe([int]$try) {      # выход проверяется в фоне
    $url = @('https://api.ipify.org', 'https://checkip.amazonaws.com/')[$try - 1]
    $psi = New-Object Diagnostics.ProcessStartInfo "$env:SystemRoot\System32\curl.exe", "-q -4 -fs --max-filesize 128 --max-time 12 --noproxy localhost --socks5-hostname 127.0.0.1:$Port $url"
    $psi.UseShellExecute = $false; $psi.RedirectStandardOutput = $true; $psi.CreateNoWindow = $true
    try { return @{ P = [Diagnostics.Process]::Start($psi); Try = $try } } catch { return $null }
}
function Read-Choice([scriptblock]$changed) {      # нажатая клавиша; 'redraw' - в фоне что-то узнали
    if ([Console]::IsInputRedirected) { return "$(Read-Host)".Trim() }
    while ($true) {
        if ([Console]::KeyAvailable) {
            $k = [Console]::ReadKey($true)
            if ($k.Key -eq 'Enter' -or $k.Key -eq 'Escape') { return '' }
            if ($k.KeyChar -match '^[0-9]$') { return "$($k.KeyChar)" }
        }
        if (& $changed) { return 'redraw' }
        Start-Sleep -Milliseconds 100
    }
}
function Invoke-SetupMenu {
    $way = Get-RollbackWay
    $here = [bool](Get-InstalledBuild)
    Show-Page 'Установка и удаление' @()
    Show-Item '1' $(if ($here) { 'Поставить заново' } else { 'Установить' }) $(if ($here) { 'если что-то не работает: закроет программы из списка, 2-4 минуты' })
    if ($way -is [int]) { Show-Item '2' "Вернуть сборку $way" 'закроет программы из списка, список останется' }
    if ($here) {
        Show-Item '3' 'Проверить' 'подробно покажет, что работает, а что нет'
        Show-Item '4' 'Удалить VPN Soft' 'программы из списка пойдут как весь компьютер'
        Show-Item '5' 'Настройки' 'свой сервер, значок у часов, проверки защиты'
    }
    Write-Host '  Enter  назад' -ForegroundColor DarkGray
    $c = Read-Choice { $false }
    if ($c -eq '1') { Invoke-InstallAll; Wait-Menu }
    elseif ($c -eq '2' -and $way -is [int]) { Invoke-RollbackBuild $way; Wait-Menu }
    elseif (!$here) { return }
    elseif ($c -eq '3') { Invoke-Check; Wait-Menu }
    elseif ($c -eq '4') { Invoke-UninstallAll; Wait-Menu }
    elseif ($c -eq '5') { Invoke-ExtraMenu }
}
function Invoke-ExtraMenu {
    $old = $OldName -and (Test-Path "$PrevDir\done.txt")
    Show-Page 'Настройки' @()
    Show-Item '1' 'Свой сервер' 'выходить через другой сервер по ссылке vless://'
    Show-Item '2' 'Перезапустить значок' 'если его нет у часов'
    Show-Item '3' 'Убрать настройки сайтов' 'сайты пойдут как весь компьютер, программы останутся'
    Show-Item '4' 'Проверить обрыв' 'программы из списка на минуту останутся без связи'
    Show-Item '5' 'Проверить запрет' 'не выпустит ли Windows программу мимо VPN, ничего не закрывает'
    if ($old) { Show-Item '6' 'Вернуть самую первую' 'версия, которая стояла до VPN Soft' }
    Write-Host '  Enter  назад' -ForegroundColor DarkGray
    switch (Read-Choice { $false }) {
        '1' { Invoke-SetExit; Wait-Menu }
        '2' { Title 'Значок у часов'; Install-Tray; Wait-Menu }
        '3' { Title 'Настройки сайтов'; if (Remove-Sites) { Ok 'Убраны. Вернуть: 1, потом 1 «Поставить заново».' }; Wait-Menu }
        '4' { Invoke-KillTest; Wait-Menu }
        '5' { Invoke-WfpTest; Wait-Menu }
        '6' { if ($old) { Invoke-Rollback; Wait-Menu } }
    }
}

# Список со страницы, который уже взят на этом компьютере. Не читается - действует свой, а меню предложит взять его снова.
try { if (Test-Path -LiteralPath $ListFile) { $l = Read-List ([IO.File]::ReadAllBytes($ListFile)) $UpdateKey; if ($l.Need -le $Num) { Import-List $l } } }
catch { Write-Journal "список со страницы не прочитан: $(Get-ErrText $_)" }
try { Import-OwnSites (Get-RuleNames) } catch {}      # сайты, которые добавил пользователь

# Пока установлена версия под прежним именем, проверки идут с её контрольной программой: новой в правиле ещё нет.
try { $n = @(Get-RuleNames); if ($OldProbe -in $n -and $Probe -notin $n) { $Probe = $OldProbe } } catch {}

$pack = $null
Write-JournalStart
[void](Register-EngineEvent PowerShell.Exiting -Action { Write-Journal 'окно закрыто' })      # заодно пишет последнюю ошибку, если программа упала

if ($Rollback) { Invoke-RollbackAny; $pack = Start-LogPack; Wait-LogPack 20000; Write-Host ''; [void](Read-Host 'Enter - закрыть'); exit }
if ($Install) { if (Save-Previous) { Invoke-InstallAll $false }; $pack = Start-LogPack; Write-Host ''; [void](Read-Host 'Enter - в меню') }

$check = Start-ReleaseCheck
$remote = 0
$s = $null
$shown = $false
while ($true) {
    if (!$s) {
        $installed = Get-InstalledBuild
        $s = Get-Facts
        $probeJob = $null
        if ($s.Client -and !$s.Off) { $probeJob = Start-ExitProbe 1; if ($probeJob) { $s.Exit = 'Pending' } }
    }
    $news = Get-ListNews $newList
    $lines = @(Get-MenuLines $s $installed $remote $news)
    if (!$shown) { $pack = Start-LogPack $s; Write-Journal "меню: $(($lines | Select-Object -First 3 | ForEach-Object { $_[1].Trim() }) -join ' | ')"; $shown = $true }
    Clear-Host
    Write-Host ''
    foreach ($l in $lines) {
        Microsoft.PowerShell.Utility\Write-Host $l[1] -ForegroundColor $l[0] -NoNewline
        Microsoft.PowerShell.Utility\Write-Host "$($l[2])" -ForegroundColor DarkGray
    }
    $choice = Read-Choice {
        if ($check -and $check.Ar.IsCompleted) { $script:remote = Complete-ReleaseCheck $check; $script:check = $null; if ($script:remote -gt $Num -or (Get-ListNews $script:newList)) { return $true } }
        if ($probeJob -and $probeJob.P.HasExited) {
            $r = Convert-IpResult @{ Code = $probeJob.P.ExitCode; Out = $probeJob.P.StandardOutput.ReadToEnd() } $ExitIp
            if ($r.State -eq 'Error' -and $probeJob.Try -eq 1) { $script:probeJob = Start-ExitProbe 2; if ($script:probeJob) { return $false } }
            $script:probeJob = $null; $s.Exit = $r.State; $s.ExitText = $r.Detail
            return $true
        }
        return $false
    }
    if ($choice -eq 'redraw') { continue }
    if ($choice -in '', '4') { Wait-LogPack 4000; exit }
    Write-Journal "нажато $choice"
    if ($choice -notin '0', '1', '2', '3') { continue }
    if (-not (Save-Previous)) { Wait-Menu; $s = $null; continue }      # до первого изменения - копия прежней версии
    switch ($choice) {
        '1' {
            $new = Get-NewBuild $installed $remote
            if ($new -gt $Num) { if (Invoke-Update) { Start-Sleep -Seconds 3; exit }; Wait-Menu }
            elseif ($new -or !$installed) { Invoke-InstallAll $false; Wait-Menu }      # новая версия уже в папке или первая установка
            elseif ($news) { [void](Invoke-UpdateList $newList); Wait-Menu }
            else { Invoke-SetupMenu }
        }
        '2' { if ($installed) { Invoke-AppsMenu } }
        '3' { if ($installed) { Invoke-AddMenu } }
        '0' { Invoke-SetupMenu }
    }
    $s = $null; $shown = $false
}
