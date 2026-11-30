# Lanzador de .NET Agent Team 2.2.0: abre el CLI y, si corresponde, el monitor lateral
param(
    [string]$ProjectPath = (Get-Location).Path,
    [ValidateSet('claude', 'opencode')] [string]$Cli = 'claude',
    [ValidateSet('Yes', 'No')] [string]$Monitor = 'Yes'
)

$ErrorActionPreference = 'Stop'
$resolved  = (Resolve-Path -LiteralPath $ProjectPath).Path
$dashboard = Join-Path $PSScriptRoot 'dashboard.ps1'
Set-Location -LiteralPath $resolved

# No dividir la ventana dentro de Visual Studio, VS Code o Rider
$inIde = $false
try {
    $currPid = $PID
    for ($i = 0; $i -lt 8; $i++) {
        $proc = Get-CimInstance Win32_Process -Filter "ProcessId = $currPid" -ErrorAction SilentlyContinue
        if (-not $proc) { break }
        if ($proc.Name -match '^(devenv|Code|rider64)\.exe$') { $inIde = $true; break }
        $currPid = $proc.ParentProcessId
    }
} catch {}

$wt = Get-Command 'wt.exe' -ErrorAction SilentlyContinue
$useSplit = ($Monitor -eq 'Yes') -and ($Cli -eq 'claude') -and (-not $inIde) -and `
            (-not [string]::IsNullOrWhiteSpace($env:WT_SESSION)) -and ($null -ne $wt) -and (Test-Path -LiteralPath $dashboard)

$lockFile = Join-Path $env:TEMP ('dotnet_agent_team_' + [guid]::NewGuid().ToString('N') + '.lock')

try {
    if ($useSplit) {
        [IO.File]::WriteAllText($lockFile, 'ACTIVE')
        $wtArgs = @(
            '-w', '0', 'split-pane', '-V', '-s', '0.28', '-d', ('"' + $resolved + '"'),
            'powershell', '-NoProfile', '-ExecutionPolicy', 'Bypass',
            '-File', ('"' + $dashboard + '"'),
            '-ProjectPath', ('"' + $resolved + '"'),
            '-LockFile', ('"' + $lockFile + '"'),
            ';', 'move-focus', 'left'
        )
        Start-Process -FilePath $wt.Source -ArgumentList $wtArgs
        Start-Sleep -Milliseconds 350
    }

    if ($Cli -eq 'claude') {
        if (-not (Get-Command claude -ErrorAction SilentlyContinue)) { throw "No se encontro 'claude' en el PATH." }
        & claude --agent dotnet-orchestrator
    } else {
        if (-not (Get-Command opencode -ErrorAction SilentlyContinue)) { throw "No se encontro 'opencode' en el PATH." }
        & opencode
    }
} finally {
    Remove-Item -LiteralPath $lockFile -Force -ErrorAction SilentlyContinue
}
