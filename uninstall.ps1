#Requires -Version 5.1
<#
.SYNOPSIS
    Desinstala .NET Agent Team 2.2.0 sin tocar otras configuraciones.
.EXAMPLE
    .\uninstall.ps1
.EXAMPLE
    .\uninstall.ps1 -ProjectPath C:\src\MiSolucion
#>
[CmdletBinding()]
param(
    [string]$ProjectPath,
    [ValidateSet('All', 'Global', 'Local')] [string]$Scope = 'All',
    [switch]$KeepTools,
    [switch]$Quiet
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'lib\common.ps1')

$root = $null
if ($ProjectPath) {
    if (Test-Path -LiteralPath $ProjectPath -PathType Container) {
        $root = (Resolve-Path -LiteralPath $ProjectPath).Path.TrimEnd('\')
    } else {
        Write-Warn "No existe $ProjectPath; se omite la limpieza local."
    }
}

foreach ($t in (Get-TeamTargets -ProjectRoot $root -Scope $Scope)) {
    Remove-TeamFromBase $t.Base
    Remove-MarkedBlock -Path $t.Memory -Begin $MemBegin -End $MemEnd
    if (-not $Quiet) { Write-Ok "Limpio: $($t.Cli) ($($t.Kind))" }
}

if ($Scope -ne 'Local') {
    foreach ($p in (Get-AllProfilePaths)) {
        Remove-MarkedBlock -Path $p -Begin $ProfBegin -End $ProfEnd -Bom
        Remove-MarkedBlock -Path $p -Begin $LegacyProfBegin -End $LegacyProfEnd -Bom
    }
    if (-not $KeepTools -and (Test-Path -LiteralPath $ToolDir)) {
        Get-ChildItem -LiteralPath $ToolDir -Force | Where-Object { $_.Name -ne 'backups' } | Remove-Item -Recurse -Force
    }
}

if (-not $Quiet) {
    Write-Ok '.NET Agent Team desinstalado.'
    Write-Host 'Nota: los servidores MCP (context7/engram) y los permisos de Claude no se eliminan; revisalos si ya no los usas.' -ForegroundColor DarkGray
    Write-Host "Copias de seguridad: $(Join-Path $ToolDir 'backups')" -ForegroundColor DarkGray
}
