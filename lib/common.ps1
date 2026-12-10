# Funciones compartidas por install.ps1 y uninstall.ps1 - .NET Agent Team 2.3.0
# Este archivo se carga con dot-sourcing; no lo ejecutes directamente.

$TeamVersion = '2.3.0'
$ToolDir     = Join-Path $env:LOCALAPPDATA 'dotnet-agent-team'
$BackupDir   = Join-Path $ToolDir ('backups\' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
$Utf8NoBom   = New-Object System.Text.UTF8Encoding($false)
$Utf8Bom     = New-Object System.Text.UTF8Encoding($true)

$MemBegin        = '<!-- BEGIN DOTNET-AGENT-TEAM -->'
$MemEnd          = '<!-- END DOTNET-AGENT-TEAM -->'
$ProfBegin       = '# BEGIN DOTNET-AGENT-TEAM'
$ProfEnd         = '# END DOTNET-AGENT-TEAM'
$LegacyProfBegin = '# BEGIN DOTNET-STUDIO-ALIAS'
$LegacyProfEnd   = '# END DOTNET-STUDIO-ALIAS'

$TeamAgents   = @('dotnet-orchestrator', '00-analyst', '01-architect', '02-backend', '03-frontend', '04-qa', '04b-secops', '05-reviewer')
$TeamSkills   = @('ub-mode', 'step-by-step-tasks', 'dotnet-sql-stored-procedures', 'dotnet-efcore-sql', 'dotnet-clean-api', 'dotnet-blazor-ui', 'dotnet-testing-qa', 'dotnet-e2e-playwright', 'dotnet-root-cause-debug', 'dotnet-appsec-owasp', 'dotnet-secops-supplychain', 'dotnet-auth-identity', 'dotnet-realtime-background', 'dotnet-observability-logging', 'dotnet-resilience-performance')
$TeamCommands = @('dev-cycle', 'init-memoria', 'eliminar_agent')
# Skills de versiones anteriores: se borran al instalar/desinstalar para no dejar huerfanos.
$LegacySkills = @('dotnet-appsec-osint')

function Write-Info([string]$Text) { Write-Host "[..] $Text" -ForegroundColor Gray }
function Write-Ok([string]$Text)   { Write-Host "[OK] $Text" -ForegroundColor Green }
function Write-Warn([string]$Text) { Write-Host "[AVISO] $Text" -ForegroundColor Yellow }

function Write-TextFile {
    param(
        [Parameter(Mandatory)][string]$Path,
        [string]$Content = '',
        [switch]$Bom,
        [switch]$Lf
    )
    $dir = Split-Path -Parent $Path
    if ($dir -and -not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    $nl   = if ($Lf) { "`n" } else { "`r`n" }
    $text = ($Content.Trim() -replace "`r?`n", $nl) + $nl
    $enc  = if ($Bom) { $Utf8Bom } else { $Utf8NoBom }
    [IO.File]::WriteAllText($Path, $text, $enc)
}

function Backup-File([string]$Path) {
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { return }
    if (-not (Test-Path -LiteralPath $BackupDir)) { New-Item -ItemType Directory -Path $BackupDir -Force | Out-Null }
    $safe = ($Path -replace '[:\\/]+', '_').Trim('_')
    Copy-Item -LiteralPath $Path -Destination (Join-Path $BackupDir $safe) -Force
}

function Remove-IfExists([string]$Path) {
    if (Test-Path -LiteralPath $Path) { Remove-Item -LiteralPath $Path -Recurse -Force }
}

function Get-TeamTargets {
    param(
        [string]$ProjectRoot,
        [ValidateSet('Global', 'Local', 'All')][string]$Scope = 'All'
    )
    $u = $env:USERPROFILE
    $list = @()
    if ($Scope -in 'Global', 'All') {
        $list += [pscustomobject]@{ Cli = 'Claude';   Kind = 'Global'; Base = (Join-Path $u '.claude');          Memory = (Join-Path $u '.claude\CLAUDE.md') }
        $list += [pscustomobject]@{ Cli = 'OpenCode'; Kind = 'Global'; Base = (Join-Path $u '.config\opencode'); Memory = (Join-Path $u '.config\opencode\AGENTS.md') }
        $list += [pscustomobject]@{ Cli = 'Pi';       Kind = 'Global'; Base = (Join-Path $u '.pi\agent');        Memory = (Join-Path $u '.pi\agent\AGENTS.md') }
    }
    if ($ProjectRoot -and ($Scope -in 'Local', 'All')) {
        $list += [pscustomobject]@{ Cli = 'Claude';   Kind = 'Local'; Base = (Join-Path $ProjectRoot '.claude');   Memory = (Join-Path $ProjectRoot 'CLAUDE.md') }
        $list += [pscustomobject]@{ Cli = 'OpenCode'; Kind = 'Local'; Base = (Join-Path $ProjectRoot '.opencode'); Memory = (Join-Path $ProjectRoot 'AGENTS.md') }
        $list += [pscustomobject]@{ Cli = 'Pi';       Kind = 'Local'; Base = (Join-Path $ProjectRoot '.pi');       Memory = (Join-Path $ProjectRoot 'AGENTS.md') }
    }
    return $list
}

# Borra SOLO los archivos del equipo (por nombre exacto); no toca nada mas.
function Remove-TeamFromBase([string]$Base) {
    if (-not (Test-Path -LiteralPath $Base)) { return }
    foreach ($sub in 'agents', 'agent') {
        foreach ($a in $TeamAgents) { Remove-IfExists (Join-Path $Base "$sub\$a.md") }
    }
    foreach ($sub in 'skills', 'skill') {
        foreach ($s in ($TeamSkills + $LegacySkills)) { Remove-IfExists (Join-Path $Base "$sub\$s") }
    }
    foreach ($sub in 'commands', 'command', 'prompts') {
        foreach ($c in $TeamCommands) { Remove-IfExists (Join-Path $Base "$sub\$c.md") }
    }
}

function Set-MarkedBlock {
    param(
        [Parameter(Mandatory)][string]$Path,
        [Parameter(Mandatory)][string]$Block,
        [Parameter(Mandatory)][string]$Begin,
        [Parameter(Mandatory)][string]$End,
        [switch]$Bom
    )
    $wrapped  = $Begin + "`r`n" + $Block.Trim() + "`r`n" + $End
    $existing = ''
    if (Test-Path -LiteralPath $Path) {
        Backup-File $Path
        $existing = [IO.File]::ReadAllText($Path)
    }
    $pattern = '(?s)' + [regex]::Escape($Begin) + '.*?' + [regex]::Escape($End)
    if ([regex]::IsMatch($existing, $pattern)) {
        $new = [regex]::Replace($existing, $pattern, $wrapped.Replace('$', '$$'))
    } elseif ([string]::IsNullOrWhiteSpace($existing)) {
        $new = $wrapped
    } else {
        $new = $existing.TrimEnd() + "`r`n`r`n" + $wrapped
    }
    Write-TextFile -Path $Path -Content $new -Bom:$Bom
}

function Remove-MarkedBlock {
    param(
        [Parameter(Mandatory)][string]$Path,
        [Parameter(Mandatory)][string]$Begin,
        [Parameter(Mandatory)][string]$End,
        [switch]$Bom
    )
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { return }
    $existing = [IO.File]::ReadAllText($Path)
    $pattern  = '(?s)(\r?\n)*' + [regex]::Escape($Begin) + '.*?' + [regex]::Escape($End) + '(\r?\n)?'
    if (-not [regex]::IsMatch($existing, $pattern)) { return }
    Backup-File $Path
    $new = [regex]::Replace($existing, $pattern, '')
    if ([string]::IsNullOrWhiteSpace($new)) {
        Remove-Item -LiteralPath $Path -Force
    } else {
        Write-TextFile -Path $Path -Content $new -Bom:$Bom
    }
}

# Perfiles donde se escriben los alias (todos los hosts: consola, VS Code, Windows Terminal)
function Get-ProfilePaths {
    $docs  = [Environment]::GetFolderPath('MyDocuments')
    $paths = @(Join-Path $docs 'WindowsPowerShell\profile.ps1')
    $p7dir = Join-Path $docs 'PowerShell'
    if ((Get-Command pwsh -ErrorAction SilentlyContinue) -or (Test-Path -LiteralPath $p7dir)) {
        $paths += (Join-Path $p7dir 'profile.ps1')
    }
    return $paths
}

# Incluye los perfiles usados por la v2.1 para poder limpiarlos
function Get-AllProfilePaths {
    $docs = [Environment]::GetFolderPath('MyDocuments')
    return @(
        (Join-Path $docs 'WindowsPowerShell\profile.ps1'),
        (Join-Path $docs 'WindowsPowerShell\Microsoft.PowerShell_profile.ps1'),
        (Join-Path $docs 'PowerShell\profile.ps1'),
        (Join-Path $docs 'PowerShell\Microsoft.PowerShell_profile.ps1')
    )
}
