<#
==============================================================================
 LIMPIEZA TOTAL DE .NET AGENT TEAM (v2.1 y v2.2)
 Elimina del PC todo lo instalado por las versiones anteriores para poder
 reinstalar desde cero. Hace copia de seguridad de cada archivo que modifica.

 Uso recomendado (primero simular, luego ejecutar):
   powershell -NoProfile -ExecutionPolicy Bypass -File .\limpiar-dotnet-agent-team.ps1 -DryRun
   powershell -NoProfile -ExecutionPolicy Bypass -File .\limpiar-dotnet-agent-team.ps1

 Parametros:
   -RepoDir      Carpeta del repositorio generado (por defecto C:\repo_bot).
   -ProjectPath  Una o varias soluciones .NET donde instalaste en modo Local.
   -RemoveMcp    Quita tambien los MCP context7 y engram (Claude y OpenCode).
   -DryRun       Solo muestra lo que haria, sin borrar ni modificar nada.

 Cierra antes Claude Code, OpenCode y el monitor lateral.
==============================================================================
#>
[CmdletBinding()]
param(
    [string]$RepoDir = 'C:\repo_bot',
    [string[]]$ProjectPath = @(),
    [switch]$RemoveMcp,
    [switch]$DryRun
)

$ErrorActionPreference = 'Stop'
$U         = $env:USERPROFILE
$Stamp     = Get-Date -Format 'yyyyMMdd-HHmmss'
$BackupDir = Join-Path $U "dotnet-agent-team-limpieza-$Stamp"
$Utf8NoBom = New-Object System.Text.UTF8Encoding($false)
$Utf8Bom   = New-Object System.Text.UTF8Encoding($true)
$script:Changes = 0

$Agents   = @('dotnet-orchestrator', '00-analyst', '01-architect', '02-backend', '03-frontend', '04-qa', '04b-secops', '05-reviewer')
$Skills   = @('ub-mode', 'step-by-step-tasks', 'dotnet-sql-stored-procedures', 'dotnet-efcore-sql', 'dotnet-clean-api',
              'dotnet-blazor-ui', 'dotnet-testing-qa', 'dotnet-e2e-playwright', 'dotnet-root-cause-debug', 'dotnet-appsec-osint',
              'dotnet-appsec-owasp', 'dotnet-secops-supplychain', 'dotnet-auth-identity', 'dotnet-realtime-background', 'dotnet-observability-logging', 'dotnet-resilience-performance')
$Commands = @('dev-cycle', 'init-memoria', 'eliminar_agent')
$OurRules = @(
    'Bash(dotnet test *)', 'Bash(dotnet build *)', 'Bash(dotnet list *)', 'Bash(git status*)', 'Bash(git diff*)', 'Bash(git push*)',
    'Bash(dotnet build:*)', 'Bash(dotnet test:*)', 'Bash(dotnet restore:*)', 'Bash(dotnet list package:*)',
    'Bash(git status:*)', 'Bash(git diff:*)', 'Bash(git push:*)'
)
$OurExcludes = @('ARCHITECT_SPEC.md', 'TASKS.md', '.local-memory-net/LAST_SESSION.md', '.local-memory-net/LIVE_STATUS.json',
                 '.local-memory-net/archive/', '.opencode/', '.claude/', '.pi/', '.mcp.json')

# ------------------------------------------------------------------ utilidades
function Say([string]$Text, [string]$Color = 'Gray') { Write-Host $Text -ForegroundColor $Color }

function Backup-File([string]$Path) {
    if ($DryRun -or -not (Test-Path -LiteralPath $Path -PathType Leaf)) { return }
    if (-not (Test-Path -LiteralPath $BackupDir)) { New-Item -ItemType Directory -Path $BackupDir -Force | Out-Null }
    $safe = ($Path -replace '[:\\/]+', '_').Trim('_')
    Copy-Item -LiteralPath $Path -Destination (Join-Path $BackupDir $safe) -Force
}

function Save-Text([string]$Path, [string]$Text) {
    $bytes  = [IO.File]::ReadAllBytes($Path)
    $hadBom = ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF)
    $enc    = if ($hadBom) { $Utf8Bom } else { $Utf8NoBom }
    [IO.File]::WriteAllText($Path, $Text, $enc)
}

