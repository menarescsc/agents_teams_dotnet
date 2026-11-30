# Instalador remoto de .NET Agent Team 2.2.0
#   Interactivo:   irm https://raw.githubusercontent.com/tu-usuario/dotnet-agent-team/main/get.ps1 | iex
#   Con opciones:  & ([scriptblock]::Create((irm https://raw.githubusercontent.com/tu-usuario/dotnet-agent-team/main/get.ps1))) -Cli Claude -Scope Global -Unattended
[CmdletBinding()]
param(
    [string]$Ref = 'main',
    [ValidateSet('Install', 'Uninstall')] [string]$Action,
    [ValidateSet('All', 'Claude', 'OpenCode', 'Pi')] [string]$Cli,
    [ValidateSet('Global', 'Local')] [string]$Scope,
    [ValidateSet('Local', 'Engram')] [string]$Memory,
    [ValidateSet('Yes', 'No')] [string]$Context7,
    [ValidateSet('Yes', 'No')] [string]$Monitor,
    [string]$ProjectPath,
    [switch]$Unattended
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

$url = 'https://github.com/tu-usuario/dotnet-agent-team/archive/refs/heads/' + $Ref + '.zip'
$tmp = Join-Path $env:TEMP ('dotnet-agent-team-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $tmp -Force | Out-Null

try {
    Write-Host "Descargando $url ..." -ForegroundColor Cyan
    $zip = Join-Path $tmp 'repo.zip'
    Invoke-WebRequest -Uri $url -OutFile $zip -UseBasicParsing
    Expand-Archive -Path $zip -DestinationPath $tmp -Force
    $root = Get-ChildItem -LiteralPath $tmp -Directory | Select-Object -First 1
    $installer = Join-Path $root.FullName 'install.ps1'
    if (-not (Test-Path -LiteralPath $installer)) { throw "No se encontro install.ps1 en el paquete descargado." }

    $argList = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $installer)
    foreach ($k in $PSBoundParameters.Keys) {
        if ($k -eq 'Ref') { continue }
        $v = $PSBoundParameters[$k]
        if ($v -is [System.Management.Automation.SwitchParameter]) {
            if ($v.IsPresent) { $argList += "-$k" }
        } else {
            $argList += "-$k"
            $argList += [string]$v
        }
    }
    & powershell.exe @argList
} finally {
    Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
}
