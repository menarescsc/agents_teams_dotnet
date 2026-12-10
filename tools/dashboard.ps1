# Monitor lateral de .NET Agent Team 2.3.0 (telemetria de Claude Code)
param(
    [string]$ProjectPath = (Get-Location).Path,
    [int]$RefreshSeconds = 1,
    [int]$MaxContextTokens = 200000,
    [string]$LockFile = ''
)

$ErrorActionPreference = 'SilentlyContinue'
$Width        = 30
$SessionStart = (Get-Date).AddSeconds(-5)
$ProjectPath  = $ProjectPath.TrimEnd('\')
$ProjectKey   = $ProjectPath -replace '[^A-Za-z0-9]', '-'
$ClaudeProjects = Join-Path $env:USERPROFILE '.claude\projects'

$Offsets = @{}   # archivo -> bytes ya leidos
$Usage   = @{}   # id de mensaje -> @(entrada, salida, cache)  (deduplicado)
$Live    = @{ Ctx = 0; Agent = 'orquestador'; Route = '-'; QA = 'PEND'; Sec = 'PEND' }
$KnownAgents = @('00-analyst', '01-architect', '02-backend', '03-frontend', '04b-secops', '04-qa', '05-reviewer')
$Pairs = @(
    @('orquestador', '00-analyst'),
    @('01-architect', '02-backend'),
    @('03-frontend', '04-qa'),
    @('04b-secops', '05-reviewer')
)
try { [Console]::CursorVisible = $false } catch {}

function Get-ProjectLogDir {
    if (-not (Test-Path -LiteralPath $ClaudeProjects)) { return $null }
    $match = Get-ChildItem -LiteralPath $ClaudeProjects -Directory | Where-Object { $_.Name -ieq $ProjectKey } | Select-Object -First 1
    if ($match) { return $match.FullName }
    return $null
}

# Lee solo lo nuevo de cada archivo y avanza hasta el ultimo salto de linea completo
function Read-NewLines([string]$Path) {
    $offset = [int64]0
    if ($Offsets.ContainsKey($Path)) { $offset = [int64]$Offsets[$Path] }
    $fs = $null
    try {
        $fs  = [IO.File]::Open($Path, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::ReadWrite)
        $len = $fs.Length
        if ($len -lt $offset) { $offset = [int64]0 }
        if ($len -le $offset) { return }
        [void]$fs.Seek($offset, [IO.SeekOrigin]::Begin)
        $count = [int][Math]::Min($len - $offset, 16MB)
        $buf   = New-Object byte[] $count
        $read  = 0
        while ($read -lt $count) {
            $n = $fs.Read($buf, $read, $count - $read)
            if ($n -le 0) { break }
            $read += $n
        }
        if ($read -le 0) { return }
        $last = [Array]::LastIndexOf($buf, [byte]10, $read - 1)
        if ($last -lt 0) { return }
        $Offsets[$Path] = $offset + $last + 1
        $text = [Text.Encoding]::UTF8.GetString($buf, 0, $last)
        return ($text -split '\r?\n')
    } catch {
        return
    } finally {
        if ($fs) { $fs.Dispose() }
    }
}

function Update-FromLine([string]$Line, [bool]$IsMain) {
    if ([string]::IsNullOrWhiteSpace($Line)) { return }
    $isSide = $Line -match '"isSidechain"\s*:\s*true'
    if ($Line -match '"usage"\s*:') {
        try {
            $j = $Line | ConvertFrom-Json
            $m = $j.message
            $u = if ($m -and $m.usage) { $m.usage } else { $j.usage }
            if ($u) {
                $id = if ($m -and $m.id) { [string]$m.id } elseif ($j.uuid) { [string]$j.uuid } else { [guid]::NewGuid().ToString() }
                $in = [int64]$u.input_tokens
                $cc = [int64]$u.cache_creation_input_tokens
                $cr = [int64]$u.cache_read_input_tokens
                $Usage[$id] = @(($in + $cc), [int64]$u.output_tokens, $cr)
                if ($IsMain -and -not $isSide) { $Live.Ctx = $in + $cc + $cr }
            }
        } catch {}
    }
    if ($IsMain -and -not $isSide) {
        if ($Line -match '"subagent_type"\s*:\s*"([^"]+)"') {
            $sub = $Matches[1]
            foreach ($k in $KnownAgents) { if ($sub -match [regex]::Escape($k)) { $Live.Agent = $k; break } }
        }
        if ($Line -match '\[ROUTE:\s*(Full-Cycle|Fast-Track|UI-Hotfix)\]') {
            if ($Live.Route -ne $Matches[1]) { $Live.QA = 'PEND'; $Live.Sec = 'PEND' }
            $Live.Route = $Matches[1]
        }
    }
    if ($Line -match 'QA_VERDICT:\s*(PASS|FAIL)')  { $Live.QA  = $Matches[1] }
    if ($Line -match 'SEC_VERDICT:\s*(PASS|FAIL)') { $Live.Sec = $Matches[1] }
    if ($Line -match 'REVIEW_VERDICT:\s*PASS')     { $Live.Agent = 'orquestador' }
}

function Update-Telemetry {
    $dir = Get-ProjectLogDir
    if (-not $dir) { return }
    $files = @(Get-ChildItem -LiteralPath $dir -Filter '*.jsonl' -Recurse -File | Where-Object { $_.LastWriteTime -ge $SessionStart })
    if ($files.Count -eq 0) { return }
    $main = $files | Where-Object { $_.FullName -notmatch '[\\/]subagents[\\/]' } | Sort-Object LastWriteTime -Descending | Select-Object -First 1
    foreach ($f in $files) {
        $isMain = [bool]($main -and $f.FullName -eq $main.FullName)
        foreach ($line in (Read-NewLines $f.FullName)) { Update-FromLine $line $isMain }
    }
}

function Get-TaskStats {
    $r = @{ Total = 0; Done = 0; Next = '-' }
    $file = Join-Path $ProjectPath 'TASKS.md'
    if (-not (Test-Path -LiteralPath $file)) { return $r }
    $text = ''
    try {
        $fs = [IO.File]::Open($file, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::ReadWrite)
        $sr = New-Object IO.StreamReader($fs, [Text.Encoding]::UTF8)
        $text = $sr.ReadToEnd()
        $sr.Dispose()
    } catch { return $r }
    foreach ($l in ($text -split '\r?\n')) {
        if ($l -match '^\s*[-*]\s*\[( |x|X)\]\s*(.+)$') {
            $r.Total++
            if ($Matches[1] -ne ' ') { $r.Done++ }
            elseif ($r.Next -eq '-') { $r.Next = ($Matches[2] -replace '\*', '').Trim() }
        }
    }
    return $r
}

function Format-Line([string]$Text) {
    if ($null -eq $Text) { $Text = '' }
    if ($Text.Length -gt $Width) { $Text = $Text.Substring(0, $Width - 2) + '..' }
    return $Text.PadRight($Width)
}

function Format-Tokens([double]$N) {
    if ($N -ge 1e6) { return ('{0:0.0}M' -f ($N / 1e6)) }
    if ($N -ge 1e3) { return ('{0:0}k' -f ($N / 1e3)) }
    return ('{0:0}' -f $N)
}

function Get-Bar([double]$Pct, [int]$W = 10) {
    $p = [Math]::Max(0, [Math]::Min(100, $Pct))
    $f = [int][Math]::Round($p / 100 * $W)
    return ('#' * $f) + ('-' * ($W - $f))
}

Clear-Host
while ($true) {
    if ($LockFile -and -not (Test-Path -LiteralPath $LockFile)) { break }

    Update-Telemetry
    $tasks = Get-TaskStats
    $inT = 0; $outT = 0; $caT = 0
    foreach ($v in $Usage.Values) { $inT += $v[0]; $outT += $v[1]; $caT += $v[2] }
    $ctxPct  = if ($MaxContextTokens -gt 0) { [Math]::Min(100, [Math]::Round($Live.Ctx * 100.0 / $MaxContextTokens, 1)) } else { 0 }
    $taskPct = if ($tasks.Total -gt 0) { [Math]::Round($tasks.Done * 100.0 / $tasks.Total) } else { 0 }
    $proj    = Split-Path -Leaf $ProjectPath

    try { [Console]::SetCursorPosition(0, 0) } catch { Clear-Host }

    Write-Host (Format-Line ('== TEAM 2.3.0 [' + (Get-Date -Format 'HH:mm:ss') + ']')) -ForegroundColor Cyan
    Write-Host (Format-Line ($proj + ' | ' + $Live.Route)) -ForegroundColor Yellow

    $cCol = if ($ctxPct -lt 60) { 'Green' } elseif ($ctxPct -lt 85) { 'Yellow' } else { 'Red' }
    Write-Host (Format-Line ('Ctx [{0}] {1}%' -f (Get-Bar $ctxPct), $ctxPct)) -ForegroundColor $cCol
    Write-Host (Format-Line ('In:{0} Out:{1} Ca:{2}' -f (Format-Tokens $inT), (Format-Tokens $outT), (Format-Tokens $caT))) -ForegroundColor Gray
    Write-Host (Format-Line ('Tsk [{0}] {1}% ({2}/{3})' -f (Get-Bar $taskPct), $taskPct, $tasks.Done, $tasks.Total)) -ForegroundColor Green
    Write-Host (Format-Line ('Sig: ' + $tasks.Next)) -ForegroundColor DarkGray

    Write-Host (Format-Line '-------- AGENTES --------') -ForegroundColor DarkCyan
    foreach ($p in $Pairs) {
        $a1  = if ($Live.Agent -eq $p[0]) { '> ' + $p[0] } else { '  ' + $p[0] }
        $a2  = if ($Live.Agent -eq $p[1]) { '> ' + $p[1] } else { '  ' + $p[1] }
        $row = '{0,-15}{1,-15}' -f $a1, $a2
        $col = if ($Live.Agent -eq $p[0] -or $Live.Agent -eq $p[1]) { 'Green' } else { 'DarkGray' }
        Write-Host (Format-Line $row) -ForegroundColor $col
    }

    $qCol = if ($Live.QA -eq 'PASS' -and $Live.Sec -eq 'PASS') { 'Green' } elseif ($Live.QA -eq 'FAIL' -or $Live.Sec -eq 'FAIL') { 'Red' } else { 'White' }
    Write-Host (Format-Line ('QA: ' + $Live.QA + '  |  Sec: ' + $Live.Sec)) -ForegroundColor $qCol

    Start-Sleep -Seconds $RefreshSeconds
}