function Remove-Target([string]$Path) {
    if (-not (Test-Path -LiteralPath $Path)) { return }
    $script:Changes++
    if ($DryRun) { Say "  [SIMULACION] borraria: $Path" 'Yellow'; return }
    try {
        Remove-Item -LiteralPath $Path -Recurse -Force
        Say "  borrado: $Path" 'Green'
    } catch {
        Say "  [ERROR] no se pudo borrar $Path (esta en uso?): $($_.Exception.Message)" 'Red'
    }
}

function Move-Backups([string]$Source) {
    if (-not (Test-Path -LiteralPath $Source)) { return }
    $script:Changes++
    $dest = Join-Path $BackupDir ('backups-previos_' + (Split-Path -Leaf (Split-Path -Parent $Source)) + '_' + (Split-Path -Leaf $Source))
    if ($DryRun) { Say "  [SIMULACION] moveria copias antiguas: $Source -> $dest" 'Yellow'; return }
    if (-not (Test-Path -LiteralPath $BackupDir)) { New-Item -ItemType Directory -Path $BackupDir -Force | Out-Null }
    Move-Item -LiteralPath $Source -Destination $dest -Force
    Say "  copias antiguas conservadas en: $dest" 'Green'
}

function ConvertTo-HashtableCompat($InputObject) {
    if ($null -eq $InputObject) { return $null }
    if ($InputObject -is [string]) { return $InputObject }
    if ($InputObject -is [System.Collections.IDictionary]) { return $InputObject }
    if ($InputObject -is [System.Management.Automation.PSCustomObject]) {
        $h = [ordered]@{}
        foreach ($p in $InputObject.PSObject.Properties) { $h[$p.Name] = ConvertTo-HashtableCompat $p.Value }
        return $h
    }
    if ($InputObject -is [System.Collections.IEnumerable]) {
        $list = @()
        foreach ($i in $InputObject) { $list += , (ConvertTo-HashtableCompat $i) }
        return , $list
    }
    return $InputObject
}

function Read-JsonObject([string]$Path) {
    $raw = [IO.File]::ReadAllText($Path)
    if ([string]::IsNullOrWhiteSpace($raw)) { return $null }
    $obj = ConvertTo-HashtableCompat ($raw | ConvertFrom-Json)
    if ($obj -isnot [System.Collections.IDictionary]) { return $null }
    return $obj
}

function Save-JsonObject([string]$Path, $Object) {
    Save-Text $Path ((ConvertTo-Json -InputObject $Object -Depth 32) + "`r`n")
}

# ------------------------------------------------------------------ limpiezas
function Clear-TeamBase([string]$Base) {
    if (-not (Test-Path -LiteralPath $Base)) { return }
    foreach ($sub in 'agents', 'agent') { foreach ($a in $Agents) { Remove-Target (Join-Path $Base "$sub\$a.md") } }
    foreach ($sub in 'skills', 'skill') { foreach ($s in $Skills) { Remove-Target (Join-Path $Base "$sub\$s") } }
    foreach ($sub in 'commands', 'command', 'prompts') { foreach ($c in $Commands) { Remove-Target (Join-Path $Base "$sub\$c.md") } }
}

