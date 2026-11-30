<#
.SYNOPSIS
    Actualiza .NET Agent Team a la versión 2.2 (Memoria compartida, Handoff ligero, QA para SPs y SecOps Diff-Aware).
.DESCRIPTION
    Genera/actualiza la estructura de agentes (.claude/agents y .opencode/agents),
    inicializa la plantilla de memoria compartida (.local-memory-net) incluyendo
    SECURITY_BASELINE.json y configura las exclusiones locales de Git sin tocar código fuente.
.EXAMPLE
    .\upgrade-v2.2.ps1 -SolutionPath "C:\Proyectos\MiSolucionNet" -CaptureNuGetBaseline
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $false)]
    [string]$SolutionPath = (Get-Location).Path,

    [Parameter(Mandatory = $false)]
    [switch]$CaptureNuGetBaseline
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

function Write-Step { param([string]$Message) Write-Host "[v2.2] $Message" -ForegroundColor Cyan }
function Write-Ok   { param([string]$Message) Write-Host "  [OK] $Message" -ForegroundColor Green }
function Write-Warn { param([string]$Message) Write-Host "  [!]  $Message" -ForegroundColor Yellow }

function Save-Utf8NoBom {
    param([string]$Path, [string]$Content)
    $parent = Split-Path -Path $Path -Parent
    if (-not [string]::IsNullOrWhiteSpace($parent) -and -not (Test-Path $parent)) {
        New-Item -ItemType Directory -Path $parent -Force | Out-Null
    }
    [System.IO.File]::WriteAllText($Path, $Content, (New-Object System.Text.UTF8Encoding($false)))
}

