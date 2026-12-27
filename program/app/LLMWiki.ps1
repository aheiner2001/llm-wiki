<#
  LLM Wiki - a friendly front door for code projects (git) and a personal wiki.
  Runs on Windows PowerShell 5.1+ (built into Windows 10/11). Keep this file ASCII-only.

  Start:      double-click "Start LLM Wiki.cmd" (or the desktop icon after setup)
  Self-test:  powershell -NoProfile -ExecutionPolicy Bypass -File LLMWiki.ps1 -SelfTest
#>
param(
    [switch]$SelfTest,
    [string]$DataRoot = ""
)

$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}

$script:AppDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$script:Version = (Get-Content (Join-Path $script:AppDir 'version.txt') -ErrorAction SilentlyContinue | Select-Object -First 1)
if (-not $script:Version) { $script:Version = '0.0.0' }
if (-not $DataRoot) { $baseHome = if ($env:USERPROFILE) { $env:USERPROFILE } else { $env:HOME }; $DataRoot = Join-Path $baseHome 'LLMWiki' }
$script:Root = $DataRoot
$script:SettingsPath = Join-Path $script:Root 'settings.json'
$script:Interactive = -not $SelfTest

# ---------------------------------------------------------------- screen helpers
function Say([string]$Text, [string]$Color = 'Gray') { Write-Host $Text -ForegroundColor $Color }
function Show-Ok([string]$Text)   { Write-Host '  [ OK ] ' -ForegroundColor Green  -NoNewline; Write-Host $Text }
function Show-Warn([string]$Text) { Write-Host '  [ !! ] ' -ForegroundColor Yellow -NoNewline; Write-Host $Text }
function Show-Bad([string]$Text)  { Write-Host '  [ XX ] ' -ForegroundColor Red    -NoNewline; Write-Host $Text }
function Show-MenuItem([string]$Key, [string]$Label, [string]$Desc = '', [string]$Status = '', [string]$StatusColor = 'Green', [string]$KeyColor = 'Cyan', [string]$LabelColor = 'Default') {
    Write-Host '    ' -NoNewline
    Write-Host ($Key.PadRight(3)) -ForegroundColor $KeyColor -NoNewline
    Write-Host ' ' -NoNewline
    if ($LabelColor -eq 'White' -or $LabelColor -eq 'Default') {
        Write-Host ($Label.PadRight(28)) -NoNewline
    } else {
        Write-Host ($Label.PadRight(28)) -ForegroundColor $LabelColor -NoNewline
    }
    if ($Status) { Write-Host $Status -ForegroundColor $StatusColor -NoNewline; if ($Desc) { Write-Host ' ' -NoNewline } }
    if ($Desc) { Write-Host $Desc -ForegroundColor DarkGray }
    else { Write-Host '' }
}
function Show-PendingIngestBanner([string[]]$Items, [bool]$ClaudeOk, [bool]$CliOk, [bool]$AgyOk) {
    $count = $Items.Count
    Write-Host '  [ !! ] ' -ForegroundColor Yellow -NoNewline
    Write-Host "$count new item(s) waiting to ingest - " -NoNewline
    $opts = @()
    if ($ClaudeOk) { $opts += [pscustomobject]@{ Key = 'c'; Name = 'Claude Desktop (then type "ingest")' } }
    if ($CliOk)    { $opts += [pscustomobject]@{ Key = 't'; Name = 'Claude terminal (auto-starts ingest)' } }
    if ($AgyOk)    { $opts += [pscustomobject]@{ Key = 'a'; Name = 'Antigravity (auto-starts ingest)' } }
    if ($opts.Count -eq 0) {
        Write-Host 'set up ' -NoNewline
        Write-Host 'c' -ForegroundColor Cyan -NoNewline
        Write-Host ' (Claude) or ' -NoNewline
        Write-Host 'a' -ForegroundColor Cyan -NoNewline
        Write-Host ' (Antigravity) first.'
    } else {
        Write-Host 'press ' -NoNewline
        for ($oi = 0; $oi -lt $opts.Count; $oi++) {
            if ($oi -gt 0) { Write-Host ' or ' -NoNewline }
            Write-Host $opts[$oi].Key -ForegroundColor Cyan -NoNewline
            Write-Host " ($($opts[$oi].Name))" -NoNewline
        }
        Write-Host ''
    }
    foreach ($it in ($Items | Select-Object -First 3)) {
        Say ("           - " + $it) 'DarkGray'
    }
    if ($count -gt 3) { Say ("           - ... and " + ($count - 3) + " more") 'DarkGray' }
    Say '           (Clears after you approve Stage 2 in the AI, which logs an "ingest" entry.)' 'DarkGray'
}
function Show-Header([string]$Title) {
    if ($script:Interactive) { Clear-Host }
    Say ('=' * 70) 'DarkCyan'
    Say ("  LLM WIKI  -  $Title") 'Cyan'
    Say ('=' * 70) 'DarkCyan'
    Say '  At any question:  b = go back    q = close LLM Wiki' 'DarkGray'
}
# Same lettering as the Ops Terminal banner ("standard" figlet font). Single-quoted here-string: no escapes.
$script:BannerArt = @'
 _     _     __  __  __        ___ _    _
| |   | |   |  \/  | \ \      / (_) | _(_)
| |   | |   | |\/| |  \ \ /\ / /| | |/ / |
| |___| |___| |  | |   \ V  V / | |   <| |
|_____|_____|_|  |_|    \_/\_/  |_|_|\_\_|
'@ -split "`r?`n"
$script:WikiFlow = @('your projects', 'raw snapshots', 'wiki notes', 'Claude / Antigravity')

# Big header for Home and Welcome: the lettering, then the wiki workflow in one line.
function Show-Banner([string]$Title) {
    if ($script:Interactive) { Clear-Host }
    Say ''
    foreach ($l in $script:BannerArt) { Say ('  ' + $l) 'Cyan' }
    Write-Host '  ' -NoNewline
    for ($i = 0; $i -lt $script:WikiFlow.Count; $i++) {
        if ($i -gt 0) { Write-Host ' -> ' -ForegroundColor DarkGray -NoNewline }
        Write-Host $script:WikiFlow[$i] -ForegroundColor Cyan -NoNewline
    }
    Write-Host ''
    Say ('  ' + ('-' * 68)) 'DarkCyan'
    Say ("  $Title") 'Cyan'
    Say '  At any question:  b = go back    q = close LLM Wiki' 'DarkGray'
}
# ---------------------------------------------------------------- input: b = back, q = quit, at every question
# "b" throws CH:BACK (the screen cancels the action or goes back); "q" throws CH:QUIT (closes LLM Wiki).
$script:InputQueue = $null   # the self-test puts answers here instead of typing them
function Read-Line([string]$Prompt) {
    if ($null -ne $script:InputQueue) {
        if ($script:InputQueue.Count -eq 0) { throw 'CH:QUIT' }
        $v = [string]$script:InputQueue.Dequeue()
        Write-Host "  ${Prompt}: $v"
        return $v
    }
    $v = Read-Host "  $Prompt"
    if ($null -eq $v) { return '' }
    return $v
}
function Read-Answer([string]$Question) {
    if ($script:Interactive -and $null -eq $script:InputQueue) {
        try { while ([Console]::KeyAvailable) { [void][Console]::ReadKey($true) } } catch {}
    }
    $a = (Read-Line $Question).Trim()
    if ($a -ieq 'q') { throw 'CH:QUIT' }
    if ($a -ieq 'b') { throw 'CH:BACK' }
    return $a
}
function Read-AnswerWithRefresh([string]$Question, [int]$Seconds = 30) {
    if (-not $script:Interactive -or $null -ne $script:InputQueue) {
        return Read-Answer $Question
    }
    try { $null = [Console]::KeyAvailable } catch { return Read-Answer $Question }
    Write-Host "  ${Question}: " -NoNewline
    $buf = ''
    $deadline = [DateTime]::UtcNow.AddSeconds($Seconds)
    while ($true) {
        if ([Console]::KeyAvailable) {
            $k = [Console]::ReadKey($true)
            if ($k.Key -eq [ConsoleKey]::Enter) {
                Write-Host ''
                $a = $buf.Trim()
                if ($a -ieq 'q') { throw 'CH:QUIT' }
                if ($a -ieq 'b') { throw 'CH:BACK' }
                return $a
            } elseif ($k.Key -eq [ConsoleKey]::Backspace) {
                if ($buf.Length -gt 0) {
                    $buf = $buf.Substring(0, $buf.Length - 1)
                    Write-Host "`b `b" -NoNewline
                }
            } elseif ($k.KeyChar -ne [char]0 -and -not [char]::IsControl($k.KeyChar)) {
                $buf += $k.KeyChar
                Write-Host $k.KeyChar -NoNewline
            }
        } else {
            if ($buf.Length -eq 0 -and [DateTime]::UtcNow -ge $deadline) {
                Write-Host ''
                return '__REFRESH__'
            }
            Start-Sleep -Milliseconds 100
        }
    }
}
function Read-YesNo([string]$Question) { return ((Read-Answer "$Question [y/N]") -match '^(y|yes)$') }
function Wait-Enter {
    if (-not $script:Interactive) { return }
    $a = (Read-Line "`n  Press Enter = continue  (m = main menu, q = close)").Trim()
    if ($a -ieq 'q') { throw 'CH:QUIT' }
    if ($a -ieq 'm') { throw 'CH:BACK' }
}
function Test-Back($E) { return ("$($E.Exception.Message)" -eq 'CH:BACK') }
function Test-Quit($E) { return ("$($E.Exception.Message)" -eq 'CH:QUIT') }
function Show-Cancelled {
    Show-Warn 'Cancelled. Nothing else was changed.'
    if ($script:Interactive) { Start-Sleep -Milliseconds 1200 }
}
function New-Result([bool]$Ok, [string]$Message) { return [pscustomobject]@{ Ok = $Ok; Message = $Message } }
function Show-Result($R) { if ($R.Ok) { Show-Ok $R.Message } else { Show-Bad $R.Message } }