# Quita el bloque del equipo en CLAUDE.md / AGENTS.md. Funciona con marcadores
# HTML (v2.2) y, si la v2.1 los perdio, por el titulo "## .NET Agent Team v2.x"
# hasta el siguiente titulo que no sea "Motor de Memoria".
function Clear-MemoryFile([string]$Path) {
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { return }
    $raw   = [IO.File]::ReadAllText($Path)
    $lines = $raw -split '\r?\n'
    $keep  = New-Object System.Collections.Generic.List[string]
    $gone  = New-Object System.Collections.Generic.List[string]
    $skip  = $false
    foreach ($l in $lines) {
        if ($l -match '<!--.*DOTNET.*-->') {
            $gone.Add($l)
            $skip = ($l -match 'BEGIN|START|INICIO')
            continue
        }
        if ($l -match '^\s*#{1,3}\s*\.NET Agent Team') { $skip = $true; $gone.Add($l); continue }
        if ($skip -and $l -match '^\s*#{1,6}\s' -and $l -notmatch 'Motor de Memoria') { $skip = $false }
        if ($skip) { $gone.Add($l) } else { $keep.Add($l) }
    }
    if ($gone.Count -eq 0) { return }
    $script:Changes++
    if ($DryRun) {
        Say "  [SIMULACION] quitaria $($gone.Count) lineas de: $Path" 'Yellow'
        foreach ($g in $gone) { Say "      - $g" 'DarkGray' }
        return
    }
    Backup-File $Path
    $text = (($keep -join "`r`n").Trim())
    if ([string]::IsNullOrWhiteSpace($text)) {
        Remove-Item -LiteralPath $Path -Force
        Say "  borrado (solo contenia el bloque del equipo): $Path" 'Green'
    } else {
        Save-Text $Path ($text + "`r`n")
        Say "  bloque del equipo quitado de: $Path" 'Green'
    }
}

function Clear-ProfileFile([string]$Path) {
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { return }
    $lines = [IO.File]::ReadAllText($Path) -split '\r?\n'
    $keep  = New-Object System.Collections.Generic.List[string]
    $gone  = 0
    $skip  = $false
    foreach ($l in $lines) {
        if ($l -match '^\s*#?\s*BEGIN DOTNET-(STUDIO-ALIAS|AGENT-TEAM)') { $skip = $true; $gone++; continue }
        if ($l -match '^\s*#?\s*END DOTNET-(STUDIO-ALIAS|AGENT-TEAM)')   { $skip = $false; $gone++; continue }
        if ($skip -or $l -match '^\s*function\s+(claude|opencode)-team\b') { $gone++; continue }
        $keep.Add($l)
    }
    if ($gone -eq 0) { return }
    $script:Changes++
    if ($DryRun) { Say "  [SIMULACION] quitaria $gone lineas (alias claude-team/opencode-team) de: $Path" 'Yellow'; return }
    Backup-File $Path
    $text = ($keep -join "`r`n").Trim()
    if ([string]::IsNullOrWhiteSpace($text)) {
        Remove-Item -LiteralPath $Path -Force
        Say "  borrado (solo contenia los alias): $Path" 'Green'
    } else {
        Save-Text $Path ($text + "`r`n")
        Say "  alias quitados de: $Path" 'Green'
    }
}

function Clear-ClaudeRules([string]$Path) {
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { return }
    try { $json = Read-JsonObject $Path } catch { Say "  [AVISO] no se pudo leer $Path; revisa los permisos a mano." 'Yellow'; return }
    if (-not $json -or -not $json.Contains('permissions') -or $json['permissions'] -isnot [System.Collections.IDictionary]) { return }
    $perm = $json['permissions']
    $removed = @()
    foreach ($k in 'allow', 'deny') {
        if (-not $perm.Contains($k) -or $null -eq $perm[$k]) { continue }
        $before = @($perm[$k])
        $after  = @($before | Where-Object { $OurRules -notcontains [string]$_ })
        if ($after.Count -ne $before.Count) {
            $removed += @($before | Where-Object { $OurRules -contains [string]$_ } | ForEach-Object { "$k : $_" })
            $perm[$k] = $after
        }
    }
    if ($removed.Count -eq 0) { return }
    $script:Changes++
    if ($DryRun) { Say "  [SIMULACION] quitaria permisos de $Path -> $($removed -join ' | ')" 'Yellow'; return }
    Backup-File $Path
    Save-JsonObject $Path $json
    Say "  permisos del equipo quitados de: $Path" 'Green'
}