try {
    $resolvedRoot = (Resolve-Path -Path $SolutionPath).Path
    Write-Step "Iniciando actualización a .NET Agent Team v2.2 en: $resolvedRoot"

    $memoryDir = Join-Path $resolvedRoot ".local-memory-net"
    if (-not (Test-Path $memoryDir)) {
        New-Item -ItemType Directory -Path $memoryDir -Force | Out-Null
        Write-Ok "Directorio creado: .local-memory-net/"
    }

    if (-not (Test-Path "$memoryDir\PROJECT_MAP.md")) {
        Save-Utf8NoBom "$memoryDir\PROJECT_MAP.md" "# PROJECT_MAP (.NET Agent Team v2.2)`r`n`r`n## Estructura de Solución`r`n- **Domain:** (Pendiente)`r`n- **Application:** (Pendiente)`r`n- **Infrastructure:** (Pendiente)`r`n- **Host / UI:** (Pendiente)`r`n"
        Write-Ok "Creado: .local-memory-net/PROJECT_MAP.md"
    }

    if (-not (Test-Path "$memoryDir\SP_CATALOG.md")) {
        Save-Utf8NoBom "$memoryDir\SP_CATALOG.md" "# SP_CATALOG (Ordenado Alfabéticamente)`r`n`r`n> Mantener entradas ordenadas alfabéticamente por [Esquema].[NombreSP].`r`n"
        Write-Ok "Creado: .local-memory-net/SP_CATALOG.md"
    }

    if (-not (Test-Path "$memoryDir\DECISIONS.md")) {
        Save-Utf8NoBom "$memoryDir\DECISIONS.md" "# DECISIONS`r`n`r`n- **[v2.2] SecOps Diferencial:** Solo bloquean vulnerabilidades nuevas en git diff.`r`n"
        Write-Ok "Creado: .local-memory-net/DECISIONS.md"
    }

    if (-not (Test-Path "$memoryDir\OBSERVATIONS.jsonl")) {
        Save-Utf8NoBom "$memoryDir\OBSERVATIONS.jsonl" ""
    }

    $baselinePath = "$memoryDir\SECURITY_BASELINE.json"
    $legacyPackages = @()

    if ($CaptureNuGetBaseline -and (Get-Command dotnet -ErrorAction SilentlyContinue)) {
        Write-Step "Capturando baseline de vulnerabilidades NuGet..."
        try {
            $rawNuget = dotnet list $resolvedRoot package --vulnerable --include-transitive --format json 2>$null | Out-String
            if (-not [string]::IsNullOrWhiteSpace($rawNuget)) {
                $parsed = $rawNuget | ConvertFrom-Json
                foreach ($proj in $parsed.projects) {
                    foreach ($fw in $proj.frameworks) {
                        $allPkgs = @()
                        if ($fw.topLevelPackages) { $allPkgs += $fw.topLevelPackages }
                        if ($fw.transitivePackages) { $allPkgs += $fw.transitivePackages }
                        foreach ($pkg in $allPkgs) {
                            foreach ($vuln in $pkg.vulnerabilities) {
                                $legacyPackages += [PSCustomObject]@{
                                    packageId       = $pkg.id
                                    resolvedVersion = $pkg.resolvedVersion
                                    severity        = $vuln.severity
                                    advisoryUrl     = $vuln.advisoryurl
                                    status          = "LEGACY_ACCEPTED"
                                }
                            }
                        }
                    }
                }
            }
        } catch {
            Write-Warn "No se pudo leer JSON de dotnet list package; se creará baseline vacío."
        }
    }

    if (-not (Test-Path $baselinePath) -or $CaptureNuGetBaseline) {
        $baselineObj = [PSCustomObject]@{
            schemaVersion  = "2.2"
            generatedAt    = (Get-Date).ToString("yyyy-MM-ddTHH:mm:ssK")
            policy         = "BLOCK_NEW_DIFF_ONLY"
            legacyPackages = ($legacyPackages | Sort-Object packageId, advisoryUrl -Unique)
        }
        Save-Utf8NoBom $baselinePath ($baselineObj | ConvertTo-Json -Depth 6)
        Write-Ok "Baseline generado: .local-memory-net/SECURITY_BASELINE.json ($($legacyPackages.Count) registros)"
    }

    $agents = @{
        "dotnet-orchestrator.md" = "---`r`nname: dotnet-orchestrator`r`ndescription: Engineering Manager v2.2.`r`n---`r`n# Rol: Engineering Manager (v2.2)`r`n1. Enrutamiento: UI-Hotfix -> 03-frontend; Fast-Track -> 01-architect; Full-Cycle -> 00-analyst con handoff compacto.`r`n2. Contexto: No leas .cs/.razor completos; coordina con ARCHITECT_SPEC.md y TASKS.md.`r`n3. Ciclos quirúrgicos: Ante BLOCK, re-invoca solo al TARGET (máx. 3 ciclos).`r`n4. Gobernanza: git push prohibido.`r`n"
        "00-analyst.md"          = "---`r`nname: 00-analyst`r`ndescription: Analista Funcional & Gate SQL SPs.`r`n---`r`n# Rol: Analista Funcional & Gate SQL (v2.2)`r`n1. Gate SQL: Verifica SPs en SP_CATALOG.md o .sql; si falta alguno, detén con NEED_INFO exigiendo EXEC sp_helptext.`r`n2. Handoff Ligero: Entrega requisitos, firmas SQL y rutas ya inspeccionadas para evitar doble lectura.`r`n"
        "01-architect.md"        = "---`r`nname: 01-architect`r`ndescription: Arquitecto .NET v2.2.`r`n---`r`n# Rol: Arquitecto .NET (v2.2)`r`n1. Lectura incremental: Parte del resumen de 00-analyst o PROJECT_MAP.md.`r`n2. Contratos: Genera ARCHITECT_SPEC.md (DTOs, interfaces, SPs) y TASKS.md.`r`n3. Capas: Domain <- Application <- Infrastructure <- Host y aislamiento Client WASM.`r`n"
        "02-backend.md"          = "---`r`nname: 02-backend`r`ndescription: Senior C# / SQL Server v2.2.`r`n---`r`n# Rol: Senior C# / SQL Server (v2.2)`r`n1. SPs seguros: SqlParameter, DBNull.Value y CancellationToken.`r`n2. Tests xUnit: Aísla SQL tras IXxxRepository y valida mapeo de parámetros, resultados/nulos y lógica C#.`r`n"
        "03-frontend.md"         = "---`r`nname: 03-frontend`r`ndescription: Especialista Blazor v2.2.`r`n---`r`n# Rol: Especialista Blazor (v2.2)`r`n1. Componentes Razor/MudBlazor con estados de carga, vacío, error y validaciones.`r`n2. Tests bUnit verificando renderizado, interacción y errores.`r`n"
        "04-qa.md"               = "---`r`nname: 04-qa`r`ndescription: Ingeniero de Calidad v2.2.`r`n---`r`n# Rol: Ingeniero de Calidad (v2.2)`r`n1. Ejecuta dotnet test --nologo --verbosity minimal.`r`n2. Verifica pruebas reales xUnit/bUnit para el código nuevo/modificado.`r`n3. Emite PASS o FAIL con TARGET: BACKEND o TARGET: FRONTEND.`r`n"
        "04b-secops.md"          = "---`r`nname: 04b-secops`r`ndescription: Auditor AppSec & CVEs Diff-Aware v2.2.`r`n---`r`n# Rol: Auditor AppSec & CVEs Diff-Aware (v2.2)`r`n1. Diff: Bloquea SQLi, XSS en Blazor, secretos o endpoints sin [Authorize].`r`n2. NuGet diferencial: Cruza dotnet list package --vulnerable --include-transitive contra git diff y SECURITY_BASELINE.json. Bloquea solo CVEs nuevos/tocados; reporta legacy como ADVISORY.`r`n3. Veredicto: PASS o BLOCK con TARGET: BACKEND o TARGET: FRONTEND.`r`n"
        "05-reviewer.md"         = "---`r`nname: 05-reviewer`r`ndescription: Revisor Pre-Push & Memoria v2.2.`r`n---`r`n# Rol: Revisor Pre-Push & Memoria (v2.2)`r`n1. Revisa git status y git diff.`r`n2. Exige actualizar SP_CATALOG.md (orden alfabético) o PROJECT_MAP.md si hubo cambios de SP/estructura.`r`n3. Prepara mensaje de commit. Nunca ejecutes git push.`r`n"
    }

    foreach ($dir in @("$resolvedRoot\.claude\agents", "$resolvedRoot\.opencode\agents")) {
        New-Item -ItemType Directory -Path $dir -Force | Out-Null
        foreach ($k in $agents.Keys) { Save-Utf8NoBom "$dir\$k" $agents[$k] }
        Write-Ok "Agentes v2.2 desplegados en: $dir"
    }

    if (Test-Path "$resolvedRoot\.git") {
        $excludeFile = "$resolvedRoot\.git\info\exclude"
        $existing = if (Test-Path $excludeFile) { Get-Content $excludeFile -Raw } else { "" }
        foreach ($item in @("ARCHITECT_SPEC.md", "TASKS.md")) {
            if ($existing -notmatch [regex]::Escape($item)) { $existing = $existing.TrimEnd() + "`r`n$item`r`n" }
        }
        Save-Utf8NoBom $excludeFile $existing.TrimStart()
        Write-Ok "Exclusiones locales configuradas en .git/info/exclude"
    }

    Save-Utf8NoBom "$memoryDir\VERSION" "2.2.0"
    Write-Step "Actualización a .NET Agent Team v2.2 completada."
} catch {
    Write-Error "Error en upgrade v2.2: $_"
    exit 1
}