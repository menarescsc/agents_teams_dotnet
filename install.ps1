#Requires -Version 5.1
<#
.SYNOPSIS
    Instalador de .NET Agent Team 2.3.0 para Claude Code, OpenCode y Pi.
.DESCRIPTION
    Sin parametros funciona en modo interactivo. Con -Unattended no pregunta nada
    y usa los valores pasados o los valores por defecto.
.EXAMPLE
    .\install.ps1
.EXAMPLE
    .\install.ps1 -Cli Claude -Scope Global -Memory Local -Context7 Yes -Monitor Yes -Unattended
.EXAMPLE
    .\install.ps1 -Cli All -Scope Local -ProjectPath C:\src\MiSolucion
.EXAMPLE
    .\install.ps1 -Action Uninstall
#>
[CmdletBinding()]
param(
    [ValidateSet('Install', 'Uninstall')] [string]$Action = 'Install',
    [ValidateSet('All', 'Claude', 'OpenCode', 'Pi')] [string]$Cli,
    [ValidateSet('Global', 'Local')] [string]$Scope,
    [ValidateSet('Local', 'Engram')] [string]$Memory,
    [ValidateSet('Yes', 'No')] [string]$Context7,
    [ValidateSet('Yes', 'No')] [string]$Monitor,
    [string]$ProjectPath,
    [switch]$Unattended
)

$ErrorActionPreference = 'Stop'
$SourceRoot = $PSScriptRoot
. (Join-Path $SourceRoot 'lib\common.ps1')

$ClaudeAllow = @(
    'Bash(dotnet build:*)', 'Bash(dotnet test:*)', 'Bash(dotnet restore:*)',
    'Bash(dotnet list package:*)', 'Bash(git status:*)', 'Bash(git diff:*)'
)
$ClaudeDeny = @('Bash(git push:*)')

# ------------------------------------------------------------------ utilidades
function Read-Choice {
    param([string]$Question, [string[]]$Options, [string]$Default, [string[]]$Labels)
    if ($Unattended) { return $Default }
    if (-not $Labels) { $Labels = $Options }
    $menu = for ($i = 0; $i -lt $Options.Count; $i++) { '{0}={1}' -f ($i + 1), $Labels[$i] }
    $defIndex = [Array]::IndexOf($Options, $Default) + 1
    while ($true) {
        $answer = Read-Host ('{0} [{1}] (Enter={2})' -f $Question, ($menu -join ', '), $defIndex)
        if ([string]::IsNullOrWhiteSpace($answer)) { return $Default }
        $n = 0
        if ([int]::TryParse($answer.Trim(), [ref]$n) -and $n -ge 1 -and $n -le $Options.Count) { return $Options[$n - 1] }
        foreach ($o in $Options) { if ($o -ieq $answer.Trim()) { return $o } }
        Write-Warn 'Opcion no valida.'
    }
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
        return , $list   # la coma evita que PowerShell desenrolle arrays de 0 o 1 elemento
    }
    return $InputObject
}

function Read-JsonObject([string]$Path) {
    if (-not (Test-Path -LiteralPath $Path)) { return [ordered]@{} }
    $raw = [IO.File]::ReadAllText($Path)
    if ([string]::IsNullOrWhiteSpace($raw)) { return [ordered]@{} }
    $obj = ConvertTo-HashtableCompat ($raw | ConvertFrom-Json)
    if ($obj -isnot [System.Collections.IDictionary]) { throw "La raiz de $Path no es un objeto JSON." }
    return $obj
}

function Save-JsonObject([string]$Path, $Object) {
    Write-TextFile -Path $Path -Content (ConvertTo-Json -InputObject $Object -Depth 32)
}

function Merge-StringList($Existing, [string[]]$Add) {
    $list = New-Object System.Collections.Generic.List[string]
    foreach ($i in @($Existing)) {
        if ($null -ne $i -and -not $list.Contains([string]$i)) { $list.Add([string]$i) }
    }
    foreach ($i in $Add) { if (-not $list.Contains($i)) { $list.Add($i) } }
    return , $list.ToArray()
}