function Clear-JsonMcp([string]$Path, [string]$ContainerKey) {
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { return }
    try { $json = Read-JsonObject $Path } catch { Say "  [AVISO] $Path no es JSON estandar; revisa los MCP a mano." 'Yellow'; return }
    if (-not $json -or -not $json.Contains($ContainerKey) -or $json[$ContainerKey] -isnot [System.Collections.IDictionary]) { return }
    $found = @('context7', 'engram') | Where-Object { $json[$ContainerKey].Contains($_) }
    if (-not $found) { return }
    $script:Changes++
    if ($DryRun) { Say "  [SIMULACION] quitaria MCP ($($found -join ', ')) de: $Path" 'Yellow'; return }
    Backup-File $Path
    foreach ($n in $found) { $json[$ContainerKey].Remove($n) }
    Save-JsonObject $Path $json
    Say "  MCP ($($found -join ', ')) quitados de: $Path" 'Green'
}

function Clear-ClaudeMcpCli {
    if (-not (Get-Command claude -ErrorAction SilentlyContinue)) {
        Say "  [AVISO] 'claude' no esta en el PATH; si registraste context7/engram, quitalos con: claude mcp remove context7 -s user" 'Yellow'
        return
    }
    $prev = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        foreach ($n in 'context7', 'engram') {
            & claude mcp get $n 2>&1 | Out-Null
            if ($LASTEXITCODE -ne 0) { continue }
            $script:Changes++
            if ($DryRun) { Say "  [SIMULACION] ejecutaria: claude mcp remove $n -s user" 'Yellow'; continue }
            & claude mcp remove $n -s user 2>&1 | Out-Null
            if ($LASTEXITCODE -eq 0) { Say "  MCP '$n' quitado de Claude (user)." 'Green' }
            else { Say "  [AVISO] no se pudo quitar '$n' en scope user; prueba: claude mcp remove $n" 'Yellow' }
        }
    } finally { $ErrorActionPreference = $prev }
}

function Clear-GitExclude([string]$Root) {
    $file = Join-Path $Root '.git\info\exclude'
    if (-not (Test-Path -LiteralPath $file -PathType Leaf)) { return }
    $lines = [IO.File]::ReadAllText($file) -split '\r?\n'
    $keep  = @($lines | Where-Object { $OurExcludes -notcontains $_.Trim() })
    if ($keep.Count -eq $lines.Count) { return }
    $script:Changes++
    if ($DryRun) { Say "  [SIMULACION] quitaria $($lines.Count - $keep.Count) entradas de: $file" 'Yellow'; return }
    Backup-File $file
    Save-Text $file ((($keep -join "`n").TrimEnd()) + "`n")
    Say "  entradas del equipo quitadas de: $file" 'Green'
}

# ------------------------------------------------------------------ ejecucion
Write-Host ('=' * 70) -ForegroundColor Cyan
Write-Host ('  LIMPIEZA .NET AGENT TEAM' + $(if ($DryRun) { '  (SIMULACION: no se cambia nada)' } else { '' })) -ForegroundColor Cyan
Write-Host ('=' * 70) -ForegroundColor Cyan

$running = Get-Process -Name 'claude', 'opencode' -ErrorAction SilentlyContinue
if ($running -and -not $DryRun) {
    Say '[AVISO] Claude Code u OpenCode estan abiertos. Cierralos para evitar archivos bloqueados.' 'Yellow'
    $ans = Read-Host 'Continuar de todos modos? (s/N)'
    if ($ans -notmatch '^[sS]') { exit 1 }
}

# No quedarse dentro de una carpeta que se va a borrar
$cwd = (Get-Location).Path
if ($cwd.StartsWith($RepoDir, [StringComparison]::OrdinalIgnoreCase)) { Set-Location -LiteralPath $U }

Say "`n[1/7] Agentes, skills y comandos (global)" 'Cyan'
foreach ($b in @((Join-Path $U '.claude'), (Join-Path $U '.config\opencode'), (Join-Path $U '.pi\agent'))) { Clear-TeamBase $b }

Say "`n[2/7] Bloques de memoria en CLAUDE.md / AGENTS.md (global)" 'Cyan'
foreach ($f in @((Join-Path $U '.claude\CLAUDE.md'), (Join-Path $U '.config\opencode\AGENTS.md'), (Join-Path $U '.pi\agent\AGENTS.md'))) { Clear-MemoryFile $f }