function Write-TextFile([string]$Path, [string]$Text) {
    $dir = Split-Path -Parent $Path
    if ($dir -and -not (Test-Path $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
    [IO.File]::WriteAllText($Path, $Text, (New-Object Text.UTF8Encoding($false)))
}
function Read-TextFile([string]$Path) {
    if (-not (Test-Path $Path)) { return '' }
    return [IO.File]::ReadAllText($Path, [Text.Encoding]::UTF8)
}

# ---------------------------------------------------------------- system helpers
function Update-SessionPath {
    $m = [Environment]::GetEnvironmentVariable('Path', 'Machine')
    $u = [Environment]::GetEnvironmentVariable('Path', 'User')
    $env:Path = (@($m, $u) | Where-Object { $_ }) -join ';'
}
function Find-Command([string]$Name) {
    $c = Get-Command $Name -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($c) { return $c.Source }
    return $null
}
function ConvertTo-ArgString([string[]]$List) {
    $out = foreach ($a in $List) {
        if ($null -eq $a -or $a -eq '') { '""' }
        elseif ($a -notmatch '[\s"]') { $a }
        else { '"' + (($a -replace '(\\*)"', '$1$1\"') -replace '(\\+)$', '$1$1') + '"' }
    }
    return ($out -join ' ')
}

# Run git and capture everything. Never throws. Returns Code / Out / Err.
function Invoke-Git {
    param([string[]]$GitArgs, [string]$Dir = '', [int]$TimeoutSec = 0, [switch]$NoPrompt)
    $git = Find-Command 'git'
    if (-not $git) { return [pscustomobject]@{ Code = 127; Out = ''; Err = 'Git is not installed yet. Open Setup (s).' } }
    if (-not $Dir) { $Dir = (Get-Location).Path }
    $psi = New-Object Diagnostics.ProcessStartInfo
    $psi.FileName = $git
    $psi.Arguments = ConvertTo-ArgString (@('-c', 'core.quotepath=false', '-c', 'color.ui=false') + $GitArgs)
    $psi.WorkingDirectory = $Dir
    $psi.UseShellExecute = $false
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $psi.StandardOutputEncoding = [Text.Encoding]::UTF8
    $psi.StandardErrorEncoding = [Text.Encoding]::UTF8
    if ($NoPrompt) { $psi.EnvironmentVariables['GIT_TERMINAL_PROMPT'] = '0'; $psi.EnvironmentVariables['GCM_INTERACTIVE'] = 'never' }
    try { $p = [Diagnostics.Process]::Start($psi) }
    catch { return [pscustomobject]@{ Code = 126; Out = ''; Err = "Couldn't start git: $($_.Exception.Message)" } }
    $o = $p.StandardOutput.ReadToEndAsync()
    $e = $p.StandardError.ReadToEndAsync()
    if ($TimeoutSec -gt 0) {
        if (-not $p.WaitForExit($TimeoutSec * 1000)) {
            try { $p.Kill() } catch {}
            return [pscustomobject]@{ Code = 124; Out = ''; Err = "No answer after $TimeoutSec seconds." }
        }
    }
    $p.WaitForExit()
    return [pscustomobject]@{ Code = $p.ExitCode; Out = $o.Result.TrimEnd(); Err = $e.Result.TrimEnd() }
}

# Turn git's error text into plain words.
function Get-GitHint([string]$Err) {
    $e = "$Err"
    if ($e -match 'Authentication failed|could not read Username|403|401|Permission denied') { return 'Sign-in failed, or this account has no access. Check the link and try again; a sign-in window should open.' }
    if ($e -match 'not found|does not exist|Repository not found') { return "It can't be found. Check the link. If the project is private, sign in with an account that has access." }
    if ($e -match 'Could not resolve host|unable to access|timed out|No answer after') { return 'No internet connection, or the address is wrong.' }
    if ($e -match 'would be overwritten') { return 'Your unsent changes touch the same files. Send your changes first, then get the latest.' }
    if ($e -match 'CONFLICT|Automatic merge failed') { return 'The new changes and yours touch the same lines.' }
    if ($e -match 'rejected|non-fast-forward|fetch first') { return 'Someone else sent changes first. Press "Get latest", then send again.' }
    if ($e -match 'Please tell me who you are|user\.email') { return 'Git needs your name and email first. Open Setup (s).' }
    if ($e -match 'already exists and is not an empty directory') { return 'A folder with that name already exists.' }
    $first = ($e -split "`r?`n" | Where-Object { $_ } | Select-Object -First 1)
    if ($first) { return "Git said: $first" }
    return 'Something went wrong (no details).'
}

# ---------------------------------------------------------------- settings
function Get-Settings {
    $s = $null
    if (Test-Path $script:SettingsPath) {
        try { $s = (Read-TextFile $script:SettingsPath) | ConvertFrom-Json } catch { $s = $null }
    }
    if (-not $s) { $s = New-Object PSObject }
    $names = @($s.PSObject.Properties | ForEach-Object { $_.Name })
    if ($names -notcontains 'wikiPath')  { $s | Add-Member -NotePropertyName wikiPath -NotePropertyValue '' }
    if ($names -notcontains 'reposPath') { $s | Add-Member -NotePropertyName reposPath -NotePropertyValue '' }
    if ($names -notcontains 'repos')     { $s | Add-Member -NotePropertyName repos -NotePropertyValue @() }
    if (-not $s.wikiPath)  { $s.wikiPath = Join-Path $script:Root 'wiki' }
    if (-not $s.reposPath) { $s.reposPath = Join-Path $script:Root 'projects' }
    $s.repos = @($s.repos | Where-Object { $_ })
    foreach ($r in $s.repos) {
        if (@($r.PSObject.Properties | ForEach-Object { $_.Name }) -notcontains 'lastIngest') { $r | Add-Member -NotePropertyName lastIngest -NotePropertyValue '' }
    }
    return $s
}
function Save-Settings($S) {
    if (-not (Test-Path $script:Root)) { New-Item -ItemType Directory -Force -Path $script:Root | Out-Null }
    $S.repos = @($S.repos)
    Write-TextFile $script:SettingsPath ($S | ConvertTo-Json -Depth 6)
}
function Get-Repo([string]$Name) { return (Get-Settings).repos | Where-Object { $_.name -eq $Name } | Select-Object -First 1 }

# ---------------------------------------------------------------- links
function Get-RepoNameFromUrl([string]$Url) {
    $u = $Url.Trim().TrimEnd('/', '\')
    $last = ($u -split '[/\\:]')[-1]
    $last = $last -replace '\.git$', ''
    $last = $last -replace '[^A-Za-z0-9._-]', '-'
    if (-not $last) { $last = 'project' }
    return $last
}
function Remove-UrlSecrets([string]$Url) { return ($Url -replace '(?<=://)[^/@\s]+@', '') }
function Test-RepoUrl([string]$Url) {
    if (-not $Url) { return $false }
    if ($Url -match '^(https?://|git@|ssh://)') { return $true }
    return (Test-Path $Url)   # a local folder (used by the self-test)
}

# ---------------------------------------------------------------- finding apps
function Find-StartApp([string]$Pattern) {
    try { return Get-StartApps | Where-Object { $_.Name -match $Pattern } | Select-Object -First 1 } catch { return $null }
}
function Find-ClaudeDesktop { return Find-StartApp '^Claude$' }
function Find-Agy {
    $c = Find-Command 'agy'
    if ($c) { return $c }
    $p = if ($env:LOCALAPPDATA) { Join-Path $env:LOCALAPPDATA 'agy\bin\agy.exe' } else { '' }
    if (Test-Path $p) { return $p }
    return $null
}
function Find-Python {
    foreach ($n in 'py', 'python') {
        $c = Find-Command $n
        if ($c -and $c -notmatch '\\WindowsApps\\') { return $c }   # skip the Store "install me" stub
    }
    return $null
}
function Find-VSCode {
    $c = Find-Command 'code'
    if ($c) { return $c }
    $candidates = @()
    if ($env:LOCALAPPDATA) { $candidates += Join-Path $env:LOCALAPPDATA 'Programs\Microsoft VS Code\bin\code.cmd' }
    if ($env:ProgramFiles) { $candidates += Join-Path $env:ProgramFiles 'Microsoft VS Code\bin\code.cmd' }
    foreach ($p in $candidates) {
        if ($p -and (Test-Path $p)) { return $p }
    }
    return $null
}
function Get-ProjectAppInfo([string]$Path) {
    if (-not (Test-Path $Path)) { return $null }
    $pkgPath = Join-Path $Path 'package.json'
    if (Test-Path $pkgPath) {
        try {
            $pkg = Get-Content -LiteralPath $pkgPath -Raw | ConvertFrom-Json
            $scripts = $pkg.scripts
            $isVite = (Test-Path (Join-Path $Path 'vite.config.ts')) -or (Test-Path (Join-Path $Path 'vite.config.js'))
            $cmd = $null; $url = 'http://localhost:3000'; $type = 'Node.js App'
            if ($scripts -and $scripts.dev) {
                $cmd = 'npm run dev'
                if ($isVite -or ($scripts.dev -match 'vite')) { $url = 'http://localhost:5173'; $type = 'Vite / React App' }
                elseif ($scripts.dev -match 'next') { $type = 'Next.js App' }
            } elseif ($scripts -and $scripts.start) {
                $cmd = 'npm start'
            } elseif ($scripts -and $scripts.preview) {
                $cmd = 'npm run preview'; $url = 'http://localhost:4173'
            }
            if ($cmd) {
                if (-not (Test-Path (Join-Path $Path 'node_modules'))) { $cmd = "npm install && $cmd" }
                return [pscustomobject]@{ Type = $type; Command = $cmd; Url = $url }
            }
        } catch {}
    }
    $managePy = Join-Path $Path 'manage.py'
    if (Test-Path $managePy) {
        return [pscustomobject]@{ Type = 'Django App'; Command = 'python3 manage.py runserver'; Url = 'http://127.0.0.1:8000' }
    }
    $streamlitPy = Join-Path $Path 'streamlit_app.py'
    if (Test-Path $streamlitPy) {
        return [pscustomobject]@{ Type = 'Streamlit App'; Command = 'streamlit run streamlit_app.py'; Url = 'http://localhost:8501' }
    }
    $appPy = Join-Path $Path 'app.py'
    if (Test-Path $appPy) {
        return [pscustomobject]@{ Type = 'Python App'; Command = 'python3 app.py'; Url = 'http://127.0.0.1:5000' }
    }
    $indexHtml = Join-Path $Path 'index.html'
    if (Test-Path $indexHtml) {
        return [pscustomobject]@{ Type = 'Static Web App'; Command = 'python3 -m http.server 8080'; Url = 'http://localhost:8080' }
    }
    return $null
}

function Start-ProjectApp([string]$Path, $AppInfo) {
    if (-not $AppInfo) { return New-Result $false 'No runnable app detected in this project.' }
    if ($IsMacOS) {
        $escapedPath = $Path -replace "'", "'\''"
        $fullCmd = "cd '$escapedPath' && $($AppInfo.Command)"
        $osaCmd = $fullCmd -replace '\\', '\\\\' -replace '"', '\"'
        & osascript -e "tell application `"Terminal`" to do script `"$osaCmd`"" | Out-Null
        Start-Sleep -Seconds 2
        & open -a "Google Chrome" $AppInfo.Url 2>$null
        if ($LASTEXITCODE -ne 0) { & open $AppInfo.Url }
    } else {
        Start-Process cmd.exe -ArgumentList "/k cd /d `"$Path`" && $($AppInfo.Command)"
        Start-Sleep -Seconds 2
        try { Start-Process 'chrome.exe' $AppInfo.Url } catch { Start-Process $AppInfo.Url }
    }
    return New-Result $true "Started $($AppInfo.Type) and opened $($AppInfo.Url) in Chrome."
}

function Open-InVSCode([string]$Folder) {
    $code = Find-VSCode
    if (-not $code) { return New-Result $false 'VS Code is not installed yet. Install it from code.visualstudio.com if you want to review files visually.' }
    Start-Process -FilePath $code -ArgumentList @($Folder)
    return New-Result $true "Opened in VS Code: $Folder"
}

# ---------------------------------------------------------------- install / shortcut
function Get-InstallDir { return Join-Path $script:Root 'program' }
function Get-ShortcutPath { if ($IsMacOS) { return Join-Path $env:HOME 'Desktop/LLM Wiki.command' } return Join-Path ([Environment]::GetFolderPath('Desktop')) 'LLM Wiki.lnk' }
function Test-Installed {
    $v = Join-Path (Get-InstallDir) 'app\version.txt'
    if (-not (Test-Path $v)) { return $false }
    if ((Get-Content $v | Select-Object -First 1) -ne $script:Version) { return $false }
    return (Test-Path (Get-ShortcutPath))
}
function Get-DownloadsDir {
    $d = Join-Path $(if ($env:USERPROFILE) { $env:USERPROFILE } else { $env:HOME }) 'Downloads'
    if (-not (Test-Path $d)) { New-Item -ItemType Directory -Force -Path $d | Out-Null }
    return $d
}

function New-CleanZipFromDir([string]$SourceDir, [string]$ZipPath, [string]$RootFolderName = '', [switch]$ExcludeGit) {
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $tmp = ''
    try {
        $toZip = $SourceDir
        $includeBase = $true
        if ($RootFolderName) {
            $tmp = Join-Path ([IO.Path]::GetTempPath()) ("llmwiki-export-" + [guid]::NewGuid().ToString('N').Substring(0, 8))
            $stage = Join-Path $tmp $RootFolderName
            New-Item -ItemType Directory -Force -Path $stage | Out-Null
            Get-ChildItem -LiteralPath $SourceDir -Force | Where-Object { -not $ExcludeGit -or $_.Name -ne '.git' } | ForEach-Object {
                Copy-Item -LiteralPath $_.FullName -Destination (Join-Path $stage $_.Name) -Recurse -Force
            }
            $toZip = $stage
        }
        if (Test-Path $ZipPath) { Remove-Item -LiteralPath $ZipPath -Force }
        [IO.Compression.ZipFile]::CreateFromDirectory($toZip, $ZipPath, [IO.Compression.CompressionLevel]::Optimal, $includeBase)
        $z = [IO.Compression.ZipFile]::OpenRead($ZipPath)
        $entries = $z.Entries.Count
        $z.Dispose()
        $kb = [math]::Round(((Get-Item -LiteralPath $ZipPath).Length / 1KB), 1)
        return New-Result $true "Created: $ZipPath ($entries files, ${kb} KB)"
    } catch {
        return New-Result $false ("Couldn't create zip: " + $_.Exception.Message)
    } finally {
        if ($tmp -and (Test-Path $tmp)) { try { Remove-Item -LiteralPath $tmp -Recurse -Force } catch {} }
    }
}

function Export-AppZip([string]$OutDir = '') {
    if (-not $OutDir) { $OutDir = Get-DownloadsDir }
    $src = Split-Path -Parent $script:AppDir
    if (-not (Test-Path (Join-Path $src 'app\LLMWiki.ps1'))) {
        $src = Get-InstallDir
    }
    if (-not (Test-Path (Join-Path $src 'app\LLMWiki.ps1'))) {
        return New-Result $false 'Could not find the LLM Wiki program folder to export.'
    }
    $zipPath = Join-Path $OutDir ("LLMWiki-" + $script:Version + ".zip")
    return New-CleanZipFromDir -SourceDir $src -ZipPath $zipPath -RootFolderName 'LLMWiki' -ExcludeGit
}

function Export-WikiBackupZip([string]$WikiPath, [string]$OutDir = '') {
    if (-not $OutDir) { $OutDir = Get-DownloadsDir }
    if (-not (Test-Path -LiteralPath $WikiPath -PathType Container)) {
        return New-Result $false 'No wiki folder exists yet to back up.'
    }
    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    $zipPath = Join-Path $OutDir ("MyWiki-backup-$stamp.zip")
    return New-CleanZipFromDir -SourceDir $WikiPath -ZipPath $zipPath -RootFolderName 'wiki'
}

function Show-ExportScreen {
    $s = Get-Settings
    $dl = Get-DownloadsDir
    Show-Header 'Export zip to Downloads'
    Say "  Saves zip file(s) into: $dl`n" 'DarkGray'
    Say '  Choose what to export:' 'Cyan'
    Show-MenuItem '1' 'LLM Wiki installer zip' 'Share this with others (no personal data)'
    Show-MenuItem '2' 'My personal wiki backup' 'Saves your notes, raw/ files & history'
    Show-MenuItem '3' 'Export both' 'Creates installer zip + wiki backup zip'
    Say ''
    Write-Host '    Enter / ' -NoNewline -ForegroundColor DarkGray
    Write-Host 'b' -NoNewline -ForegroundColor Cyan
    Write-Host ' = back    ' -NoNewline -ForegroundColor DarkGray
    Write-Host 'q' -NoNewline -ForegroundColor Cyan
    Say ' = close LLM Wiki' 'DarkGray'
    $pick = Read-Answer 'Choice'
    if (-not $pick) { return }
    $lastZip = ''
    switch ($pick) {
        '1' {
            $r = Export-AppZip $dl
            Show-Result $r
            if ($r.Ok) { $lastZip = Join-Path $dl ("LLMWiki-" + $script:Version + ".zip") }
        }
        '2' {
            $r = Export-WikiBackupZip $s.wikiPath $dl
            Show-Result $r
            if ($r.Ok -and $r.Message -match 'Created: (.+\.zip)') { $lastZip = $Matches[1] }
        }
        '3' {
            $r1 = Export-AppZip $dl
            Show-Result $r1
            $r2 = Export-WikiBackupZip $s.wikiPath $dl
            Show-Result $r2
            if ($r1.Ok) { $lastZip = Join-Path $dl ("LLMWiki-" + $script:Version + ".zip") }
        }
        default { return }
    }
    if ($lastZip -and (Test-Path -LiteralPath $lastZip)) {
        Say ''
        if (Read-YesNo 'Open Downloads folder and highlight the zip?') {
            if ($IsMacOS) { Start-Process 'open' "-R `"$lastZip`"" } else { Start-Process explorer.exe "/select,`"$lastZip`"" }
        }
    }
    Wait-Enter
}

function Install-App {
    param([string]$ShortcutPath = '')
    if (-not $ShortcutPath) { $ShortcutPath = Get-ShortcutPath }
    $src = Split-Path -Parent $script:AppDir
    $dst = Get-InstallDir
    if ($src.TrimEnd('\') -ne $dst.TrimEnd('\')) {
        New-Item -ItemType Directory -Force -Path $dst | Out-Null
        $oldApp = Join-Path $dst 'app'
        if (Test-Path $oldApp) { Remove-Item $oldApp -Recurse -Force }   # only LLM Wiki's own program files
        Copy-Item -Path (Join-Path $src '*') -Destination $dst -Recurse -Force
    }
    $ps1 = Join-Path $dst 'app\LLMWiki.ps1'
    if ($IsMacOS) {
        $macShortcut = Join-Path $env:HOME 'Desktop/LLM Wiki.command'
        $cmdContent = "#!/bin/bash`n/opt/homebrew/bin/pwsh -NoProfile -File `"$ps1`"`n"
        Set-Content -Path $macShortcut -Value $cmdContent -Encoding UTF8
        & chmod +x $macShortcut
        return New-Result $true "Installed in $dst and put 'LLM Wiki.command' on your Desktop."
    }
    # Build the icon fresh: re-saving an existing shortcut can wipe its target.
    if (Test-Path $ShortcutPath) { Remove-Item $ShortcutPath -Force }
    $ws = New-Object -ComObject WScript.Shell
    $lnk = $ws.CreateShortcut($ShortcutPath)
    $lnk.TargetPath = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
    $lnk.Arguments = '-NoProfile -ExecutionPolicy Bypass -File "' + $ps1 + '"'
    $lnk.WorkingDirectory = $script:Root
    $ico = Join-Path $dst 'app\llmwiki.ico'
    if (Test-Path $ico) { $lnk.IconLocation = "$ico,0" } else { $lnk.IconLocation = (Join-Path $env:SystemRoot 'System32\imageres.dll') + ',187' }
    $lnk.Description = 'LLM Wiki: your projects and your wiki'
    $lnk.Save()
    return New-Result $true "Installed in $dst and put a 'LLM Wiki' icon on your desktop."
}

# ---------------------------------------------------------------- wiki
function Initialize-Wiki([string]$Path, [switch]$NoGit) {
    $tpl = Join-Path $script:AppDir 'wiki-template'
    if (-not (Test-Path $tpl)) { return New-Result $false "The wiki template is missing from $tpl." }
    New-Item -ItemType Directory -Force -Path $Path | Out-Null
    $today = Get-Date -Format 'yyyy-MM-dd'
    $tplFull = (Resolve-Path $tpl).Path.TrimEnd('\')
    foreach ($f in (Get-ChildItem $tplFull -Recurse -File -Force)) {
        $rel = $f.FullName.Substring($tplFull.Length).TrimStart('\')
        $dest = Join-Path $Path $rel
        if (Test-Path $dest) { continue }          # never overwrite the owner's files
        if ($f.Extension -eq '.md') { Write-TextFile $dest ((Read-TextFile $f.FullName) -replace '\{\{TODAY\}\}', $today) }
        else { New-Item -ItemType Directory -Force -Path (Split-Path $dest) | Out-Null; Copy-Item $f.FullName $dest }
    }
    if (-not $NoGit -and -not (Test-Path (Join-Path $Path '.git'))) { [void](Enable-WikiHistory $Path 'Wiki created by LLM Wiki') }
    return New-Result $true "Your wiki is ready in $Path"
}

function Enable-WikiHistory([string]$Path, [string]$Message = 'Change history turned on by LLM Wiki') {
    if (Test-Path (Join-Path $Path '.git')) { return New-Result $true 'Change history is already on.' }
    $r = Invoke-Git @('init', '-q') -Dir $Path
    if ($r.Code -ne 0) { return New-Result $false ("Couldn't turn on change history. " + (Get-GitHint $r.Err)) }
    [void](Invoke-Git @('add', '-A') -Dir $Path)
    [void](Invoke-Git @('commit', '-q', '-m', $Message) -Dir $Path)
    return New-Result $true 'Change history is on: every change to the wiki can be undone.'
}

# Only save wiki history when the wiki folder itself is tracked, so a wiki that sits inside
# some other git folder never gets committed into that other folder.
function Save-WikiChange([string]$Wiki, [string]$Message) {
    if (-not (Test-Path (Join-Path $Wiki '.git'))) { return }
    [void](Invoke-Git @('add', '-A') -Dir $Wiki)
    [void](Invoke-Git @('commit', '-q', '-m', $Message) -Dir $Wiki)
}

function Get-PendingIngestItems([string]$Wiki) {
    $logPath = Join-Path $Wiki 'log.md'
    if (-not (Test-Path $logPath)) { return @() }
    $items = New-Object System.Collections.ArrayList
    foreach ($line in ((Read-TextFile $logPath) -split "`r?`n")) {
        if ($line -match '^## \[[^\]]+\]\s+ingest\s*\|') { break }
        if ($line -match '^## \[[^\]]+\]\s+(drop|llm-wiki)\s*\|\s*(.+)$') {
            [void]$items.Add($Matches[2].Trim())
        }
    }
    return @($items)
}

function Add-FileToRaw([string]$Wiki, [string]$SourcePath) {
    $clean = "$SourcePath".Trim().Trim('"').Trim("'").Trim()
    if (-not $clean) { return New-Result $false 'No file path entered.' }
    if (-not (Test-Path -LiteralPath $clean)) { return New-Result $false "Can't find a file at: $clean" }
    if (Test-Path -LiteralPath $clean -PathType Container) { return New-Result $false 'That is a folder. Drag one file at a time (or copy the folder into raw\notes yourself).' }
    if (-not (Test-Path -LiteralPath $Wiki -PathType Container)) { return New-Result $false 'No wiki folder yet. Open Setup (s) first.' }

    $ext = [IO.Path]::GetExtension($clean).ToLower()
    $textExts = @('.md', '.txt', '.log', '.csv', '.json', '.yaml', '.yml', '.xml', '.html', '.htm', '.ps1', '.py', '.js', '.ts', '.cs', '.sql')
    $sub = if ($textExts -contains $ext) { 'raw\notes' } else { 'raw\assets' }
    $destDir = Join-Path $Wiki $sub
    New-Item -ItemType Directory -Force -Path $destDir | Out-Null

    $base = [IO.Path]::GetFileNameWithoutExtension($clean)
    $destName = [IO.Path]::GetFileName($clean)
    $dest = Join-Path $destDir $destName
    if (Test-Path -LiteralPath $dest) {
        $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
        $destName = "$base-$stamp$ext"
        $dest = Join-Path $destDir $destName
    }

    try { Copy-Item -LiteralPath $clean -Destination $dest -ErrorAction Stop }
    catch { return New-Result $false ("Couldn't copy the file: " + $_.Exception.Message) }

    $today = Get-Date -Format 'yyyy-MM-dd'
    $subSlash = $sub -replace '\\', '/'
    Add-LogEntry $Wiki "## [$today] drop | Added $destName to $subSlash (waiting for ingest)"
    Save-WikiChange $Wiki "Drop: $destName into $subSlash"
    return New-Result $true "Copied '$destName' into $subSlash (your original file was kept). Open Claude (c) or Antigravity (a) to ingest it!"
}

function Show-DropFile([string]$Wiki) {
    Show-Header 'Add files to ingest'
    Say '  Drag a file from Windows Explorer right into this window, then press Enter.'
    Say '  (Or right-click a file -> "Copy as path", paste here with Ctrl+V, press Enter.)'
    Say ''
    Say '  Files are COPIED safely into raw\notes or raw\assets.' 'DarkGray'
    Say '  Your original files are never moved or deleted.' 'DarkGray'
    Say ''
    while ($true) {
        $p = Read-Answer 'File path (Enter or b = done)'
        if (-not $p) { return }
        Show-Result (Add-FileToRaw -Wiki $Wiki -SourcePath $p)
        Say ''
    }
}

# ---------------------------------------------------------------- a wiki he already has
function Test-OneDrivePath([string]$Path) {
    if ($Path -match '\\OneDrive') { return $true }
    foreach ($od in @($env:OneDrive, $env:OneDriveConsumer, $env:OneDriveCommercial)) {
        if ($od -and $Path.StartsWith($od, [StringComparison]::OrdinalIgnoreCase)) { return $true }
    }
    return $false
}

function Connect-ExistingWiki([string]$Path) {
    $Path = "$Path".Trim().Trim('"').Trim()
    if (-not $Path -or -not (Test-Path -LiteralPath $Path -PathType Container)) { return New-Result $false "I can't find a folder at: $Path  (Right-click the folder, choose 'Copy as path', then paste.)" }
    $full = (Resolve-Path -LiteralPath $Path).Path.TrimEnd('\')
    if ($full.Length -le 3) { return New-Result $false 'That is a whole drive. Pick the wiki folder itself.' }
    $s = Get-Settings
    $s.wikiPath = $full
    foreach ($r in $s.repos) { $r.lastIngest = '' }   # so the projects get written into this wiki
    Save-Settings $s
    return New-Result $true "LLM Wiki will use the wiki in $full"
}

function Get-WikiReport([string]$Path) {
    $items = @(
        @('AGENTS.md', 'Rules for AI helpers'),
        @('CLAUDE.md', 'Lets Claude find the rules'),
        @('GEMINI.md', 'Lets Antigravity find the rules'),
        @('index.md', 'List of every page'),
        @('log.md', 'Diary of changes, newest first'),
        @('raw\assets', 'Images and attachments'),
        @('raw\repos', 'Where project snapshots are saved'),
        @('wiki\sources', 'Summaries of original sources'),
        @('wiki\entities', 'One page per project or tool'),
        @('wiki\concepts', 'Plain-words explanations and processes'),
        @('wiki\syntheses', 'Big-picture guides and bug log'),
        @('templates\page-template.md', 'Starting point for new pages'),
        @('.claude\skills\ingest\SKILL.md', 'How AI helpers run two-stage ingest'),
        @('.claude\skills\query\SKILL.md', 'How AI helpers answer questions'),
        @('.claude\skills\lint\SKILL.md', 'How AI helpers check wiki health'),
        @('.git', 'Change history (every change can be undone)')
    )
    foreach ($i in $items) { [pscustomobject]@{ Rel = $i[0]; What = $i[1]; Ok = (Test-Path (Join-Path $Path $i[0])) } }
}

function Get-WikiSetupPrompt([string]$WikiPath) {
    $tpl = @'
I want to set up (or personalize) my personal **LLM Wiki** -- a persistent, compounding knowledge base of interlinked markdown files that you build and maintain for me.

Use this folder on my computer: {{WIKI_PATH}}

(If some files already exist, keep my existing content and only add missing pieces or personalize rules after asking me 2-3 quick questions.)

### Directory Structure
- `raw/` -- Immutable source of truth (articles, notes, bug logs, PDFs, transcripts). Rule: never edit or delete files in `raw/`.
- `raw/assets/` -- Images and attachments.
- `raw/notes/` -- Pasted notes, articles, and bug logs.
- `raw/repos/` -- Automatic project snapshots saved by LLM Wiki.
- `wiki/sources/` -- Summaries and key extractions from `raw/` files.
- `wiki/concepts/` -- Mental models, processes, SOPs, workflows, and recurring patterns.
- `wiki/entities/` -- Tools, people, software systems, services, and projects (`project-<name>.md`).
- `wiki/syntheses/` -- Thematic roundups, comparisons, Maps of Content (MOCs), saved query answers, `problems-and-fixes.md`, and `quick-start-guide.md`.
- `index.md` -- Master catalog of every page in `wiki/` with a `[[wikilink]]` and one-line summary. Keep a `## Projects` heading so LLM Wiki can add projects automatically.
- `log.md` -- Chronological log (`## [YYYY-MM-DD] action | title`), newest first so LLM Wiki can insert updates automatically.
- `AGENTS.md` -- Shared rulebook (plus `CLAUDE.md` containing `@AGENTS.md`, and `GEMINI.md` pointing to `AGENTS.md`).

### Rules to Put in `AGENTS.md`
1. **YAML Frontmatter**: Every page in `wiki/` starts with `title`, `type` (`concept | entity | source | synthesis`), `aliases`, `tags`, `created`, `updated`, and `sources` (using `"[[sources/source-slug|Source Note Title]]"`).
2. **Clean Linking (Hub-and-Spoke)**: Use Obsidian-style piped links (`[[concepts/example|Example]]`). Link atomic notes up to a parent MOC in `wiki/syntheses/` and down to root concepts. Do not over-link unrelated sibling pages.
3. **Core Workflows**:
   - **Startup Check**: Every time you start a session in this wiki, check `log.md` (above the latest `ingest` entry) and `raw/` for new items (`drop |` or `llm-wiki |`). Mention them right away and offer Stage 1 `ingest`.
   - `ingest <file or topic>` (Two-Stage): Stage 1 shares 3-5 key takeaways and proposes pages to create/update, then waits for my approval. Stage 2 writes/updates the pages, updates `index.md`, and logs at the top of `log.md`.
   - `query <question>`: Read `index.md` first, read relevant pages, answer with `[[wikilinks]]`, and offer to save substantial answers to `wiki/syntheses/`.
   - `lint`: Check for broken `[[wikilinks]]`, orphan pages, pages missing from `index.md`, and malformed frontmatter.
4. **Bug, Idea & Process Memory**: Whenever I troubleshoot a bug, error, recurring idea, or multi-step process, offer to ingest the root cause, exact fix, and commands into `wiki/concepts/` or `wiki/entities/` (and `wiki/syntheses/problems-and-fixes.md`) so I never have to solve or rehash it twice.
5. **LLM Wiki compatibility**: Never edit inside `<!-- auto:start -->` ... `<!-- auto:end -->` blocks on `wiki/entities/project-<name>.md` pages. Never write secrets (passwords, keys, tokens) into the wiki.

### After You Create or Check the Files
Give me a clear, beginner-friendly **Quick-Start Guide** covering:
1. How `CLAUDE.md` / `AGENTS.md` works (and how to say *"Add a rule to CLAUDE.md that..."*).
2. Simple examples for `ingest`, `query`, and `lint`.
3. Best things to save (processes, SOPs, project notes, ideas, and bugs/errors).
4. Connecting GitHub & other tools (plain markdown + safe test copies/branches + pulling Claude's GitHub edits).
5. Viewing it in Obsidian (free) to browse visually and see Graph View while you write and file everything.
'@
    return $tpl.Replace('{{WIKI_PATH}}', $WikiPath)
}

function Show-WikiCheck([string]$Path) {
    Show-Header 'Wiki health check'
    Say "  Folder: $Path`n" 'DarkGray'
    if (-not (Test-Path -LiteralPath $Path -PathType Container)) {
        Show-Bad 'This wiki folder does not exist yet.'
        if (Read-YesNo 'Create it now using the built-in template?') { Show-Result (Initialize-Wiki $Path) }
        return
    }
    $report = @(Get-WikiReport $Path)
    foreach ($r in $report) {
        $line = '{0,-34} {1}' -f $r.Rel, $r.What
        if ($r.Ok) { Show-Ok $line } else { Show-Warn ($line + '   <- missing') }
    }
    $missing = @($report | Where-Object { -not $_.Ok -and $_.Rel -ne '.git' })
    Say ''
    if ($missing.Count -eq 0) { Show-Ok 'Everything required is in place.' }
    else {
        Show-Warn "$($missing.Count) piece(s) are missing. Adding them will NOT overwrite files you already have."
        if (Read-YesNo 'Add the missing pieces now?') { Show-Result (Add-WikiGaps $Path) }
    }
    if (-not (Test-Path (Join-Path $Path '.git'))) {
        Say ''
        if (Read-YesNo 'Turn on Git change history for this wiki so mistakes can be undone?') {
            Show-Result (Enable-WikiHistory $Path 'Wiki history turned on by LLM Wiki')
        }
    }
    if (Test-NeedsRulesPointer $Path) {
        Say ''
        Show-Warn 'Your AGENTS.md does not mention LLM Wiki project snapshots yet.'
        if (Read-YesNo 'Add a short pointer to LLM-WIKI-RULES.md? (keeps your rules untouched)') {
            Show-Result (Add-AgentsPointer $Path)
        }
    }
}

function Show-SetupWikiWithAI([string]$Path = '') {
    if (-not $Path) { $Path = (Get-Settings).wikiPath }
    Show-Header 'Set up / personalize wiki with AI'
    Say "  Wiki folder: $Path`n" 'Cyan'
    Say '  How this works:'
    Say '    1. LLM Wiki copies a starter prompt (with your folder path filled in).'
    Say '    2. You pick your AI (Claude Desktop, Antigravity, or copy for Gemini/web).'
    Say '    3. Paste (Ctrl+V) the prompt so the AI builds or personalizes your wiki.'
    Say '    4. Come back here and LLM Wiki checks that every folder and rule is good.'
    Say ''
    if (-not (Test-Path -LiteralPath $Path -PathType Container)) {
        New-Item -ItemType Directory -Force -Path $Path | Out-Null
    }
    $prompt = Get-WikiSetupPrompt $Path
    try { Set-Clipboard -Value $prompt; Show-Ok 'Starter prompt copied to your clipboard.' }
    catch { Show-Warn 'Could not copy automatically. We will show where it is saved.' }
    $promptFile = Join-Path $Path 'raw\notes\llm-wiki-setup-prompt.md'
    if (-not (Test-Path $promptFile)) {
        Write-TextFile $promptFile ("# LLM Wiki Setup Prompt`n`n" + $prompt + "`n")
    }
    Say ("  Saved copy: $promptFile`n") 'DarkGray'

    $claudeOk = [bool](Find-ClaudeDesktop)
    $agyOk = [bool](Find-Agy)
    Say '  Choose your AI:' 'Cyan'
    Write-Host '    1   Claude Desktop        ' -NoNewline
    if ($claudeOk) { Say '[ready] opens Claude (press Ctrl+V to paste)' 'Green' } else { Say '[not set up]' 'Red' }
    Write-Host '    2   Antigravity (agy)     ' -NoNewline
    if ($agyOk) { Say '[ready] opens inside your wiki folder' 'Green' } else { Say '[not set up]' 'Red' }
    Say '    3   Copy only             Use Gemini, web Claude, or another AI'
    Say '    b   Go back'
    $pick = Read-Answer 'Choice'
    switch ($pick) {
        '1' {
            if ($claudeOk) {
                $app = Find-ClaudeDesktop
                Start-Process 'explorer.exe' "shell:AppsFolder\$($app.AppID)"
                Say "`n  Claude Desktop is opening. Press Ctrl+V to paste the prompt and send it." 'Cyan'
            } else {
                Show-Bad 'Claude Desktop is not installed yet.'
                if (Read-YesNo 'Open the Claude Desktop download page now?') { Show-Result (Invoke-Fix 'claude') }
            }
        }
        '2' {
            if ($agyOk) {
                Say "`n  Antigravity is opening. Press Ctrl+V to paste the prompt and send it." 'Cyan'
                Show-Result (Start-Agy $Path (Get-Settings).reposPath)
            } else {
                Show-Bad 'Antigravity (agy) is not installed yet.'
                if (Read-YesNo 'Open the Antigravity download page now?') { Show-Result (Invoke-Fix 'agy') }
            }
        }
        '3' {
            Say "`n  Ready! Open Gemini, Claude, or any AI helper and press Ctrl+V to paste." 'Cyan'
            Say '  (If you lose the clipboard copy, open raw\notes\llm-wiki-setup-prompt.md.)' 'DarkGray'
        }
        default { return New-Result $false 'Skipped.' }
    }
    Say ''
    if (Read-YesNo 'When the AI finishes, run the wiki health check now?') {
        Show-WikiCheck $Path
    }
    return New-Result $true 'AI wiki setup step finished.'
}

# Add only what's missing. Files he already has are never changed.
function Add-WikiGaps([string]$Path) {
    $r = Initialize-Wiki $Path -NoGit
    if (-not $r.Ok) { return $r }
    return New-Result $true 'Added the missing pieces. Nothing you already had was changed.'
}

# His own AGENTS.md doesn't know LLM Wiki's rules (snapshots, the auto block).
function Test-NeedsRulesPointer([string]$Path) {
    $p = Join-Path $Path 'AGENTS.md'
    if (-not (Test-Path $p)) { return $false }
    $t = Read-TextFile $p
    return -not ($t.Contains('auto:start') -or $t.Contains('LLM-WIKI-RULES.md'))
}

function Add-AgentsPointer([string]$Path) {
    $p = Join-Path $Path 'AGENTS.md'
    if (-not (Test-Path $p)) { return New-Result $false 'There is no AGENTS.md in that folder.' }
    $rules = Join-Path $Path 'LLM-WIKI-RULES.md'
    if (-not (Test-Path $rules)) {
        $head = "# LLM Wiki rules`n`n(Added by LLM Wiki. If these disagree with AGENTS.md, AGENTS.md wins.)`n`n"
        Write-TextFile $rules ($head + (Read-TextFile (Join-Path $script:AppDir 'wiki-template\AGENTS.md')))
    }
    $t = Read-TextFile $p
    if ($t.Contains('LLM-WIKI-RULES.md')) { return New-Result $true 'Your AGENTS.md already points to the LLM Wiki rules.' }
    Write-TextFile $p ($t.TrimEnd() + "`n`n## LLM Wiki`nAlso follow LLM-WIKI-RULES.md in this folder: it explains the project snapshots in raw/repos and the auto block on project pages.`n")
    return New-Result $true 'Added LLM-WIKI-RULES.md and one line at the end of your AGENTS.md that points to it.'
}

function Show-ConnectWiki {
    Show-Header 'Use a wiki folder you already have'
    Say '  How to copy your folder''s path:'
    Say '    1. Open File Explorer (the yellow folder icon on the taskbar).'
    Say '    2. Find your wiki folder. Right-click it and choose "Copy as path".'
    Say '       (Older Windows: hold Shift while you right-click to see it.)'
    Say '    3. Come back to this window, right-click (or press Ctrl+V) to paste, then press Enter.'
    Say ''
    $p = Read-Answer 'Wiki folder path (b = back)'
    if (-not $p) { return New-Result $false 'Cancelled. Nothing changed.' }
    $c = Connect-ExistingWiki $p
    if (-not $c.Ok) { return $c }
    Show-Ok $c.Message
    $path = (Get-Settings).wikiPath

    Say "`n  What your folder has:" 'Cyan'
    $report = @(Get-WikiReport $path)
    foreach ($r in $report) {
        $line = '{0,-32} {1}' -f $r.Rel, $r.What
        if ($r.Ok) { Show-Ok $line } else { Show-Warn ($line + '   <- missing') }
    }
    $missing = @($report | Where-Object { -not $_.Ok -and $_.Rel -ne '.git' })
    if ($missing.Count -gt 0) {
        Say "`n  Recommended: add the $($missing.Count) missing piece(s). Files you already have are never changed."
        if (Read-YesNo 'Add them now?') { Show-Result (Add-WikiGaps $path) }
        else { Show-Warn 'Skipped. LLM Wiki will still save project pages here when it updates the wiki.' }
    }
    if (Test-NeedsRulesPointer $path) {
        Say "`n  Recommended: your AGENTS.md has its own rules. I can add LLM Wiki's rules as a separate file"
        Say '  (LLM-WIKI-RULES.md) and one line at the end of your AGENTS.md pointing to it.'
        if (Read-YesNo 'Add them?') { Show-Result (Add-AgentsPointer $path) }
    }
    if (-not (Test-Path (Join-Path $path '.git'))) {
        if (Test-OneDrivePath $path) {
            Show-Warn 'This folder is synced by OneDrive. I won''t turn on change history here, because syncing can damage it.'
            Say '         Your notes still work. To get history later, move the wiki out of OneDrive and connect it again.' 'DarkGray'
        } else {
            Say "`n  Recommended: turn on change history, so any change to the wiki can be undone."
            if (Read-YesNo 'Turn it on?') { Show-Result (Enable-WikiHistory $path) }
        }
    }
    $repos = @((Get-Settings).repos)
    if ($repos.Count -gt 0 -and (Read-YesNo "Write your $($repos.Count) project(s) into this wiki now?")) {
        foreach ($r in $repos) { Show-Result (Update-WikiFromProject -Name $r.name -Force) }
    }
    return New-Result $true "LLM Wiki now uses the wiki in $path"
}

function Add-LogEntry([string]$Wiki, [string]$Entry) {
    $logPath = Join-Path $Wiki 'log.md'
    $lines = @((Read-TextFile $logPath) -split "`r?`n")
    if ($lines.Count -le 1 -and -not $lines[0]) { $lines = @('# Log', '') }
    $at = -1
    for ($i = 0; $i -lt $lines.Count; $i++) { if ($lines[$i] -match '^## \[') { $at = $i; break } }
    $insert = @($Entry, '')
    if ($at -lt 0) {
        # A log with no entries yet (or its own format): put the entry under its title.
        if ($lines.Count -gt 0 -and $lines[0] -match '^# ') { $at = 1; $insert = @('', $Entry, '') } else { $at = 0 }
    }
    $new = Join-Lines $lines $at $insert
    Write-TextFile $logPath (($new -join "`n").TrimEnd() + "`n")
}

# Insert lines before position $At (0 = top, Count = end) without PowerShell's reversed-range surprises.
function Join-Lines([string[]]$Lines, [int]$At, [string[]]$Insert) {
    $out = New-Object System.Collections.Generic.List[string]
    for ($i = 0; $i -lt $At -and $i -lt $Lines.Count; $i++) { $out.Add($Lines[$i]) }
    foreach ($x in $Insert) { $out.Add($x) }
    for ($i = $At; $i -lt $Lines.Count; $i++) { $out.Add($Lines[$i]) }
    return ,$out.ToArray()
}

function Add-IndexLine([string]$Wiki, [string]$Line, [string]$Section = '## Projects') {
    $p = Join-Path $Wiki 'index.md'
    $text = Read-TextFile $p
    if ($text.Contains($Line)) { return }
    $lines = @($text -split "`r?`n")
    $at = [Array]::IndexOf($lines, $Section)
    if ($at -lt 0) { $lines = $lines + @('', $Section, $Line) }
    else { $lines = Join-Lines $lines ($at + 1) @($Line) }
    Write-TextFile $p (($lines -join "`n").TrimEnd() + "`n")
}

function Get-FileTypeSummary([string[]]$Files) {
    $groups = $Files | ForEach-Object { $x = [IO.Path]::GetExtension($_); if (-not $x) { '(no extension)' } else { $x.ToLower() } } |
        Group-Object | Sort-Object Count -Descending
    return @($groups | Select-Object -First 8 | ForEach-Object { "$($_.Name) x$($_.Count)" })
}

# Mechanical ingest: snapshot into raw/, auto block on the project page, index + log + wiki commit.
function Update-WikiFromProject {
    param([string]$Name, [switch]$Force)
    $s = Get-Settings
    $repo = $s.repos | Where-Object { $_.name -eq $Name } | Select-Object -First 1
    if (-not $repo) { return New-Result $false "No project called '$Name'." }
    if (-not (Test-Path (Join-Path $repo.path '.git'))) { return New-Result $false "The folder for '$Name' is missing." }
    $wiki = $s.wikiPath
    if (-not (Test-Path $wiki)) { [void](Initialize-Wiki $wiki) }

    $head = (Invoke-Git @('rev-parse', '--short', 'HEAD') -Dir $repo.path).Out
    if (-not $head) { return New-Result $true "'$Name' has no saved changes yet, so there's nothing to put in the wiki." }
    if (-not $Force -and $repo.lastIngest -eq $head) { return New-Result $true "The wiki already has the latest for '$Name'." }

    $today = Get-Date -Format 'yyyy-MM-dd'
    $branch = (Invoke-Git @('rev-parse', '--abbrev-ref', 'HEAD') -Dir $repo.path).Out
    $log15 = (Invoke-Git @('log', '-15', '--date=short', '--pretty=format:- %ad %an: %s') -Dir $repo.path).Out
    $files = @((Invoke-Git @('ls-files') -Dir $repo.path).Out -split "`r?`n" | Where-Object { $_ })
    $types = Get-FileTypeSummary $files
    $readme = Get-ChildItem $repo.path -File -ErrorAction SilentlyContinue | Where-Object { $_.Name -match '^readme(\.|$)' } | Select-Object -First 1
    $readmeText = '(no README file)'
    if ($readme) { $readmeText = ((Get-Content $readme.FullName -TotalCount 150 -Encoding UTF8) -join "`n") }
    $fileList = ($files | Select-Object -First 200 | ForEach-Object { "- $_" }) -join "`n"
    if ($files.Count -gt 200) { $fileList += "`n- ... and $($files.Count - 200) more" }

    $rawRel = "raw/repos/$Name/$today-$head.md"
    $snapshot = @"
# Snapshot: $Name ($today)

Saved automatically by LLM Wiki. Original material: don't edit.

- Link: $($repo.url)
- Branch: $branch
- Version: $head
- Files: $($files.Count)
- File types: $($types -join ', ')

## Recent changes (newest first)
$log15

## README (first 150 lines)
$readmeText

## File list
$fileList
"@
    Write-TextFile (Join-Path $wiki ($rawRel -replace '/', '\')) $snapshot

    $pageRel = "wiki/entities/project-$Name.md"
    $pagePath = Join-Path $wiki ($pageRel -replace '/', '\')
    $recent5 = ((Invoke-Git @('log', '-5', '--date=short', '--pretty=format:- %ad %an: %s') -Dir $repo.path).Out)
    $auto = @"
<!-- auto:start (LLM Wiki replaces this block on every update; write your notes outside it) -->
**Updated:** $today - version ``$head`` on branch ``$branch`` - $($files.Count) files ($($types -join ', '))

**Link:** $($repo.url)
**On this computer:** ``$($repo.path)``
**Latest snapshot:** [$today-$head](../../$rawRel)

**Recent changes:**
$recent5
<!-- auto:end -->
"@
    if (-not (Test-Path $pagePath)) {
        $page = @"
---
title: "Project: $Name"
type: entity
aliases:
  - "$Name"
tags:
  - project
created: $today
updated: $today
sources:
  - "$rawRel"
---

# Project: $Name

$auto

## What it is
(Your AI helper fills this in when you say "ingest".)

## Notes
"@
        Write-TextFile $pagePath $page
    } else {
        $text = Read-TextFile $pagePath
        $endTag = '<!-- auto:end -->'
        $a1 = $text.IndexOf('<!-- auto:start')
        $a2 = if ($a1 -ge 0) { $text.IndexOf($endTag, $a1) } else { -1 }
        if ($a1 -ge 0 -and $a2 -gt $a1) { $text = $text.Substring(0, $a1) + $auto + $text.Substring($a2 + $endTag.Length) }
        else { $text = $text.TrimEnd() + "`n`n" + $auto + "`n" }
        $text = $text -replace '(?m)^updated: .*$', "updated: $today"
        Write-TextFile $pagePath $text
    }

    Add-IndexLine $wiki "- [Project: $Name]($pageRel): the $Name project (kept up to date by LLM Wiki)"
    Add-LogEntry $wiki "## [$today] llm-wiki | $Name updated to $head`n- New snapshot: $rawRel ($($files.Count) files). Say ""ingest"" to your AI helper to turn it into notes."
    Save-WikiChange $wiki "LLM Wiki: $Name $head"

    $s2 = Get-Settings
    foreach ($r in $s2.repos) { if ($r.name -eq $Name) { $r.lastIngest = $head } }
    Save-Settings $s2
    return New-Result $true "Wiki updated for '$Name' (snapshot $rawRel)."
}

# ---------------------------------------------------------------- projects
function Add-Project {
    param([string]$Url, [string]$Name = '')
    $Url = "$Url".Trim().Trim('"')
    if (-not (Test-RepoUrl $Url)) { return New-Result $false "That doesn't look like a project link. It should start with https:// (on GitHub: the green 'Code' button, then copy)." }
    $s = Get-Settings
    if (-not $Name) { $Name = Get-RepoNameFromUrl $Url }
    if (@($s.repos | Where-Object { $_.name -eq $Name }).Count -gt 0) { return New-Result $false "You already have a project called '$Name'." }
    New-Item -ItemType Directory -Force -Path $s.reposPath | Out-Null
    $dest = Join-Path $s.reposPath $Name
    if (Test-Path $dest) { return New-Result $false "The folder $dest already exists." }
    $r = Invoke-Git @('clone', $Url, $dest) -Dir $s.reposPath
    if ($r.Code -ne 0) { return New-Result $false ("Couldn't download the project. " + (Get-GitHint $r.Err)) }
    $repo = [pscustomobject]@{ name = $Name; path = $dest; url = (Remove-UrlSecrets $Url); added = (Get-Date -Format 'yyyy-MM-dd'); lastIngest = '' }
    $s.repos = @($s.repos) + @($repo)
    Save-Settings $s
    $w = Update-WikiFromProject -Name $Name
    $msg = "Added '$Name'. It's in $dest."
    if (-not $w.Ok) { $msg += " (Wiki: $($w.Message))" }
    return New-Result $true $msg
}

function Get-ProjectStatus {
    param($Repo, [switch]$Fetch, [switch]$AllowSignIn)
    $st = [ordered]@{ Name = $Repo.name; Path = $Repo.path; Exists = (Test-Path (Join-Path $Repo.path '.git'))
        Branch = ''; HasUpstream = $false; Ahead = 0; Behind = 0; Changed = @(); Offline = $false; Last = ''; Merging = $false }
    if (-not $st.Exists) { return [pscustomobject]$st }
    if ($Fetch) {
        # The dashboard checks quietly (no sign-in pop-ups). Get latest / Send may open a sign-in window.
        if ($AllowSignIn) { $f = Invoke-Git @('fetch', '--quiet') -Dir $Repo.path -TimeoutSec 300 }
        else { $f = Invoke-Git @('fetch', '--quiet') -Dir $Repo.path -TimeoutSec 45 -NoPrompt }
        if ($f.Code -ne 0) { $st.Offline = $true }
    }
    $b = Invoke-Git @('status', '--porcelain=v1', '-b') -Dir $Repo.path
    $lines = @($b.Out -split "`r?`n" | Where-Object { $_ })
    if ($lines.Count -gt 0 -and $lines[0].StartsWith('## ')) {
        $h = $lines[0].Substring(3)
        if ($h -match '^No commits yet on (\S+)') { $st.Branch = $Matches[1] }
        else { $st.Branch = ($h -split '\.\.\.|\s')[0] }
        if ($h -match '\.\.\.') { $st.HasUpstream = $true }
        if ($h -match 'ahead (\d+)') { $st.Ahead = [int]$Matches[1] }
        if ($h -match 'behind (\d+)') { $st.Behind = [int]$Matches[1] }
        $lines = @($lines | Select-Object -Skip 1)
    }
    $st.Changed = @($lines)
    $l = Invoke-Git @('log', '-1', '--pretty=format:%ar by %an: %s') -Dir $Repo.path
    if ($l.Code -eq 0) { $st.Last = $l.Out }
    $st.Merging = (Test-Path (Join-Path $Repo.path '.git\MERGE_HEAD'))
    return [pscustomobject]$st
}

function Get-StatusText($St) {
    if (-not $St.Exists) { return 'Folder is missing (moved or deleted?)' }
    $parts = @()
    if ($St.Merging) { $parts += 'STUCK in the middle of combining changes - ask for help' }
    if ($St.Behind -gt 0) { $parts += "$($St.Behind) new change(s) to pull (behind)" }
    if ($St.Changed.Count -gt 0) { $parts += "$($St.Changed.Count) file(s) changed locally" }
    if ($St.Ahead -gt 0) { $parts += "$($St.Ahead) saved change(s) to push (ahead)" }
    if (-not $St.HasUpstream) { $parts += 'test copy / not online yet' }
    if ($parts.Count -eq 0) { $parts += 'Up to date' }
    $t = $parts -join '  |  '
    if ($St.Offline) { $t += '   (could not check online)' }
    return $t
}
function Get-StatusColor($St) {
    if (-not $St.Exists -or $St.Merging) { return 'Red' }
    if ($St.Behind -gt 0 -or $St.Changed.Count -gt 0 -or $St.Ahead -gt 0 -or $St.Offline) { return 'Yellow' }
    return 'Green'
}

# Combine online changes into the project. On any overlap: undo completely and say so.
function Merge-Upstream([string]$Path) {
    $r = Invoke-Git @('merge', '--no-edit', '@{u}') -Dir $Path
    if ($r.Code -eq 0) { return New-Result $true 'combined' }
    if (Test-Path (Join-Path $Path '.git\MERGE_HEAD')) {
        [void](Invoke-Git @('merge', '--abort') -Dir $Path)
        return New-Result $false 'The new changes and yours touch the same lines, so I stopped and put everything back exactly as it was. Nothing was lost. Ask for help to combine them.'
    }
    return New-Result $false ("Nothing was changed. " + (Get-GitHint ($r.Err + "`n" + $r.Out)))
}

function Invoke-GetLatest($Repo) {
    $st = Get-ProjectStatus $Repo -Fetch -AllowSignIn
    if (-not $st.Exists) { return New-Result $false "The project folder is missing: $($Repo.path)" }
    if ($st.Merging) { return New-Result $false 'This project is stuck in the middle of combining changes. Ask for help before changing anything.' }
    if ($st.Offline) { return New-Result $false "Couldn't reach the online copy (no internet, or you need to sign in). Nothing changed." }
    if (-not $st.HasUpstream) { return New-Result $false "This project isn't linked to an online copy, so there's nothing to get." }
    if ($st.Behind -eq 0) { return New-Result $true 'Already up to date.' }
    $m = Merge-Upstream $Repo.path
    if (-not $m.Ok) { return $m }
    [void](Update-WikiFromProject -Name $Repo.name)
    return New-Result $true "Got $($st.Behind) new change(s). The wiki is updated too."
}

function Send-Changes {
    param($Repo, [string]$Note)
    $st = Get-ProjectStatus $Repo -Fetch -AllowSignIn
    if (-not $st.Exists) { return New-Result $false "The project folder is missing: $($Repo.path)" }
    if ($st.Merging) { return New-Result $false 'This project is stuck in the middle of combining changes. Ask for help before changing anything.' }
    if ($st.Changed.Count -eq 0 -and $st.Ahead -eq 0) { return New-Result $true "Nothing to send: you haven't changed anything." }
    if ($st.Changed.Count -gt 0) {
        if (-not $Note) { return New-Result $false 'Please write a short note about what you changed.' }
        $a = Invoke-Git @('add', '-A') -Dir $Repo.path
        if ($a.Code -ne 0) { return New-Result $false ("Couldn't save your changes. " + (Get-GitHint $a.Err)) }
        $c = Invoke-Git @('commit', '-q', '-m', $Note) -Dir $Repo.path
        if ($c.Code -ne 0) { return New-Result $false ("Couldn't save your changes. " + (Get-GitHint ($c.Err + "`n" + $c.Out))) }
    }
    if (-not $st.HasUpstream) {
        $hasOrigin = [bool](Invoke-Git @('remote', 'get-url', 'origin') -Dir $Repo.path).Out
        if (-not $hasOrigin) { return New-Result $false 'Saved your changes on this computer, but this project has no online copy to send them to.' }
        if ($st.Offline) { return New-Result $false "Saved your changes on this computer, but couldn't reach the online copy. Try 'Send my changes' again later." }
        $pu = Invoke-Git @('push', '-u', 'origin', 'HEAD') -Dir $Repo.path
        if ($pu.Code -ne 0) { return New-Result $false ('Your changes are saved on this computer, but sending failed. ' + (Get-GitHint $pu.Err)) }
        [void](Update-WikiFromProject -Name $Repo.name)
        return New-Result $true "Sent! Your test copy '$($st.Branch)' is now online."
    }
    if ($st.Offline) { return New-Result $false "Saved your changes on this computer, but couldn't reach the online copy. Try 'Send my changes' again later." }
    if ($st.Behind -gt 0) {
        $m = Merge-Upstream $Repo.path
        if (-not $m.Ok) { return New-Result $false ('Your changes are saved on this computer, but not sent. ' + $m.Message) }
    }
    $p = Invoke-Git @('push') -Dir $Repo.path
    if ($p.Code -ne 0) { return New-Result $false ('Your changes are saved on this computer, but sending failed. ' + (Get-GitHint $p.Err)) }
    [void](Update-WikiFromProject -Name $Repo.name)
    return New-Result $true 'Sent! Your changes are online now.'
}

function Get-ProjectBranches([string]$Path) {
    $r = Invoke-Git @('branch', '--format=%(refname:short)') -Dir $Path
    if ($r.Code -ne 0) { return @() }
    return @($r.Out -split "`r?`n" | Where-Object { $_ })
}

function ConvertTo-BranchSlug([string]$Label) {
    $s = $Label.Trim().ToLower()
    $s = $s -replace '[^a-z0-9]+', '-'
    $s = $s.Trim('-')
    if (-not $s) { return '' }
    return $s
}

function New-TestCopy {
    param($Repo, [string]$Label)
    $slug = ConvertTo-BranchSlug $Label
    if (-not $slug) { return New-Result $false 'Please enter a short name like "try-new-color" or "fix-menu".' }
    $existing = Get-ProjectBranches $Repo.path
    if ($existing -contains $slug) { return New-Result $false "A copy named '$slug' already exists. Use 'Switch copies' (m) to open it." }
    $r = Invoke-Git @('checkout', '-b', $slug) -Dir $Repo.path
    if ($r.Code -ne 0) { return New-Result $false ("Couldn't make the test copy. " + (Get-GitHint ($r.Err + "`n" + $r.Out))) }
    return New-Result $true "Created and switched to test copy '$slug'. Changes here stay separate from main until you send them."
}

function Switch-TestCopy {
    param($Repo, [string]$Target)
    $st = Get-ProjectStatus $Repo
    if ($st.Merging) { return New-Result $false 'This project is stuck combining changes. Ask for help before switching copies.' }
    if ($st.Changed.Count -gt 0) { return New-Result $false 'You have unsaved file edits here. Send or undo them first before switching copies so nothing gets mixed up.' }
    $r = Invoke-Git @('checkout', $Target) -Dir $Repo.path
    if ($r.Code -ne 0) { return New-Result $false ("Couldn't switch copies. " + (Get-GitHint ($r.Err + "`n" + $r.Out))) }
    return New-Result $true "Switched to '$Target'."
}

function Show-ReviewChanges($Repo, $St) {
    Show-Header "Review changes: $($Repo.name)"
    if ($St.Changed.Count -eq 0 -and $St.Ahead -eq 0) {
        Show-Ok 'No local changes to review. Everything matches online.'
        Wait-Enter
        return
    }
    if ($St.Changed.Count -gt 0) {
        Say "  Files changed on this computer ($($St.Changed.Count)):" 'Yellow'
        foreach ($l in ($St.Changed | Select-Object -First 25)) { Say ('    ' + (Convert-PorcelainLine $l)) }
        if ($St.Changed.Count -gt 25) { Say "    ... and $($St.Changed.Count - 25) more" }
        $stat = (Invoke-Git @('diff', '--stat') -Dir $Repo.path).Out
        if ($stat) {
            Say "`n  Summary of line changes:" 'Cyan'
            foreach ($sl in ($stat -split "`r?`n")) { Say ('    ' + $sl) 'DarkGray' }
        }
    }
    if ($St.Ahead -gt 0) {
        Say "`n  Saved changes waiting to be pushed ($($St.Ahead)):" 'Cyan'
        $aheadLog = (Invoke-Git @('log', '@{u}..HEAD', '--pretty=format:%ad|%an|%s', '--date=short') -Dir $Repo.path).Out
        foreach ($al in ($aheadLog -split "`r?`n" | Where-Object { $_ })) {
            $p = $al -split '\|', 3
            Say ('    {0}  {1}  {2}' -f $p[0], $p[1], $p[2])
        }
    }
    Say ''
    $codeOk = [bool](Find-VSCode)
    Say '  ACTIONS' 'Cyan'
    Say '    1   Show line-by-line changes here'
    if ($codeOk) { Say '    2   Open project in VS Code to review visually' }
    Say '    Enter or b = back'
    $pick = Read-Answer 'Choice'
    if ($pick -eq '1') {
        $diff = (Invoke-Git @('diff') -Dir $Repo.path).Out
        Say ''
        if (-not $diff) { Say '  (No modified tracked lines to show - only new or saved files.)' 'DarkGray' }
        else {
            foreach ($dl in (($diff -split "`r?`n") | Select-Object -First 120)) {
                if ($dl.StartsWith('+') -and -not $dl.StartsWith('+++')) { Say ('  ' + $dl) 'Green' }
                elseif ($dl.StartsWith('-') -and -not $dl.StartsWith('---')) { Say ('  ' + $dl) 'Red' }
                elseif ($dl.StartsWith('@@') -or $dl.StartsWith('diff --git')) { Say ('  ' + $dl) 'Cyan' }
                else { Say ('  ' + $dl) 'Gray' }
            }
            if (($diff -split "`r?`n").Count -gt 120) { Say '  ... (showing first 120 lines; open in VS Code to see everything)' 'DarkGray' }
        }
        Wait-Enter
    } elseif ($pick -eq '2' -and $codeOk) {
        Show-Result (Open-InVSCode $Repo.path)
        Wait-Enter
    }
}

function Remove-ProjectFromList([string]$Name) {
    $s = Get-Settings
    $s.repos = @($s.repos | Where-Object { $_.name -ne $Name })
    Save-Settings $s
    return New-Result $true "Removed '$Name' from the list. Its folder and files were NOT deleted."
}

# ---------------------------------------------------------------- setup checks
function Get-GitConfig([string]$Key) { return (Invoke-Git @('config', '--global', $Key)).Out }

function Invoke-Winget([string]$Id) {
    $wg = Find-Command 'winget'
    if (-not $wg) { return $false }
    Say "  Running: winget install --id $Id -e" 'DarkGray'
    Say '  (A Windows "Yes/No" box may pop up: click Yes.)' 'DarkGray'
    $p = Start-Process -FilePath $wg -ArgumentList @('install', '--id', $Id, '-e', '--source', 'winget', '--accept-package-agreements', '--accept-source-agreements') -NoNewWindow -Wait -PassThru
    Update-SessionPath
    return ($p.ExitCode -eq 0)
}

function Get-SetupChecks {
    $s = Get-Settings
    $checks = New-Object System.Collections.ArrayList
    $gitOk = [bool](Find-Command 'git')
    $name = ''; $mail = ''
    if ($gitOk) { $name = Get-GitConfig 'user.name'; $mail = Get-GitConfig 'user.email' }
    $gh = ''
    if ($gitOk) { $gh = (Invoke-Git @('credential-manager', 'github', 'list') -TimeoutSec 15 -NoPrompt).Out }
    $claude = Find-ClaudeDesktop
    $agy = Find-Agy

    [void]$checks.Add([pscustomobject]@{ Key = 'install'; Required = $true; Ok = (Test-Installed)
        Name = 'LLM Wiki icon on your desktop'; Detail = 'Copies LLM Wiki to your user folder so the icon keeps working.' })
    [void]$checks.Add([pscustomobject]@{ Key = 'winget'; Required = $false; Ok = [bool](Find-Command 'winget')
        Name = 'Windows app installer (winget)'; Detail = 'Lets LLM Wiki install the other tools for you.' })
    [void]$checks.Add([pscustomobject]@{ Key = 'git'; Required = $true; Ok = $gitOk
        Name = 'Git (tracks changes, gets and sends them)'; Detail = 'Required. Free, from git-scm.com.' })
    [void]$checks.Add([pscustomobject]@{ Key = 'identity'; Required = $true; Ok = [bool]($name -and $mail)
        Name = 'Your name and email for your changes'; Detail = $(if ($name -and $mail) { "$name <$mail>" } else { 'Shown next to every change you send.' }) })
    [void]$checks.Add([pscustomobject]@{ Key = 'wiki'; Required = $true; Ok = (Test-Path (Join-Path $s.wikiPath 'AGENTS.md'))
        Name = 'Your wiki folder'; Detail = $s.wikiPath })
    [void]$checks.Add([pscustomobject]@{ Key = 'github'; Required = $false; Ok = [bool]$gh
        Name = 'Signed in to GitHub'; Detail = $(if ($gh) { "Account: $($gh -split "`r?`n" | Select-Object -First 1)" } else { 'Only needed for private projects. If you skip it, a sign-in window opens the first time.' }) })
    [void]$checks.Add([pscustomobject]@{ Key = 'claude'; Required = $false; Ok = [bool]$claude
        Name = 'Claude Desktop (AI helper)'; Detail = 'Talk to your wiki and projects.' })
    [void]$checks.Add([pscustomobject]@{ Key = 'agy'; Required = $false; Ok = [bool]$agy
        Name = 'Antigravity "agy" (AI helper in this window)'; Detail = 'Optional second AI helper.' })
    [void]$checks.Add([pscustomobject]@{ Key = 'python'; Required = $false; Ok = [bool](Find-Python)
        Name = 'Python'; Detail = 'Only if your projects use Python.' })
    return $checks
}

function Invoke-Fix([string]$Key) {
    switch ($Key) {
        'install' { return Install-App }
        'winget' {
            Start-Process 'ms-windows-store://pdp/?ProductId=9NBLGGH4NNS1'
            return New-Result $true 'Opened the Microsoft Store page for "App Installer". Click Get/Update, then come back and press Enter.'
        }
        'git' {
            if (Find-Command 'winget') {
                if (-not (Read-YesNo 'Install Git now with winget?')) { return New-Result $false 'Skipped.' }
                if (Invoke-Winget 'Git.Git') { if (Find-Command 'git') { return New-Result $true 'Git is installed.' } }
                return New-Result $false 'Git did not finish installing. Close this window, open LLM Wiki again, and retry.'
            }
            Start-Process 'https://git-scm.com/download/win'
            return New-Result $true 'Opened the Git download page. Install it (the default choices are fine), then reopen LLM Wiki.'
        }
        'identity' {
            if (-not (Find-Command 'git')) { return New-Result $false 'Install Git first.' }
            $n = Read-Answer 'Your name, shown next to your changes (b = back)'
            $m = Read-Answer 'Your email, the one on your GitHub account (b = back)'
            if (-not $n -or -not $m) { return New-Result $false 'Both are needed. Nothing saved.' }
            [void](Invoke-Git @('config', '--global', 'user.name', $n))
            [void](Invoke-Git @('config', '--global', 'user.email', $m))
            return New-Result $true "Saved: $n <$m>"
        }
        'wiki' {
            Say '  1  Make a new wiki for me (recommended - instant & guaranteed)'
            Say ("     It goes in " + (Get-Settings).wikiPath) 'DarkGray'
            Say '  2  I already have a wiki folder: use that one'
            Say '  3  Set up / personalize wiki with AI (copies the starter prompt)'
            $w = Read-Answer 'Choice (1, 2, or 3, b = back)'
            if ($w -eq '2') { return Show-ConnectWiki }
            if ($w -eq '3') { return Show-SetupWikiWithAI (Get-Settings).wikiPath }
            if ($w -ne '1') { return New-Result $false 'Skipped.' }
            return Initialize-Wiki (Get-Settings).wikiPath
        }
        'github' {
            if (-not (Find-Command 'git')) { return New-Result $false 'Install Git first.' }
            Say '  A browser window will open. Sign in to GitHub and approve.' 'DarkGray'
            $git = Find-Command 'git'
            $p = Start-Process -FilePath $git -ArgumentList @('credential-manager', 'github', 'login') -NoNewWindow -Wait -PassThru
            if ($p.ExitCode -eq 0) { return New-Result $true 'Signed in to GitHub.' }
            return New-Result $false 'Sign-in did not finish. No problem: Git will ask the first time you add a private project.'
        }
        'claude' {
            Start-Process 'https://claude.ai/download'
            return New-Result $true 'Opened the Claude Desktop download page. Install it, sign in, then come back.'
        }
        'agy' {
            Start-Process 'https://antigravity.google/download'
            return New-Result $true 'Opened the Antigravity page. Install it (Aaron can help), then reopen LLM Wiki.'
        }
        'python' {
            if (Find-Command 'winget') {
                if (-not (Read-YesNo 'Install Python 3.12 now with winget?')) { return New-Result $false 'Skipped.' }
                if (Invoke-Winget 'Python.Python.3.12') { return New-Result $true 'Python is installed.' }
                return New-Result $false 'Python did not finish installing.'
            }
            Start-Process 'https://www.python.org/downloads/windows/'
            return New-Result $true 'Opened the Python download page. Tick "Add python.exe to PATH" when installing.'
        }
    }
    return New-Result $false "Unknown step: $Key"
}

function Show-Setup {
    while ($true) {
        Show-Header 'Setup check'
        Say "  Each line is one thing LLM Wiki needs. Fix them one at a time, or press 'a'.`n"
        $checks = Get-SetupChecks
        $i = 0
        foreach ($c in $checks) {
            $i++
            $label = '{0,2}  {1}' -f $i, $c.Name
            if ($c.Ok) { Show-Ok $label }
            elseif ($c.Required) { Show-Bad ($label + '   <- needed') }
            else { Write-Host '  [ -- ] ' -ForegroundColor DarkGray -NoNewline; Write-Host ($label + '   (optional)') }
            Say ("           " + $c.Detail) 'DarkGray'
        }
        $missing = @($checks | Where-Object { $_.Required -and -not $_.Ok })
        Say ''
        if ($missing.Count -eq 0) { Show-Ok 'Setup is good. Everything required is ready.' }
        else { Show-Warn "$($missing.Count) required step(s) left." }
        Say "`n  number = fix that step    a = fix all required steps"
        Say '  Enter or b = back          q = close LLM Wiki'
        try { $pick = Read-Answer 'Choice' } catch { if (Test-Back $_) { return } else { throw } }
        if ($pick -eq '') { return }
        try {
            if ($pick -eq 'a') {
                foreach ($c in $missing) { Say "`n  -> $($c.Name)" 'Cyan'; Show-Result (Invoke-Fix $c.Key) }
                Wait-Enter
            } else {
                $n = 0
                if ([int]::TryParse($pick, [ref]$n) -and $n -ge 1 -and $n -le $checks.Count) {
                    $c = $checks[$n - 1]
                    Say "`n  -> $($c.Name)" 'Cyan'
                    if (-not $c.Ok -or (Read-YesNo 'This is already OK. Run it again anyway?')) {
                        Show-Result (Invoke-Fix $c.Key)
                        Wait-Enter
                    }
                }
            }
        } catch { if (Test-Back $_) { Show-Cancelled } else { throw } }
    }
}

# ---------------------------------------------------------------- AI helpers
function Open-InClaude([string]$Folder, [switch]$HasPending) {
    $app = Find-ClaudeDesktop
    if (-not $app) { return New-Result $false 'Claude Desktop is not installed. Open Setup (s) to get it.' }
    Set-Clipboard -Value $Folder
    Start-Process 'explorer.exe' "shell:AppsFolder\$($app.AppID)"
    Say ''
    Say '  Claude Desktop is opening. The folder path is copied, so you can paste it with Ctrl+V.' 'Cyan'
    Say '    1. In Claude, open the Code tab (or Projects) and choose to open or add a folder.'
    Say "    2. Paste (Ctrl+V):  $Folder"
    if ($HasPending) {
        Say '    3. Type: ingest   (new items are waiting - Claude will show takeaways first!)' 'Cyan'
    } else {
        Say '    3. Ask: "Read AGENTS.md, then tell me what is in my wiki."'
    }
    Say '  Tip: say "ingest" any time LLM Wiki says a project was updated.' 'DarkGray'
    return New-Result $true 'Claude Desktop opened and the folder path is on your clipboard.'
}
function Start-Agy([string]$Folder, [string]$Extra = '', [string]$InitialPrompt = '') {
    $agy = Find-Agy
    if (-not $agy) { return New-Result $false 'Antigravity (agy) is not installed. Open Setup (s).' }
    Say "  Starting Antigravity (Gemini) in $Folder." 'Cyan'
    if ($InitialPrompt) { Say '  Running Stage 1 ingest automatically (you will approve before files change).' 'Cyan' }
    Say '  ----------------------------------------------------------------' 'DarkCyan'
    Say '  HOW TO COME BACK TO LLM WIKI:' 'Yellow'
    Say '    Type  /exit  and press Enter   (or press Ctrl+D twice)' 'White'
    Say '  ----------------------------------------------------------------' 'DarkCyan'
    $args2 = @()
    if ($Extra -and (Test-Path $Extra)) { $args2 += @('--add-dir', $Extra) }
    if ($InitialPrompt) { $args2 += @('--prompt-interactive', $InitialPrompt) }
    Push-Location $Folder
    try {
        if ($IsMacOS) {
            $quotedArgs = $args2 | ForEach-Object { '"' + ($_ -replace '"', '\"') + '"' }
            Start-Process -FilePath $agy -ArgumentList $quotedArgs -NoNewWindow -Wait
        } else {
            & $agy @args2
        }
    } finally { Pop-Location }
    return New-Result $true 'Back from Antigravity.'
}
function Start-ClaudeCli([string]$Folder, [string]$Extra = '', [string]$InitialPrompt = '') {
    $c = Find-Command 'claude'
    if (-not $c) { return New-Result $false "The 'claude' terminal command isn't installed. Use Claude Desktop instead." }
    Say "  Starting Claude Code in $Folder." 'Cyan'
    if ($InitialPrompt) { Say '  Running Stage 1 ingest automatically (you will approve before files change).' 'Cyan' }
    Say '  ----------------------------------------------------------------' 'DarkCyan'
    Say '  HOW TO COME BACK TO LLM WIKI:' 'Yellow'
    Say '    Type  /exit  and press Enter   (or press Ctrl+C)' 'White'
    Say '  ----------------------------------------------------------------' 'DarkCyan'
    $args2 = @()
    if ($Extra -and (Test-Path $Extra)) { $args2 += @('--add-dir', $Extra) }
    if ($InitialPrompt) { $args2 += @($InitialPrompt) }
    Push-Location $Folder
    try { & $c @args2 } finally { Pop-Location }
    return New-Result $true 'Back from Claude.'
}

function Show-WikiScreen {
    while ($true) {
        $s = Get-Settings
        Show-Header 'Wiki folder & settings'
        $pages = 0
        if (Test-Path (Join-Path $s.wikiPath 'wiki')) { $pages = @(Get-ChildItem (Join-Path $s.wikiPath 'wiki') -Recurse -Filter *.md -File).Count }
        Say "  Your wiki: $($s.wikiPath)   ($pages pages)`n"
        $claude = [bool](Find-ClaudeDesktop); $agy = [bool](Find-Agy); $cli = [bool](Find-Command 'claude')
        Say '  ACTIONS' 'Cyan'
        Show-MenuItem '1' 'Open the wiki folder' 'Browse files in Windows Explorer'
        Show-MenuItem '2' 'Start Claude Desktop on wiki' '' $(if ($claude) { '[ready]' } else { '[not set up]' }) $(if ($claude) { 'Green' } else { 'Red' })
        Show-MenuItem '3' 'Start Antigravity on wiki' '' $(if ($agy) { '[ready]' } else { '[not set up]' }) $(if ($agy) { 'Green' } else { 'Red' })
        if ($cli) {
            Show-MenuItem '4' 'Start Claude (terminal)' '' '[ready]' 'Green'
        }
        Show-MenuItem '5' 'Update wiki from projects' 'Save fresh snapshots for every project'
        Show-MenuItem '6' 'Read the wiki rules' 'Open AGENTS.md in Notepad'
        Show-MenuItem '7' 'Use a different wiki folder' 'Connect an existing folder you have'
        Show-MenuItem '8' 'Set up / personalize with AI' 'Copy starter prompt & open AI helper'
        Show-MenuItem '9' 'Check my wiki' 'Verify all folders, rules & Git history'
        Say ''
        Write-Host '    Enter / ' -NoNewline -ForegroundColor DarkGray
        Write-Host 'b' -NoNewline -ForegroundColor Cyan
        Write-Host ' = back    ' -NoNewline -ForegroundColor DarkGray
        Write-Host 'q' -NoNewline -ForegroundColor Cyan
        Say ' = close LLM Wiki' 'DarkGray'
        try { $pick = Read-Answer 'Choice' } catch { if (Test-Back $_) { return } else { throw } }
        if ($pick -eq '') { return }
        try {
        switch ($pick) {
            '1' { if (Test-Path $s.wikiPath) { if ($IsMacOS) { Start-Process 'open' $s.wikiPath } else { Start-Process explorer.exe $s.wikiPath } } else { Show-Bad 'No wiki yet. Open Setup (s).'; Wait-Enter } }
            '2' { Show-Result (Open-InClaude $s.wikiPath); Wait-Enter }
            '3' { Show-Result (Start-Agy $s.wikiPath $s.reposPath); Wait-Enter }
            '4' { if ($cli) { Show-Result (Start-ClaudeCli $s.wikiPath $s.reposPath); Wait-Enter } }
            '5' { foreach ($r in $s.repos) { Show-Result (Update-WikiFromProject -Name $r.name -Force) }; Wait-Enter }
            '6' { $p = Join-Path $s.wikiPath 'AGENTS.md'; if (Test-Path $p) { if ($IsMacOS) { Start-Process 'open' $p } else { Start-Process notepad.exe $p } } }
            '7' { Show-Result (Show-ConnectWiki); Wait-Enter }
            '8' { Show-Result (Show-SetupWikiWithAI $s.wikiPath); Wait-Enter }
            '9' { Show-WikiCheck $s.wikiPath; Wait-Enter }
        }
        } catch { if (Test-Back $_) { Show-Cancelled } else { throw } }
    }
}

# ---------------------------------------------------------------- screens
function Get-PinnedLLMWikiRepo {
    $gitDir = Join-Path $script:Root '.git'
    if (-not (Test-Path -LiteralPath $gitDir)) {
        return [pscustomobject]@{ name = 'LLMWiki'; path = $script:Root; url = ''; pinned = $true; linked = $false }
    }
    $url = (& git -C $script:Root remote get-url origin 2>$null)
    return [pscustomobject]@{ name = 'LLMWiki'; path = $script:Root; url = (Remove-UrlSecrets ([string]$url)); pinned = $true; linked = $true }
}

function Offer-AskAiOnError($Repo, [string]$ErrorMsg) {
    $prompt = "I tried to sync '$($Repo.name)' at $($Repo.path) with GitHub and got this error: $ErrorMsg Please inspect git status, safely combine my local changes with online changes without losing anything, and push to origin."
    Say ''
    Say '  Need help fixing this?' 'Yellow'
    $agyOk = [bool](Find-Agy)
    if ($agyOk) { Show-MenuItem 'a' 'Ask Antigravity to fix' 'Opens Antigravity with this exact problem' '' 'Green' 'Green' 'White' }
    Show-MenuItem 'c' 'Copy prompt for any AI' 'Copies the problem so you can paste into ChatGPT / Claude' '' 'Green' 'Cyan' 'White'
    $ans = (Read-Answer 'Choice (Enter = skip)').ToLower()
    if ($ans -eq 'a' -and $agyOk) {
        Show-Result (Start-Agy $Repo.path (Get-Settings).wikiPath $prompt)
        Wait-Enter
    } elseif ($ans -eq 'c') {
        if ($IsMacOS) { $prompt | & pbcopy } else { Set-Clipboard -Value $prompt }
        Show-Ok 'Copied problem prompt to clipboard!'
        Wait-Enter
    }
}

function Show-Project([string]$Name) {
    while ($true) {
        $repo = Get-Repo $Name
        if (-not $repo -and $Name -eq 'LLMWiki') { $repo = Get-PinnedLLMWikiRepo }
        if (-not $repo) { return }
        Show-Header "Project: $Name"
        Say '  Checking online...' 'DarkGray'
        $st = Get-ProjectStatus $repo -Fetch
        $codeOk = [bool](Find-VSCode)
        Show-Header "Project: $Name"
        Say "  Folder:       $($repo.path)"
        Say "  Link:         $($repo.url)"
        $copyLabel = if ($st.Branch) { $st.Branch } else { '(unknown)' }
        if ($st.Branch -and -not $st.HasUpstream) { $copyLabel += '   (test copy - not online yet)' }
        elseif ($st.Branch -match '^(main|master)$') { $copyLabel += '   (main version)' }
        else { $copyLabel += '   (test copy / separate version)' }
        Say "  Active copy:  $copyLabel" 'Cyan'
        Write-Host '  Status:       ' -NoNewline; Say (Get-StatusText $st) (Get-StatusColor $st)
        if ($st.Changed.Count -gt 0) {
            Say "`n  Files you changed:" 'Yellow'
            foreach ($l in ($st.Changed | Select-Object -First 15)) { Say ('    ' + (Convert-PorcelainLine $l)) }
            if ($st.Changed.Count -gt 15) { Say "    ... and $($st.Changed.Count - 15) more" }
        }
        Say "`n  Recent changes:" 'Cyan'
        $log = (Invoke-Git @('log', '-6', '--date=relative', '--pretty=format:%ad|%an|%s') -Dir $repo.path).Out
        foreach ($l in ($log -split "`r?`n" | Where-Object { $_ })) {
            $p = $l -split '\|', 3
            Say ('    {0,-16} {1,-16} {2}' -f $p[0], $p[1], $p[2])
        }
        $appInfo = Get-ProjectAppInfo $repo.path
        if ($appInfo) {
            Write-Host "`n  ====================================================================" -ForegroundColor Green
            Write-Host "  RUN APP  ($($appInfo.Type))" -ForegroundColor Green
            Write-Host "  ====================================================================" -ForegroundColor Green
            Show-MenuItem 'r' 'Run app locally' "Runs '$($appInfo.Command)' & opens Chrome" '[ready]' 'Green' 'Green' 'Green'
        }
        $addCount = 0; $delCount = 0
        $numstat = & git -C $repo.path diff --numstat 2>$null
        foreach ($nl in $numstat) {
            $np = $nl -split "`t"
            if ($np.Count -ge 2) {
                $a = 0; $d = 0
                if ([int]::TryParse($np[0], [ref]$a)) { $addCount += $a }
                if ([int]::TryParse($np[1], [ref]$d)) { $delCount += $d }
            }
        }
        $needPull = ($st.Behind -gt 0)
        $needPush = (-not $needPull) -and (($st.Changed.Count -gt 0) -or ($st.Ahead -gt 0))
        Say "`n  ACTIONS" 'Cyan'
        if ($needPull) {
            Show-MenuItem 'g' 'Get latest (pull)' 'Download new changes from online' '[recommended]' 'Green' 'Green' 'Green'
        } else {
            Show-MenuItem 'g' 'Get latest (pull)' 'Download new changes from online' '' 'Green' 'Cyan' 'White'
        }
        Write-Host '    ' -NoNewline
        Write-Host ('c'.PadRight(3)) -ForegroundColor $(if ($needPush) { 'Green' } else { 'Cyan' }) -NoNewline
        Write-Host ' ' -NoNewline
        Write-Host ('Send my changes (push)'.PadRight(28)) -ForegroundColor $(if ($needPush) { 'Green' } else { 'White' }) -NoNewline
        if ($needPush) { Write-Host '[recommended] ' -ForegroundColor Green -NoNewline }
        if ($addCount -gt 0 -or $delCount -gt 0) {
            Write-Host "+$addCount " -ForegroundColor Green -NoNewline
            Write-Host "-$delCount " -ForegroundColor Red -NoNewline
        }
        Write-Host 'Save and upload your changes online' -ForegroundColor DarkGray
        Show-MenuItem 'd' 'Review my changes' 'See what changed before pushing' '' 'Green' 'Cyan' 'White'
        Show-MenuItem 't' 'Make a test copy' 'Safe copy to try ideas (keeps main safe)' '' 'Green' 'Yellow' 'White'
        Show-MenuItem 'm' 'Switch copies' 'Jump between main and your test copies' '' 'Green' 'Yellow' 'White'
        Show-MenuItem 'v' 'Open in VS Code' $(if ($codeOk) { 'View or edit files visually' } else { 'Optional editor' }) $(if ($codeOk) { '[ready]' } else { '[not set up]' }) $(if ($codeOk) { 'Green' } else { 'Red' }) 'Magenta' 'White'
        Show-MenuItem 'o' 'Open folder' $(if ($IsMacOS) { 'Browse files in Finder' } else { 'Browse files in Windows Explorer' }) '' 'Green' 'Magenta' 'White'
        Show-MenuItem 'a' 'Antigravity here' 'Open AI in this project + wiki' '' 'Green' 'Magenta' 'White'
        Show-MenuItem 'k' 'Claude Desktop here' 'Open Claude with this folder copied' '' 'Green' 'Magenta' 'White'
        Show-MenuItem 'u' 'Update wiki' 'Save a fresh snapshot into your wiki' '' 'Green' 'Magenta' 'White'
        Show-MenuItem 'f' 'Refresh status' 'Re-check local changes and online updates' '' 'Green' 'Cyan' 'White'
        Show-MenuItem 'x' 'Remove from list' 'Takes it off this list (keeps files)' '' 'Green' 'Red' 'DarkGray'
        Say ''
        Write-Host '    Enter / ' -NoNewline -ForegroundColor DarkGray
        Write-Host 'b' -NoNewline -ForegroundColor Cyan
        Write-Host ' = back    ' -NoNewline -ForegroundColor DarkGray
        Write-Host 'q' -NoNewline -ForegroundColor Cyan
        Say ' = close LLM Wiki' 'DarkGray'
        try { $pick = Read-Answer 'Choice' } catch { if (Test-Back $_) { return } else { throw } }
        if ($pick -eq '') { return }
        try {
        switch ($pick) {
            'r' { if ($appInfo) { Show-Result (Start-ProjectApp -Path $repo.path -AppInfo $appInfo); Wait-Enter } }
            'g' {
                Say '  Working... (a sign-in window may open)' 'DarkGray'
                $res = Invoke-GetLatest $repo
                Show-Result $res
                if (-not $res.Ok) { Offer-AskAiOnError -Repo $repo -ErrorMsg $res.Message } else { Wait-Enter }
            }
            'c' {
                $note = ''; $go = $true
                if ($st.Changed.Count -gt 0) {
                    $note = Read-Answer 'Short note about what you changed, e.g. "Fixed the phone number" (b = back)'
                    if (-not $note) { Show-Warn 'Cancelled: a note is needed.'; Wait-Enter; $go = $false }
                    elseif (-not (Read-YesNo "Send $($st.Changed.Count) changed file(s) with the note '$note'?")) { Show-Warn 'Cancelled. Nothing changed.'; Wait-Enter; $go = $false }
                }
                if ($go) {
                    Say '  Working... (a sign-in window may open)' 'DarkGray'
                    $res = Send-Changes -Repo $repo -Note $note
                    Show-Result $res
                    if (-not $res.Ok) { Offer-AskAiOnError -Repo $repo -ErrorMsg $res.Message } else { Wait-Enter }
                }
            }
            'd' { Show-ReviewChanges -Repo $repo -St $st }
            't' {
                Say '  A test copy (branch) lets you try changes safely without touching main.' 'DarkGray'
                $label = Read-Answer 'Name for the test copy, e.g. "try new colors" (b = back)'
                if ($label) { Show-Result (New-TestCopy -Repo $repo -Label $label) }
                Wait-Enter
            }
            'm' {
                $branches = Get-ProjectBranches $repo.path
                if ($branches.Count -le 1) { Show-Warn 'Only one copy exists right now. Press t to make a test copy first.'; Wait-Enter }
                else {
                    Say '  Available copies:' 'Cyan'
                    for ($bi = 0; $bi -lt $branches.Count; $bi++) {
                        $tag = if ($branches[$bi] -eq $st.Branch) { '   (current)' } else { '' }
                        Say ("    {0,2}  {1}{2}" -f ($bi + 1), $branches[$bi], $tag)
                    }
                    $bp = Read-Answer 'Number to switch to (b = back)'
                    $bn = 0
                    if ([int]::TryParse($bp, [ref]$bn) -and $bn -ge 1 -and $bn -le $branches.Count) {
                        if ($branches[$bn - 1] -eq $st.Branch) { Show-Ok 'Already on that copy.' }
                        else { Show-Result (Switch-TestCopy -Repo $repo -Target $branches[$bn - 1]) }
                        Wait-Enter
                    }
                }
            }
            'v' { Show-Result (Open-InVSCode $repo.path); Wait-Enter }
            'o' { if ($IsMacOS) { Start-Process 'open' $repo.path } else { Start-Process explorer.exe $repo.path } }
            'a' { Show-Result (Start-Agy $repo.path (Get-Settings).wikiPath); Wait-Enter }
            'k' { Show-Result (Open-InClaude $repo.path); Wait-Enter }
            'u' { Show-Result (Update-WikiFromProject -Name $Name -Force); Wait-Enter }
            'f' { continue }
            'x' { if (Read-YesNo "Remove '$Name' from the list? (files stay on your computer)") { Show-Result (Remove-ProjectFromList $Name); Wait-Enter; return } }
            default { Show-Warn "Unknown choice '$pick'."; Start-Sleep -Milliseconds 600 }
        }
        } catch { if (Test-Back $_) { Show-Cancelled } else { throw } }
    }
}

function Convert-PorcelainLine([string]$Line) {
    if ($Line.Length -lt 4) { return $Line }
    $code = $Line.Substring(0, 2); $file = $Line.Substring(3)
    $what = 'changed'
    if ($code -match '\?\?') { $what = 'new' } elseif ($code -match 'D') { $what = 'deleted' } elseif ($code -match 'R') { $what = 'renamed' } elseif ($code -match 'A') { $what = 'new' }
    return ('{0,-8} {1}' -f $what, $file)
}

function Show-AddProject {
    Show-Header 'Add a project'
    Say '  Paste the link to the project and press Enter.'
    Say '  - GitHub: open the project, click the green "Code" button, copy the https link.'
    Say '  - Azure DevOps / other: use the "Clone" button and copy the https link.'
    Say '  A sign-in window may open the first time. That is normal.' 'DarkGray'
    $url = Read-Answer 'Link (b = back)'
    if (-not $url) { return }
    $name = Get-RepoNameFromUrl $url
    $alt = Read-Answer "Name for it on your computer (Enter = $name, b = back)"
    if ($alt) { $name = ($alt -replace '[^A-Za-z0-9._-]', '-') }
    Say '  Downloading...' 'DarkGray'
    Show-Result (Add-Project -Url $url -Name $name)
    Wait-Enter
}

function Show-LinkFolder {
    Show-Header 'Link a downloaded folder to GitHub'
    Say '  Use this if you downloaded a ZIP folder and want to connect it to GitHub.'
    Say '  Your existing files will NOT be overwritten.' 'DarkGray'
    $folder = Read-Answer 'Drag & drop the folder here, or paste its path (b = back)'
    if (-not $folder) { return }
    $folder = $folder.Trim().Trim('"', "'")
    if (-not (Test-Path -LiteralPath $folder -PathType Container)) {
        Show-Bad "Folder not found: $folder"
        Wait-Enter; return
    }
    $url = Read-Answer 'GitHub link to connect to (b = back)'
    if (-not $url) { return }
    if (-not (Test-RepoUrl $url)) {
        Show-Bad 'That does not look like a valid GitHub/Git link.'
        Wait-Enter; return
    }
    $name = Get-RepoNameFromUrl $url
    $alt = Read-Answer "Name for it on your computer (Enter = $name, b = back)"
    if ($alt) { $name = ($alt -replace '[^A-Za-z0-9._-]', '-') }

    Say '  Connecting folder to GitHub...' 'DarkGray'
    $gitDir = Join-Path $folder '.git'
    if (-not (Test-Path -LiteralPath $gitDir)) {
        & git -C $folder init 2>$null | Out-Null
    }
    $existingRemote = (& git -C $folder remote get-url origin 2>$null)
    if ($existingRemote) {
        & git -C $folder remote set-url origin $url 2>$null | Out-Null
    } else {
        & git -C $folder remote add origin $url 2>$null | Out-Null
    }
    & git -C $folder fetch origin 2>$null
    if ($LASTEXITCODE -ne 0) {
        Show-Bad 'Could not reach GitHub. Check the link and your internet connection.'
        Wait-Enter; return
    }
    $branches = & git -C $folder branch -r 2>$null
    $branch = if ($branches -match 'origin/main') { 'main' } elseif ($branches -match 'origin/master') { 'master' } else { 'main' }
    & git -C $folder branch -M $branch 2>$null | Out-Null
    & git -C $folder reset --mixed "origin/$branch" 2>$null | Out-Null
    & git -C $folder branch --set-upstream-to="origin/$branch" $branch 2>$null | Out-Null

    $s = Get-Settings
    $already = @($s.repos | Where-Object { $_.path -eq $folder -or $_.name -eq $name })
    if ($already.Count -eq 0) {
        $s.repos = @($s.repos) + @([pscustomobject]@{ name = $name; path = $folder; url = (Remove-UrlSecrets $url) })
        Save-Settings $s
    }
    Show-Ok "Linked '$name' to $url! Any local differences are preserved as changed files."
    Wait-Enter
}

function Show-Dashboard {
    $fetch = $true
    while ($true) {
        $s = Get-Settings
        Show-Banner "Home   (version $($script:Version))"
        $checks = Get-SetupChecks
        $missing = @($checks | Where-Object { $_.Required -and -not $_.Ok })
        if ($missing.Count -gt 0) { Show-Warn "Setup: $($missing.Count) step(s) left. Press s." } else { Show-Ok 'Setup is good.' }
        $claudeOk = [bool](Find-ClaudeDesktop)
        $agyOk = [bool](Find-Agy)
        $cliOk = [bool](Find-Command 'claude')
        $pending = @(Get-PendingIngestItems $s.wikiPath)
        if ($pending.Count -gt 0) {
            Show-PendingIngestBanner -Items $pending -ClaudeOk $claudeOk -CliOk $cliOk -AgyOk $agyOk
        }
        $wikiPages = 0
        if (Test-Path (Join-Path $s.wikiPath 'wiki')) { $wikiPages = @(Get-ChildItem (Join-Path $s.wikiPath 'wiki') -Recurse -Filter *.md -File).Count }
        $nowTime = Get-Date -Format 'HH:mm:ss'
        Say "  Wiki: $($s.wikiPath)  ($wikiPages pages)" 'DarkGray'
        Say "  Live view: updated $nowTime (auto-refreshes every 30s)`n" 'DarkGray'

        Say '  START HERE  (opens your wiki with all projects connected)' 'Cyan'
        Show-MenuItem 'c' 'Start with Claude Desktop' $(if ($pending.Count -gt 0 -and $claudeOk) { 'Open Claude, then type "ingest"' } else { '' }) $(if ($claudeOk) { '[ready]' } else { '[not set up]' }) $(if ($claudeOk) { 'Green' } else { 'Red' })
        if ($cliOk) {
            Show-MenuItem 't' 'Start with Claude (terminal)' $(if ($pending.Count -gt 0) { 'Auto-runs Stage 1 ingest' } else { '' }) '[ready]' 'Green'
        }
        Show-MenuItem 'a' 'Start with Antigravity' $(if ($pending.Count -gt 0 -and $agyOk) { 'Auto-runs Stage 1 ingest' } else { '' }) $(if ($agyOk) { '[ready]' } else { '[not set up]' }) $(if ($agyOk) { 'Green' } else { 'Red' })
        Say ''

        Say '  YOUR PROJECTS' 'Cyan'
        $pinned = Get-PinnedLLMWikiRepo
        if ($pinned.linked) {
            $pst = Get-ProjectStatus $pinned -Fetch:$fetch
            $plabel = 'LLMWiki [pinned]'
            if ($pst.Branch) {
                $pbTag = if ($pst.Branch -match '^(main|master)$') { $pst.Branch } else { "test: $($pst.Branch)" }
                $plabel = "LLMWiki [pinned] ($pbTag)"
            }
            Write-Host ('  {0,2}   {1,-28} ' -f 0, $plabel) -ForegroundColor Cyan -NoNewline
            Say (Get-StatusText $pst) (Get-StatusColor $pst)
            if ($pst.Last) { Say ('        last change ' + $pst.Last) 'DarkGray' }
        } else {
            Write-Host ('  {0,2}   {1,-28} ' -f 0, 'LLMWiki [pinned]') -ForegroundColor Cyan -NoNewline
            Say 'Not linked to GitHub (press 0 to link)' 'Yellow'
        }
        if ($s.repos.Count -eq 0 -and -not $pinned) { Say "    None yet. Press 'p' to add one (paste its link)." 'DarkGray' }
        if ($fetch -and $s.repos.Count -gt 0) { Say '    Checking online for new changes...' 'DarkGray' }
        $i = 0
        foreach ($r in $s.repos) {
            $i++
            $st = Get-ProjectStatus $r -Fetch:$fetch
            $label = $r.name
            if ($st.Branch) {
                $bTag = if ($st.Branch -match '^(main|master)$') { $st.Branch } else { "test: $($st.Branch)" }
                $label = "$($r.name) ($bTag)"
            }
            Write-Host ('  {0,2}   {1,-28} ' -f $i, $label) -NoNewline
            Say (Get-StatusText $st) (Get-StatusColor $st)
            if ($st.Last) { Say ('        last change ' + $st.Last) 'DarkGray' }
        }
        $fetch = $false
        Say ''

        Say '  ACTIONS' 'Cyan'
        if ($s.repos.Count -gt 0) { Show-MenuItem '#' 'Open a project' 'See status, review, test copy, push/pull' }
        Show-MenuItem 'g' 'Get latest for all' 'Pull new online changes into every project'
        Show-MenuItem 'p' 'Add a project' 'Download a project from a GitHub link'
        Show-MenuItem 'l' 'Link a downloaded folder' 'Connect an unzipped folder to a GitHub link'
        Show-MenuItem 'i' 'Add a file to ingest' 'Drag & drop a file (copies safely to raw/)'
        Show-MenuItem 'w' 'Wiki folder & settings' 'Open folder, read rules, switch wiki'
        Show-MenuItem 'r' 'Check online again' 'Refresh ahead/behind status'
        Show-MenuItem 'e' 'Export zip to Downloads' 'Package installer or wiki backup to share'
        Show-MenuItem 's' 'Setup' 'Check or install required tools'
        Show-MenuItem 'q' 'Close LLM Wiki' 'Exit safely (nothing is lost)'
        Say ''
        try { $pick = Read-AnswerWithRefresh 'Choice (auto-refresh 30s)' 30 } catch { if (Test-Back $_) { continue } else { throw } }   # Home is the start: b just redraws
        if ($pick -eq '__REFRESH__') { continue }
        if ($pick -eq 'r' -or $pick -eq '') { $fetch = ($pick -eq 'r'); continue }
        try {
            $ingestPrompt = ''
            if ($pending.Count -gt 0) {
                $ingestPrompt = 'Read AGENTS.md and check log.md for the new item(s) waiting above the latest ingest entry (drop | or llm-wiki |). Run Stage 1 of the ingest skill now: give me 3-5 key takeaways and propose which wiki pages to create or update, then wait for my approval.'
            }
            if ($pick -eq 's') { Show-Setup }
            elseif ($pick -eq 'e') { Show-ExportScreen }
            elseif ($pick -eq 'p') { Show-AddProject }
            elseif ($pick -eq 'l') { Show-LinkFolder }
            elseif ($pick -eq 'i') { Show-DropFile $s.wikiPath }
            elseif ($pick -eq 'w') { Show-WikiScreen }
            elseif ($pick -eq 'c') {
                if ($claudeOk) { Show-Result (Open-InClaude $s.wikiPath -HasPending:($pending.Count -gt 0)) }
                else {
                    Show-Bad 'Claude Desktop is not set up yet.'
                    if (Read-YesNo 'Open the Claude Desktop download page now?') { Show-Result (Invoke-Fix 'claude') }
                }
                Wait-Enter
            }
            elseif ($pick -eq 't' -and $cliOk) {
                Show-Result (Start-ClaudeCli $s.wikiPath $s.reposPath $ingestPrompt)
                Wait-Enter
            }
            elseif ($pick -eq 'a') {
                if ($agyOk) { Show-Result (Start-Agy $s.wikiPath $s.reposPath $ingestPrompt) }
                else {
                    Show-Bad 'Antigravity (agy) is not set up yet.'
                    if (Read-YesNo 'Open the Antigravity download page now?') { Show-Result (Invoke-Fix 'agy') }
                }
                Wait-Enter
            }
            elseif ($pick -eq 'g') {
                foreach ($r in $s.repos) { Write-Host "  $($r.name): " -NoNewline; Show-Result (Invoke-GetLatest $r) }
                Wait-Enter
            } else {
                $n = 0
                if ($pick -eq '0') {
                    if ($pinned.linked) { Show-Project 'LLMWiki' }
                    else {
                        Show-Header 'Link LLMWiki to GitHub'
                        Say "  Folder: $($script:Root)" 'DarkGray'
                        $url = Read-Answer 'GitHub link for LLMWiki (b = back)'
                        if ($url -and (Test-RepoUrl $url)) {
                            Say '  Connecting LLMWiki to GitHub...' 'DarkGray'
                            & git -C $script:Root init 2>$null | Out-Null
                            & git -C $script:Root remote add origin $url 2>$null | Out-Null
                            & git -C $script:Root fetch origin 2>$null
                            if ($LASTEXITCODE -eq 0) {
                                $branches = & git -C $script:Root branch -r 2>$null
                                $branch = if ($branches -match 'origin/main') { 'main' } elseif ($branches -match 'origin/master') { 'master' } else { 'main' }
                                & git -C $script:Root branch -M $branch 2>$null | Out-Null
                                & git -C $script:Root reset --mixed "origin/$branch" 2>$null | Out-Null
                                & git -C $script:Root branch --set-upstream-to="origin/$branch" $branch 2>$null | Out-Null
                                Show-Ok "Linked LLMWiki to $url!"
                            } else {
                                Show-Bad 'Could not reach GitHub. Check the link and your internet connection.'
                            }
                            Wait-Enter
                        } elseif ($url) {
                            Show-Bad 'That does not look like a valid GitHub/Git link.'
                            Wait-Enter
                        }
                    }
                }
                elseif ([int]::TryParse($pick, [ref]$n) -and $n -ge 1 -and $n -le $s.repos.Count) { Show-Project $s.repos[$n - 1].name }
            }
        } catch { if (Test-Back $_) { Show-Cancelled } else { throw } }
    }
}

function Start-Main {
    if ($script:AppDir -match '\\AppData\\Local\\Temp\\' -or $script:AppDir -match '\.zip\\') {
        Show-Header 'One more step'
        Say '  It looks like LLM Wiki is running from inside the zip file.' 'Yellow'
        Say '  1. Close this window.'
        Say '  2. Right-click the zip file and choose "Extract All...", then "Extract".'
        Say '  3. Open the new folder and double-click "Start LLM Wiki".'
        Wait-Enter
        return
    }
    try { Get-ChildItem (Split-Path -Parent $script:AppDir) -Recurse -File | Unblock-File -ErrorAction SilentlyContinue } catch {}
    $missing = @(Get-SetupChecks | Where-Object { $_.Required -and -not $_.Ok })
    if ($missing.Count -gt 0) {
        Show-Banner 'Welcome'
        Say '  LLM Wiki keeps your code projects up to date and builds a wiki about them'
        Say '  that your AI helpers (Claude, Antigravity) can read.'
        Say ''
        Say "  First, a quick setup. It shows what's ready and what's missing,"
        Say "  and fixes each thing when you say so. Press 'a' there to do all of it."
        Wait-Enter
        Show-Setup
    }
    Show-Dashboard
}

# ---------------------------------------------------------------- self-test (no internet needed)
function Invoke-SelfTest {
    $tmp = Join-Path ([IO.Path]::GetTempPath()) ("llmwiki-test-" + [guid]::NewGuid().ToString('N').Substring(0, 8))
    $script:Root = Join-Path $tmp 'home'
    $script:SettingsPath = Join-Path $script:Root 'settings.json'
    $env:GIT_AUTHOR_NAME = 'Test Dad'; $env:GIT_AUTHOR_EMAIL = 'dad@example.com'
    $env:GIT_COMMITTER_NAME = 'Test Dad'; $env:GIT_COMMITTER_EMAIL = 'dad@example.com'
    $env:GIT_CONFIG_GLOBAL = Join-Path $tmp 'test-gitconfig'   # the real git name/email are never touched
    $script:fails = 0; $script:passes = 0
    function Check([string]$What, [bool]$Cond, [string]$Info = '') {
        if ($Cond) { $script:passes++; Show-Ok $What } else { $script:fails++; Show-Bad "$What  $Info" }
    }
    Say "Self-test in $tmp`n" 'Cyan'
    New-Item -ItemType Directory -Force -Path $tmp | Out-Null
    try {
        Check 'git is available' ([bool](Find-Command 'git'))
        Check 'banner is 5 plain-ASCII lines that fit the screen' (($script:BannerArt.Count -eq 5) -and (@($script:BannerArt | Where-Object { ($_ -notmatch '^[\x20-\x7E]*$') -or ($_.Length -gt 66) }).Count -eq 0))
        Check 'wiki workflow line fits the screen' ((2 + ($script:WikiFlow -join ' -> ').Length) -le 72)
        # name / secret helpers
        Check 'name from GitHub link' ((Get-RepoNameFromUrl 'https://github.com/someone/My-Site.git') -eq 'My-Site')
        Check 'name from Azure DevOps link' ((Get-RepoNameFromUrl 'https://org@dev.azure.com/org/Proj/_git/budget-app') -eq 'budget-app')
        Check 'name from ssh link' ((Get-RepoNameFromUrl 'git@github.com:someone/tool.git') -eq 'tool')
        Check 'secrets stripped from link' ((Remove-UrlSecrets 'https://user:tok3n@github.com/a/b.git') -eq 'https://github.com/a/b.git')
        Check 'bad link refused' (-not (Add-Project -Url 'hello there').Ok)
        Check 'quoting keeps spaces and quotes' ((ConvertTo-ArgString @('commit', '-m', 'He said "hi" ok')) -eq 'commit -m "He said \"hi\" ok"')

        # fake "online" repo
        $origin = Join-Path $tmp 'online.git'; $seed = Join-Path $tmp 'seed'
        [void](Invoke-Git @('init', '-q', '--bare', '-b', 'main', $origin) -Dir $tmp)
        [void](Invoke-Git @('clone', '-q', $origin, $seed) -Dir $tmp)
        [void](Invoke-Git @('symbolic-ref', 'HEAD', 'refs/heads/main') -Dir $seed)
        Write-TextFile (Join-Path $seed 'README.md') "# Test site`nA tiny test project.`n"
        Write-TextFile (Join-Path $seed 'page.txt') "line one`nline two`n"
        [void](Invoke-Git @('add', '-A') -Dir $seed)
        [void](Invoke-Git @('commit', '-q', '-m', 'First version') -Dir $seed)
        $pu = Invoke-Git @('push', '-q', '-u', 'origin', 'HEAD:main') -Dir $seed
        Check 'fake online project created' ($pu.Code -eq 0) $pu.Err

        # wiki + add project
        $w = Initialize-Wiki (Get-Settings).wikiPath
        $wiki = (Get-Settings).wikiPath
        Check 'wiki created' ($w.Ok -and (Test-Path (Join-Path $wiki 'AGENTS.md')) -and (Test-Path (Join-Path $wiki 'wiki\entities'))) $w.Message
        Check 'wiki is tracked by git' (Test-Path (Join-Path $wiki '.git'))
        Check 'wiki log has the date filled in' (-not ((Read-TextFile (Join-Path $wiki 'log.md')) -match '\{\{TODAY\}\}'))
        $a = Add-Project -Url $origin -Name 'test-site'
        Check 'project added (cloned)' ($a.Ok -and (Test-Path (Join-Path (Get-Settings).reposPath 'test-site\README.md'))) $a.Message
        Check 'duplicate name refused' (-not (Add-Project -Url $origin -Name 'test-site').Ok)
        $page = Join-Path $wiki 'wiki\entities\project-test-site.md'
        Check 'project page written with auto block' ((Test-Path $page) -and ((Read-TextFile $page) -match 'auto:start'))
        Check 'snapshot saved in raw/repos' (@(Get-ChildItem (Join-Path $wiki 'raw\repos\test-site') -Filter *.md).Count -eq 1)
        Check 'index lists the project' ((Read-TextFile (Join-Path $wiki 'index.md')) -match 'project-test-site\.md')
        Check 'log has the update on top' (((Read-TextFile (Join-Path $wiki 'log.md')) -split "`n" | Where-Object { $_ -match '^## \[' } | Select-Object -First 1) -match 'test-site')

        # owner notes outside the auto block survive an update
        Write-TextFile $page ((Read-TextFile $page) + "`nMY OWN NOTE`n")

        $repo = Get-Repo 'test-site'
        $st = Get-ProjectStatus $repo -Fetch
        Check 'status: up to date' ((Get-StatusText $st) -eq 'Up to date') (Get-StatusText $st)

        # edit + send
        Write-TextFile (Join-Path $repo.path 'page.txt') "line one`nline two changed by dad`n"
        $st = Get-ProjectStatus $repo
        Check 'status: 1 file changed' ($st.Changed.Count -eq 1) (Get-StatusText $st)
        $snd = Send-Changes -Repo $repo -Note 'Dad edited "line two"'
        Check 'send my changes' $snd.Ok $snd.Message
        $onlineMsg = (Invoke-Git @('log', '-1', '--pretty=format:%s', 'main') -Dir $origin).Out
        Check 'change is online with the note' ($onlineMsg -eq 'Dad edited "line two"') $onlineMsg
        Check 'note outside auto block kept' ((Read-TextFile $page) -match 'MY OWN NOTE')
        Check 'second snapshot after sending' (@(Get-ChildItem (Join-Path $wiki 'raw\repos\test-site') -Filter *.md).Count -eq 2)

        # someone else sends a change -> get latest
        [void](Invoke-Git @('pull', '-q') -Dir $seed)
        Write-TextFile (Join-Path $seed 'new-file.txt') "added by Aaron`n"
        [void](Invoke-Git @('add', '-A') -Dir $seed); [void](Invoke-Git @('commit', '-q', '-m', 'Aaron adds a file') -Dir $seed); [void](Invoke-Git @('push', '-q') -Dir $seed)
        $st = Get-ProjectStatus $repo -Fetch
        Check 'status: 1 new change to get' ($st.Behind -eq 1) (Get-StatusText $st)
        $g = Invoke-GetLatest $repo
        Check 'get latest' ($g.Ok -and (Test-Path (Join-Path $repo.path 'new-file.txt'))) $g.Message

        # both change the same line -> get latest must leave everything untouched
        Write-TextFile (Join-Path $seed 'page.txt') "line one`nAARON's version`n"
        [void](Invoke-Git @('commit', '-q', '-am', 'Aaron edits line two') -Dir $seed); [void](Invoke-Git @('push', '-q') -Dir $seed)
        Write-TextFile (Join-Path $repo.path 'page.txt') "line one`nDAD's version`n"
        [void](Invoke-Git @('commit', '-q', '-am', 'Dad edits line two') -Dir $repo.path)
        $before = (Invoke-Git @('rev-parse', 'HEAD') -Dir $repo.path).Out
        $g2 = Invoke-GetLatest $repo
        $after = (Invoke-Git @('rev-parse', 'HEAD') -Dir $repo.path).Out
        Check 'conflict: get latest says stop' ((-not $g2.Ok) -and $g2.Message -match 'same lines') $g2.Message
        Check 'conflict: nothing changed, not stuck' (($before -eq $after) -and -not (Test-Path (Join-Path $repo.path '.git\MERGE_HEAD')))
        Check "conflict: dad's text still there" ((Read-TextFile (Join-Path $repo.path 'page.txt')) -match "DAD's version")
        $s3 = Send-Changes -Repo $repo -Note 'unused'
        Check 'conflict: send refuses, keeps work saved locally' ((-not $s3.Ok) -and $s3.Message -match 'saved on this computer') $s3.Message

        # unsent edit that would be overwritten -> refuse, nothing lost
        [void](Invoke-Git @('reset', '-q', '--hard', 'origin/main') -Dir $repo.path)
        Write-TextFile (Join-Path $seed 'page.txt') "line one`nAARON again`n"
        [void](Invoke-Git @('commit', '-q', '-am', 'Aaron again') -Dir $seed); [void](Invoke-Git @('push', '-q') -Dir $seed)
        Write-TextFile (Join-Path $repo.path 'page.txt') "line one`nunsent dad edit`n"
        $g3 = Invoke-GetLatest $repo
        Check 'unsent edit: get latest refuses' ((-not $g3.Ok) -and $g3.Message -match 'Send your changes first') $g3.Message
        Check 'unsent edit: still there' ((Read-TextFile (Join-Path $repo.path 'page.txt')) -match 'unsent dad edit')

        # b = back and q = quit at every question: type answers into the real screens
        $script:InputQueue = New-Object System.Collections.Queue
        function Feed([string[]]$Keys) { $script:InputQueue.Clear(); foreach ($k in $Keys) { $script:InputQueue.Enqueue($k) } }
        function Get-Signal([scriptblock]$Sb) { try { $null = & $Sb 6>$null; return 'none' } catch { return "$($_.Exception.Message)" } }
        Feed @('b');   Check 'typed b means back' ((Get-Signal { Read-Answer 'x' }) -eq 'CH:BACK')
        Feed @(' Q '); Check 'typed q means close (any case, spaces ok)' ((Get-Signal { Read-Answer 'x' }) -eq 'CH:QUIT')
        Feed @('B');   Check 'b works at a yes/no question' ((Get-Signal { Read-YesNo 'x' }) -eq 'CH:BACK')
        Feed @('q');   Check 'q works at a yes/no question' ((Get-Signal { Read-YesNo 'x' }) -eq 'CH:QUIT')
        $headBefore = (Invoke-Git @('rev-parse', 'HEAD') -Dir $repo.path).Out
        Feed @('c', 'b', 'b')
        $sig = Get-Signal { Show-Project 'test-site' }
        $headAfter = (Invoke-Git @('rev-parse', 'HEAD') -Dir $repo.path).Out
        Check 'project: b at the note cancels sending, b again goes back' (($sig -eq 'none') -and ($headBefore -eq $headAfter) -and ((Read-TextFile (Join-Path $repo.path 'page.txt')) -match 'unsent dad edit')) $sig
        Feed @('x', 'n', 'q')
        Check 'project: q closes from inside a project, nothing removed' (((Get-Signal { Show-Project 'test-site' }) -eq 'CH:QUIT') -and [bool](Get-Repo 'test-site'))
        $countBefore = @((Get-Settings).repos).Count
        Feed @('p', 'b', 'q')
        Check 'home: b at the link goes back home, q closes' (((Get-Signal { Show-Dashboard }) -eq 'CH:QUIT') -and (@((Get-Settings).repos).Count -eq $countBefore))
        Feed @('4', 'Dad', 'b', 'b')
        Check 'setup: b at the email saves nothing, b again goes back' (((Get-Signal { Show-Setup }) -eq 'none') -and -not (Get-GitConfig 'user.name'))
        $wikiBefore = (Get-Settings).wikiPath
        Feed @('7', 'b', 'b')
        Check 'wiki: b at the folder path keeps the same wiki' (((Get-Signal { Show-WikiScreen }) -eq 'none') -and ((Get-Settings).wikiPath -eq $wikiBefore))
        $script:InputQueue = $null

        # remove from list keeps files
        $rm = Remove-ProjectFromList 'test-site'
        Check 'remove keeps the folder' ($rm.Ok -and (Test-Path $repo.path) -and -not (Get-Repo 'test-site'))
        Check 'settings saved as JSON' ([bool]((Read-TextFile $script:SettingsPath) | ConvertFrom-Json))

        # installer: test shortcut (not the real desktop), run twice like an update
        $lnkTest = Join-Path $tmp 'LLM Wiki test.lnk'
        $i1 = Install-App -ShortcutPath $lnkTest
        $i2 = Install-App -ShortcutPath $lnkTest
        $prog = Get-InstallDir
        Check 'install copies the program' ($i1.Ok -and $i2.Ok -and (Test-Path (Join-Path $prog 'app\LLMWiki.ps1')) -and (Test-Path (Join-Path $prog 'Start LLM Wiki.cmd')))
        Check 'reinstall does not nest folders' (-not (Test-Path (Join-Path $prog 'app\app')))
        $link = (New-Object -ComObject Shell.Application).Namespace($tmp).ParseName((Split-Path $lnkTest -Leaf)).GetLink
        $icoLoc = ''; [void]$link.GetIconLocation([ref]$icoLoc)
        Check 'icon opens PowerShell with LLMWiki.ps1' (($link.Path -match 'powershell\.exe$') -and ($link.Arguments -match 'LLMWiki\.ps1')) "$($link.Path) $($link.Arguments)"
        Check 'icon uses the LLM Wiki picture' ($icoLoc -match 'llmwiki\.ico$') $icoLoc

        # a wiki he already has, inside another git folder (we must never commit into that one)
        $outer = Join-Path $tmp 'outer'
        $mine = Join-Path $outer 'My Wiki'
        New-Item -ItemType Directory -Force -Path $mine | Out-Null
        [void](Invoke-Git @('init', '-q') -Dir $outer)
        Write-TextFile (Join-Path $mine 'AGENTS.md') "MY OWN RULES`n"
        Write-TextFile (Join-Path $mine 'notes.md') "my notes`n"
        $cw = Connect-ExistingWiki ('"' + $mine + '"')
        Check 'connect: pasted "Copy as path" quotes handled' ($cw.Ok -and ((Get-Settings).wikiPath -eq $mine)) "$($cw.Message) / $((Get-Settings).wikiPath)"
        $rep = @(Get-WikiReport $mine)
        Check 'connect: report sees AGENTS.md, misses index.md' ((($rep | Where-Object { $_.Rel -eq 'AGENTS.md' }).Ok) -and -not (($rep | Where-Object { $_.Rel -eq 'index.md' }).Ok))
        $gw = Add-WikiGaps $mine
        Check 'connect: missing pieces added' ($gw.Ok -and (Test-Path (Join-Path $mine 'index.md')) -and (Test-Path (Join-Path $mine 'raw\repos')))
        Check 'connect: his AGENTS.md untouched' ((Read-TextFile (Join-Path $mine 'AGENTS.md')) -eq "MY OWN RULES`n")
        Check 'connect: his notes untouched' ((Read-TextFile (Join-Path $mine 'notes.md')) -eq "my notes`n")
        Check 'connect: LLM Wiki rules recommended' (Test-NeedsRulesPointer $mine)
        [void](Add-AgentsPointer $mine); [void](Add-AgentsPointer $mine)
        $agentsText = Read-TextFile (Join-Path $mine 'AGENTS.md')
        Check 'connect: pointer added once, his text kept' ($agentsText.StartsWith('MY OWN RULES') -and ([regex]::Matches($agentsText, 'LLM-WIKI-RULES\.md').Count -eq 1) -and (Test-Path (Join-Path $mine 'LLM-WIKI-RULES.md')))
        Check 'connect: no longer recommends the pointer' (-not (Test-NeedsRulesPointer $mine))
        Save-WikiChange $mine 'must not commit'
        Check 'connect: nothing committed into the outer git folder' ((Invoke-Git @('rev-parse', '--verify', '-q', 'HEAD') -Dir $outer).Code -ne 0)
        $eh = Enable-WikiHistory $mine
        Check 'connect: change history turned on' ($eh.Ok -and (Test-Path (Join-Path $mine '.git')))
        Check 'connect: bad path refused' (-not (Connect-ExistingWiki (Join-Path $tmp 'nope')).Ok)
        Check 'connect: whole drive refused' (-not (Connect-ExistingWiki 'C:\').Ok)
        Check 'OneDrive folder detected' (Test-OneDrivePath 'C:\Users\x\OneDrive - Home\Wiki')

        # log entry in a log with its own format goes under the title
        $lg = Join-Path $tmp 'loglike'
        Write-TextFile (Join-Path $lg 'log.md') "# My diary`nold stuff`n"
        Add-LogEntry $lg '## [2026-01-01] test | entry'
        $ll = (Read-TextFile (Join-Path $lg 'log.md')) -split "`n"
        Check 'log entry goes under the title' (($ll[0] -eq '# My diary') -and ($ll[2] -eq '## [2026-01-01] test | entry') -and ($ll -contains 'old stuff'))
    }
    catch { $script:fails++; Show-Bad ("Self-test crashed: " + $_.Exception.Message + ' at line ' + $_.InvocationInfo.ScriptLineNumber) }
    finally { try { Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue } catch {} }
    Say ''
    if ($script:fails -eq 0) { Say "ALL $($script:passes) CHECKS PASSED" 'Green'; return 0 }
    Say "$($script:fails) FAILED, $($script:passes) passed" 'Red'
    return 1
}

# ---------------------------------------------------------------- go
if ($SelfTest) { exit (Invoke-SelfTest) }
try { Start-Main }
catch {
    if ((Test-Quit $_) -or (Test-Back $_)) {
        Say ''
        Say '  LLM Wiki is closed. Open it again any time with the "LLM Wiki" icon on your desktop.' 'Cyan'
        Start-Sleep -Seconds 2
        exit 0
    }
    Say ''
    Show-Bad ("Something unexpected went wrong: " + $_.Exception.Message)
    Say '  Take a photo of this screen and send it to Aaron.' 'Yellow'
    Say ('  (line ' + $_.InvocationInfo.ScriptLineNumber + ')') 'DarkGray'
    Wait-Enter
    exit 1
}