function Read-MasterAgent([string]$Path) {
    $raw = [IO.File]::ReadAllText($Path)
    $m = [regex]::Match($raw, '(?s)^\s*---\r?\n(.*?)\r?\n---\r?\n(.*)$')
    if (-not $m.Success) { throw "Formato invalido en $Path" }
    $meta = @{}
    foreach ($line in ($m.Groups[1].Value -split '\r?\n')) {
        if ($line -match '^\s*([A-Za-z_]+)\s*:\s*(.*)$') { $meta[$Matches[1]] = $Matches[2].Trim().Trim('"') }
    }
    $meta['body'] = $m.Groups[2].Value.Trim()
    return $meta
}

function Split-List([string]$Value) {
    return @($Value -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ })
}

# Hard Guardrails para Claude Code: hooks PreToolUse en el frontmatter del agente (aplican tambien con --agent).
function Get-ClaudeGuardHooks([string]$Guard) {
    if (-not $Guard) { return @() }
    $matcher = switch ($Guard) {
        'OrchestratorRead' { 'Read|Grep' }
        'SecopsBash'       { 'Bash' }
        default            { throw "Guard desconocido en el frontmatter: $Guard" }
    }
    $guardPath = (Join-Path $ToolDir 'guard-hook.ps1').Replace('\', '/')
    $command   = 'powershell -NoProfile -ExecutionPolicy Bypass -File "' + $guardPath + '" -Mode ' + $Guard
    return @(
        'hooks:',
        '  PreToolUse:',
        ('    - matcher: "' + $matcher + '"'),
        '      hooks:',
        '        - type: command',
        ("          command: '" + $command.Replace("'", "''") + "'")
    )
}

function Copy-TeamFile([string]$Source, [string]$Destination) {
    $dir = Split-Path -Parent $Destination
    if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    Copy-Item -LiteralPath $Source -Destination $Destination -Force
}

function Copy-Skills([string]$Base, [string]$DirName = 'skills') {
    $dest = Join-Path $Base $DirName
    if (-not (Test-Path -LiteralPath $dest)) { New-Item -ItemType Directory -Path $dest -Force | Out-Null }
    Get-ChildItem -LiteralPath (Join-Path $SourceRoot 'skills') -Directory | ForEach-Object {
        Copy-Item -LiteralPath $_.FullName -Destination $dest -Recurse -Force
    }
}

function Get-UninstallCommand([bool]$ClaudeStyle) {
    $lines = @('---', 'description: Desinstala .NET Agent Team de todos los CLIs sin tocar otras configuraciones.')
    if ($ClaudeStyle) { $lines += 'allowed-tools: Bash(powershell:*)' }
    $lines += '---', '',
        'Ejecuta exactamente este comando en la terminal y muestra al usuario su salida:', '',
        '```',
        ('powershell -NoProfile -ExecutionPolicy Bypass -File "' + $UninstallPath + '"'),
        '```', '',
        'Despues recuerda al usuario que cierre y vuelva a abrir la terminal.'
    return ($lines -join "`r`n")
}

# ------------------------------------------------------------------ MCP y permisos
function Add-ClaudeMcp([string]$Name, [string[]]$Command, [string]$McpScope, [string]$WorkDir) {
    $display = 'claude mcp add --scope ' + $McpScope + ' ' + $Name + ' -- ' + ($Command -join ' ')
    if (-not (Get-Command claude -ErrorAction SilentlyContinue)) {
        Write-Warn "'claude' no esta en el PATH. Registra el MCP despues con: $display"
        return
    }
    if ($script:ClaudeBroken) { Write-Warn "Claude Code no funciona; registra el MCP despues con: $display"; return }
    $prev = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    Push-Location -LiteralPath $WorkDir
    try {
        & claude mcp get $Name 2>&1 | Out-Null
        if ($LASTEXITCODE -eq 0) { Write-Info "MCP '$Name' ya existe en Claude; no se modifica."; return }
        $addArgs = @('mcp', 'add', '--scope', $McpScope, $Name, '--') + $Command
        $out = & claude @addArgs 2>&1
        if ($LASTEXITCODE -eq 0) { Write-Ok "MCP '$Name' registrado en Claude ($McpScope)." }
        else { Write-Warn "No se pudo registrar MCP '$Name': $out. Hazlo manualmente: $display" }
    } catch {
        $script:ClaudeBroken = $true
        Write-Warn "No se pudo ejecutar 'claude' ($($_.Exception.Message.Split([char]10)[0].Trim())). La instalacion continua; repara Claude Code y registra el MCP con: $display"
    } finally {
        Pop-Location
        $ErrorActionPreference = $prev
    }
}

function Set-ClaudePermissions([string]$Path) {
    try { $json = Read-JsonObject $Path } catch { Write-Warn "No se pudo leer $Path ($($_.Exception.Message)); permisos sin cambios."; return }
    Backup-File $Path
    if (-not $json.Contains('permissions') -or $json['permissions'] -isnot [System.Collections.IDictionary]) {
        $json['permissions'] = [ordered]@{}
    }
    $perm = $json['permissions']
    $perm['allow'] = Merge-StringList $perm['allow'] $ClaudeAllow
    $perm['deny']  = Merge-StringList $perm['deny']  $ClaudeDeny
    Save-JsonObject $Path $json
}

function Set-OpenCodeMcp([string]$Path) {
    if (-not ($useContext7 -or $useEngram)) { return }
    try { $json = Read-JsonObject $Path } catch {
        Write-Warn "$Path no es JSON estandar (quizas tiene comentarios). Agrega los MCP a mano; se omite para no romperlo."
        return
    }
    Backup-File $Path
    if (-not $json.Contains('$schema')) { $json['$schema'] = 'https://opencode.ai/config.json' }
    if (-not $json.Contains('mcp') -or $json['mcp'] -isnot [System.Collections.IDictionary]) { $json['mcp'] = [ordered]@{} }
    $mcp = $json['mcp']
    if ($useContext7 -and -not $mcp.Contains('context7')) {
        $mcp['context7'] = [ordered]@{ type = 'local'; command = @('npx', '-y', '@upstash/context7-mcp'); enabled = $true }
    }
    if ($useEngram -and -not $mcp.Contains('engram')) {
        $mcp['engram'] = [ordered]@{ type = 'local'; command = @('engram', 'mcp', '--tools=agent'); enabled = $true }
    }
    Save-JsonObject $Path $json
}

function Add-GitExclude([string]$Root, [bool]$IncludeCliDirs) {
    $gitDir = Join-Path $Root '.git'
    if (-not (Test-Path -LiteralPath $gitDir -PathType Container)) { return }
    $file = Join-Path $gitDir 'info\exclude'
    $current = if (Test-Path -LiteralPath $file) { [IO.File]::ReadAllText($file) } else { '' }
    $lines = New-Object System.Collections.Generic.List[string]
    foreach ($l in ($current -split '\r?\n')) { $lines.Add($l.TrimEnd()) }
    $entries = @('ARCHITECT_SPEC.md', 'TASKS.md', '.local-memory-net/LAST_SESSION.md', '.local-memory-net/archive/')
    if ($IncludeCliDirs) { $entries += @('.claude/', '.opencode/', '.pi/', '.mcp.json') }
    foreach ($e in $entries) { if (-not $lines.Contains($e)) { $lines.Add($e) } }
    Write-TextFile -Path $file -Content ($lines -join "`n") -Lf
}

# ------------------------------------------------------------------ instaladores por CLI
function Install-Tooling {
    New-Item -ItemType Directory -Path (Join-Path $ToolDir 'lib') -Force | Out-Null
    Copy-Item -LiteralPath (Join-Path $SourceRoot 'tools\dashboard.ps1')    -Destination $ToolDir -Force
    Copy-Item -LiteralPath (Join-Path $SourceRoot 'tools\start-studio.ps1') -Destination $ToolDir -Force
    Copy-Item -LiteralPath (Join-Path $SourceRoot 'tools\guard-hook.ps1')   -Destination $ToolDir -Force
    Copy-Item -LiteralPath (Join-Path $SourceRoot 'tools\sync-sp-catalog.ps1') -Destination $ToolDir -Force
    Copy-Item -LiteralPath (Join-Path $SourceRoot 'uninstall.ps1')          -Destination $ToolDir -Force
    Copy-Item -LiteralPath (Join-Path $SourceRoot 'lib\common.ps1')         -Destination (Join-Path $ToolDir 'lib') -Force
    Write-TextFile -Path (Join-Path $ToolDir 'VERSION') -Content $TeamVersion
    try { Get-ChildItem -LiteralPath $ToolDir -Recurse -File -Filter '*.ps1' | Unblock-File } catch {}
}

function Install-Claude($T) {
    $b = $T.Base
    foreach ($ag in $Agents) {
        $model = if ($ag.tier -eq 'smart') { 'sonnet' } else { 'haiku' }
        $lines = @('---', ('name: ' + $ag.name), ('description: "' + $ag.description + '"'))
        if ($ag.claude_tools)      { $lines += ('tools: ' + $ag.claude_tools) }
        if ($ag.claude_disallowed) { $lines += ('disallowedTools: ' + $ag.claude_disallowed) }
        $lines += ('model: ' + $model)
        $lines += Get-ClaudeGuardHooks $ag.guard
        $lines += '---', '', $ag.body
        Write-TextFile -Path (Join-Path $b ('agents\' + $ag.name + '.md')) -Content ($lines -join "`r`n")
    }
    Copy-Skills $b
    Copy-TeamFile (Join-Path $SourceRoot 'commands\main-thread\dev-cycle.md') (Join-Path $b 'commands\dev-cycle.md')
    Copy-TeamFile (Join-Path $SourceRoot 'commands\shared\init-memoria.md')   (Join-Path $b 'commands\init-memoria.md')
    Write-TextFile -Path (Join-Path $b 'commands\eliminar_agent.md') -Content (Get-UninstallCommand $true)
    Set-MarkedBlock -Path $T.Memory -Block $MemoryBlock -Begin $MemBegin -End $MemEnd

    $mcpScope = if ($T.Kind -eq 'Global') { 'user' } else { 'project' }
    $workDir  = if ($T.Kind -eq 'Global') { $env:USERPROFILE } else { $ProjectRoot }
    if ($useContext7) { Add-ClaudeMcp 'context7' @('cmd', '/c', 'npx', '-y', '@upstash/context7-mcp') $mcpScope $workDir }
    if ($useEngram)   { Add-ClaudeMcp 'engram' @('engram', 'mcp', '--tools=agent') $mcpScope $workDir }

    $settings = if ($T.Kind -eq 'Global') { Join-Path $b 'settings.json' } else { Join-Path $b 'settings.local.json' }
    Set-ClaudePermissions $settings
    Write-Ok "Claude Code ($($T.Kind)): $b"
}

function Get-OpenCodeDir([string]$Base, [string]$Plural, [string]$Singular) {
    $hasSingular = Test-Path -LiteralPath (Join-Path $Base $Singular)
    $hasPlural   = Test-Path -LiteralPath (Join-Path $Base $Plural)
    if ($hasSingular -and -not $hasPlural) { return $Singular }
    return $Plural
}

function Install-OpenCode($T) {
    $b = $T.Base
    $agentDir = Get-OpenCodeDir $b 'agents' 'agent'
    $cmdDir   = Get-OpenCodeDir $b 'commands' 'command'
    $skillDir = Get-OpenCodeDir $b 'skills' 'skill'
    foreach ($ag in $Agents) {
        $lines = @('---', ('description: "' + $ag.description + '"'), ('mode: ' + $ag.mode), 'permission:', ('  edit: ' + $ag.edit))
        if ($ag.bash -eq 'allow' -and $ag.bash_allow) {
            # Lista blanca estricta: todo lo demas se deniega.
            $lines += '  bash:', '    "*": deny'
            foreach ($p in (Split-List $ag.bash_allow)) { $lines += ('    "' + $p + '": allow') }
            $lines += '    "git push*": deny'
        } elseif ($ag.bash -eq 'allow') {
            $lines += '  bash:', '    "*": allow', '    "git commit*": ask', '    "git push*": deny'
        } else {
            $lines += '  bash: deny'
        }
        if ($ag.read_deny) {
            $lines += '  read:', '    "*": allow'
            foreach ($p in (Split-List $ag.read_deny)) { $lines += ('    "' + $p + '": deny') }
        }
        if ($ag.net -eq 'deny') { $lines += '  webfetch: deny', '  websearch: deny' }
        $lines += '---', '', $ag.body
        Write-TextFile -Path (Join-Path $b ($agentDir + '\' + $ag.name + '.md')) -Content ($lines -join "`r`n")
    }
    Copy-Skills $b $skillDir
    Copy-TeamFile (Join-Path $SourceRoot 'commands\opencode\dev-cycle.md')  (Join-Path $b ($cmdDir + '\dev-cycle.md'))
    Copy-TeamFile (Join-Path $SourceRoot 'commands\shared\init-memoria.md') (Join-Path $b ($cmdDir + '\init-memoria.md'))
    Write-TextFile -Path (Join-Path $b ($cmdDir + '\eliminar_agent.md')) -Content (Get-UninstallCommand $false)
    Set-MarkedBlock -Path $T.Memory -Block $MemoryBlock -Begin $MemBegin -End $MemEnd

    $config = if ($T.Kind -eq 'Global') { Join-Path $b 'opencode.json' } else { Join-Path $ProjectRoot 'opencode.json' }
    Set-OpenCodeMcp $config
    Write-Ok "OpenCode ($($T.Kind)): $b"
}

function Install-Pi($T) {
    $b = $T.Base
    foreach ($ag in $Agents) {
        $lines = @('---', ('name: ' + $ag.name), ('description: "' + $ag.description + '"'), '---', '', $ag.body)
        Write-TextFile -Path (Join-Path $b ('agents\' + $ag.name + '.md')) -Content ($lines -join "`r`n")
    }
    Copy-Skills $b
    Copy-TeamFile (Join-Path $SourceRoot 'commands\main-thread\dev-cycle.md') (Join-Path $b 'prompts\dev-cycle.md')
    Copy-TeamFile (Join-Path $SourceRoot 'commands\shared\init-memoria.md')   (Join-Path $b 'prompts\init-memoria.md')
    Write-TextFile -Path (Join-Path $b 'prompts\eliminar_agent.md') -Content (Get-UninstallCommand $false)
    Set-MarkedBlock -Path $T.Memory -Block $MemoryBlock -Begin $MemBegin -End $MemEnd
    Write-Ok "Pi ($($T.Kind)): $b  (los subagentes requieren una extension de subagentes en Pi)"
}

function Set-StudioProfile([bool]$UseMonitor) {
    $studio = Join-Path $ToolDir 'start-studio.ps1'
    $mon    = if ($UseMonitor) { 'Yes' } else { 'No' }
    $prefix = '& powershell.exe -NoProfile -ExecutionPolicy Bypass -File "' + $studio + '" -ProjectPath (Get-Location).Path -Monitor ' + $mon
    $block  = @(
        '# Alias generados por .NET Agent Team (no editar entre los marcadores)',
        ('function claude-team { ' + $prefix + ' -Cli claude }'),
        ('function opencode-team { ' + $prefix + ' -Cli opencode }')
    ) -join "`r`n"
    foreach ($p in (Get-AllProfilePaths)) {
        Remove-MarkedBlock -Path $p -Begin $LegacyProfBegin -End $LegacyProfEnd -Bom
    }
    foreach ($p in (Get-ProfilePaths)) {
        Set-MarkedBlock -Path $p -Block $block -Begin $ProfBegin -End $ProfEnd -Bom
    }
}

# ------------------------------------------------------------------ flujo principal
Write-Host ''
Write-Host "=== .NET AGENT TEAM $TeamVersion ===" -ForegroundColor Cyan
Write-Host "Origen: $SourceRoot" -ForegroundColor DarkGray

if ($PSBoundParameters.Count -eq 0) {
    $Action = Read-Choice 'Accion' @('Install', 'Uninstall') 'Install' @('Instalar / actualizar', 'Desinstalar')
}

if ($Action -eq 'Uninstall') {
    $target = $ProjectPath
    if (-not $target -and -not $Unattended) {
        $target = Read-Host 'Ruta de un proyecto con instalacion local a limpiar (Enter = solo global)'
    }
    $uninstallArgs = @{}
    if ($target) { $uninstallArgs['ProjectPath'] = $target.Trim().Trim('"') }
    & (Join-Path $SourceRoot 'uninstall.ps1') @uninstallArgs
    exit 0
}

if (-not $Cli)      { $Cli      = Read-Choice 'CLI destino' @('All', 'Claude', 'OpenCode', 'Pi') 'All' @('Todos', 'Claude Code', 'OpenCode', 'Pi') }
if (-not $Scope)    { $Scope    = Read-Choice 'Alcance' @('Global', 'Local') 'Global' @('Global (todos tus proyectos)', 'Local (un proyecto)') }
if (-not $Memory)   { $Memory   = Read-Choice 'Memoria' @('Local', 'Engram') 'Local' @('local-memory-net (equipo, en el repo)', 'Engram MCP (personal)') }
if (-not $Context7) { $Context7 = Read-Choice 'MCP Context7 (docs .NET actualizadas, requiere Node.js)' @('Yes', 'No') 'Yes' @('Si', 'No') }
if (-not $Monitor)  { $Monitor  = Read-Choice 'Monitor lateral en vivo (Windows Terminal)' @('Yes', 'No') 'Yes' @('Si', 'No') }

$ProjectRoot = $null
if ($Scope -eq 'Local') {
    if (-not $ProjectPath) {
        $cwd = (Get-Location).Path
        if ($Unattended) { $ProjectPath = $cwd }
        else {
            $ans = Read-Host "Ruta de tu solucion .NET (Enter = $cwd)"
            $ProjectPath = if ([string]::IsNullOrWhiteSpace($ans)) { $cwd } else { $ans.Trim().Trim('"') }
        }
    }
    if (-not (Test-Path -LiteralPath $ProjectPath -PathType Container)) { throw "No existe la carpeta del proyecto: $ProjectPath" }
    $ProjectRoot = (Resolve-Path -LiteralPath $ProjectPath).Path.TrimEnd('\')
    if ($ProjectRoot -ieq $SourceRoot.TrimEnd('\')) {
        throw 'La instalacion local debe apuntar a tu solucion .NET, no a la carpeta del instalador.'
    }
}

$useEngram   = ($Memory -eq 'Engram')
$useContext7 = ($Context7 -eq 'Yes')
$useMonitor  = ($Monitor -eq 'Yes')

$memProto = if ($useEngram) {
    "## Motor de memoria: Engram MCP`r`n- Usa ``mem_search`` al iniciar y ``mem_save`` al cerrar cada ciclo."
} else {
    "## Motor de memoria: local-memory-net (equipo, versionado en el repo)`r`n- Al iniciar lee ``.local-memory-net/PROJECT_MAP.md``, ``SP_CATALOG.md`` y ``DECISIONS.md`` y busca con Grep en ``OBSERVATIONS.jsonl``.`r`n- Al cerrar agrega 1 linea JSON a ``OBSERVATIONS.jsonl`` y actualiza ``LAST_SESSION.md``."
}
$MemoryBlock = @(
    "## .NET Agent Team $TeamVersion",
    '- Entrada: `claude-team` / `opencode-team`, o el comando `/dev-cycle <requerimiento>`. Primera vez en un proyecto: `/init-memoria`.',
    '- Gate SQL: nunca supongas firmas de Stored Procedures; verificalas con `sys.parameters` y `sp_describe_first_result_set`.',
    '- Tests xUnit/bUnit obligatorios. `git push` siempre manual.',
    '',
    $memProto
) -join "`r`n"

$Agents = @(Get-ChildItem -LiteralPath (Join-Path $SourceRoot 'agents') -Filter '*.md' | Sort-Object Name | ForEach-Object { Read-MasterAgent $_.FullName })
if ($Agents.Count -eq 0) { throw "No se encontraron agentes en $(Join-Path $SourceRoot 'agents')" }

Install-Tooling
$UninstallPath = (Join-Path $ToolDir 'uninstall.ps1').Replace('\', '/')

$targets = @(Get-TeamTargets -ProjectRoot $ProjectRoot -Scope $Scope | Where-Object { $Cli -eq 'All' -or $_.Cli -eq $Cli })
foreach ($t in $targets) {
    Remove-TeamFromBase $t.Base
    switch ($t.Cli) {
        'Claude'   { Install-Claude $t }
        'OpenCode' { Install-OpenCode $t }
        'Pi'       { Install-Pi $t }
    }
}

if ($ProjectRoot) { Add-GitExclude $ProjectRoot $true }
Set-StudioProfile $useMonitor

Write-Host ''
Write-Ok "Instalacion $TeamVersion completada."
Write-Host '  1. Abre una terminal NUEVA (los alias se cargan al iniciar PowerShell).' -ForegroundColor Cyan
Write-Host '  2. Entra a tu solucion .NET y ejecuta: claude-team  (o opencode-team).' -ForegroundColor Cyan
Write-Host '  3. Primera vez en un proyecto: /init-memoria' -ForegroundColor Cyan
Write-Host "  Copias de seguridad de archivos modificados: $BackupDir" -ForegroundColor DarkGray