Say "`n[3/7] Alias en perfiles de PowerShell" 'Cyan'
$docs = [Environment]::GetFolderPath('MyDocuments')
if ([string]::IsNullOrWhiteSpace($docs)) { $docs = Join-Path $U 'Documents' }
foreach ($d in @((Join-Path $docs 'WindowsPowerShell'), (Join-Path $docs 'PowerShell'))) {
    if (Test-Path -LiteralPath $d) {
        Get-ChildItem -LiteralPath $d -Filter '*profile.ps1' -File | ForEach-Object { Clear-ProfileFile $_.FullName }
    }
}

Say "`n[4/7] Permisos de Claude Code" 'Cyan'
Clear-ClaudeRules (Join-Path $U '.claude\settings.json')
Clear-ClaudeRules (Join-Path $U '.claude\settings.local.json')

Say "`n[5/7] Servidores MCP" 'Cyan'
if ($RemoveMcp) {
    Clear-ClaudeMcpCli
    Clear-JsonMcp (Join-Path $U '.config\opencode\opencode.json') 'mcp'
} else {
    Say '  Omitido (usa -RemoveMcp para quitar context7 y engram).' 'DarkGray'
}

Say "`n[6/7] Proyectos con instalacion local" 'Cyan'
if ($ProjectPath.Count -eq 0) { Say '  Ninguno indicado (usa -ProjectPath C:\ruta\MiSolucion si instalaste en modo Local).' 'DarkGray' }
foreach ($p in $ProjectPath) {
    if (-not (Test-Path -LiteralPath $p -PathType Container)) { Say "  [AVISO] no existe: $p" 'Yellow'; continue }
    $root = (Resolve-Path -LiteralPath $p).Path.TrimEnd('\')
    Say "  Proyecto: $root" 'White'
    foreach ($b in @((Join-Path $root '.claude'), (Join-Path $root '.opencode'), (Join-Path $root '.pi'))) { Clear-TeamBase $b }
    foreach ($f in @((Join-Path $root 'CLAUDE.md'), (Join-Path $root '.claude\CLAUDE.md'), (Join-Path $root 'AGENTS.md'),
                     (Join-Path $root '.opencode\AGENTS.md'), (Join-Path $root '.pi\AGENTS.md'))) { Clear-MemoryFile $f }
    Clear-ClaudeRules (Join-Path $root '.claude\settings.local.json')
    if ($RemoveMcp) {
        Clear-JsonMcp (Join-Path $root '.mcp.json') 'mcpServers'
        Clear-JsonMcp (Join-Path $root 'opencode.json') 'mcp'
        Clear-JsonMcp (Join-Path $root '.opencode\opencode.json') 'mcp'
    }
    Clear-GitExclude $root
}

Say "`n[7/7] Carpetas y temporales" 'Cyan'
Move-Backups (Join-Path $env:TEMP 'repo_bot_backups')
Move-Backups (Join-Path $env:LOCALAPPDATA 'dotnet-agent-team\backups')
Remove-Target (Join-Path $env:LOCALAPPDATA 'dotnet-agent-team')
Get-ChildItem -LiteralPath $env:TEMP -Force -ErrorAction SilentlyContinue |
    Where-Object { $_.Name -like 'dotnet_studio_*.lock' -or $_.Name -like 'dotnet_agent_team_*.lock' -or $_.Name -like 'dotnet-agent-team-*' } |
    ForEach-Object { Remove-Target $_.FullName }
Remove-Target $RepoDir

Write-Host ''
if ($DryRun) {
    Say "Simulacion terminada: $($script:Changes) cambios pendientes. Ejecuta sin -DryRun para aplicarlos." 'Cyan'
} else {
    Say "[OK] Limpieza terminada: $($script:Changes) cambios." 'Green'
    if (Test-Path -LiteralPath $BackupDir) { Say "Copias de seguridad de lo modificado: $BackupDir" 'DarkGray' }
    Say 'Abre una terminal NUEVA (las funciones claude-team/opencode-team siguen cargadas en esta).' 'Cyan'
    Say 'Los datos de proyecto (.local-memory-net, TASKS.md, ARCHITECT_SPEC.md) NO se tocan.' 'DarkGray'
}
