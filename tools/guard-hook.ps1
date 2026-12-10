#Requires -Version 5.1
<#
.SYNOPSIS
    Hard Guardrails de .NET Agent Team 2.3.0 (hook PreToolUse de Claude Code).
.DESCRIPTION
    install.ps1 registra este script en el frontmatter (hooks) de los agentes que lo declaran con `guard:`.
    Lee el JSON del evento por stdin. Para bloquear sale con codigo 2 y explica el motivo por stderr;
    con codigo 0 y sin salida deja seguir el flujo normal de permisos.

    -Mode OrchestratorRead : el orquestador (hilo principal con --agent) no puede leer codigo productivo
                             (*.cs, *.razor, *.cshtml, *.sql). Las llamadas de subagentes (con agent_id) no se tocan.
    -Mode SecopsBash       : 04b-secops solo puede ejecutar auditoria local:
                             git status, git diff y dotnet list [proyecto] package --vulnerable [--include-transitive].
#>
param(
    [Parameter(Mandatory)][ValidateSet('OrchestratorRead', 'SecopsBash')][string]$Mode
)

$ErrorActionPreference = 'Stop'

function Block([string]$Reason) {
    [Console]::Error.WriteLine("[GUARDRAIL dotnet-agent-team] $Reason")
    exit 2
}

try {
    $raw  = [Console]::In.ReadToEnd()
    $evt  = $raw | ConvertFrom-Json
} catch {
    Block 'No se pudo leer el evento del hook; por seguridad la llamada se bloquea.'
}

$tool  = [string]$evt.tool_name
$input_ = $evt.tool_input

switch ($Mode) {
    'OrchestratorRead' {
        # Solo aplica al hilo principal (el orquestador). Los subagentes traen agent_id y leen codigo con normalidad.
        if ($evt.PSObject.Properties.Name -contains 'agent_id' -and $evt.agent_id) { exit 0 }

        $codeExt = '\.(cs|razor|cshtml|sql)$'
        $codeMsg = 'El orquestador no lee codigo productivo (.cs/.razor/.cshtml/.sql). Usa TASKS.md, .local-memory-net/*.md, ARCHITECT_SPEC.md y los handoffs de los subagentes, o delega la lectura.'

        if ($tool -eq 'Read') {
            if ([string]$input_.file_path -match $codeExt) { Block $codeMsg }
        } elseif ($tool -eq 'Grep') {
            $path = [string]$input_.path
            $glob = [string]$input_.glob
            $type = [string]$input_.type
            if ($path -match $codeExt -or $glob -match '\.(cs|razor|cshtml|sql)\}?$|[{,](cs|razor|cshtml|sql)[,}]' -or $type -in 'cs', 'csharp', 'razor', 'sql') { Block $codeMsg }
            # Mostrar contenido sin acotar a archivos de gobernanza podria exponer codigo productivo.
            if ([string]$input_.output_mode -eq 'content') {
                $governance = '(\.md|\.jsonl|\.json|\.log|\.txt)\}?$|\.local-memory-net'
                if (-not ($glob -match $governance -or $path -match $governance)) {
                    Block 'El orquestador solo puede ver contenido de archivos de gobernanza (.md, .jsonl, logs). Acota Grep con glob o path, o usa output_mode files_with_matches.'
                }
            }
        }
        exit 0
    }

    'SecopsBash' {
        if ($tool -ne 'Bash') { exit 0 }
        $cmd = ([string]$input_.command).Trim()
        $allowedMsg = '04b-secops solo ejecuta auditoria local: git status, git diff y dotnet list package --vulnerable --include-transitive.'
        if ($cmd -match '[;&|<>`\r\n]' -or $cmd.Contains('$(')) { Block "Encadenamiento o redireccion no permitidos. $allowedMsg" }
        if ($cmd -match '^git\s+status(\s|$)') { exit 0 }
        if ($cmd -match '^git\s+diff(\s|$)') {
            if ($cmd -match '--output|--ext-diff') { Block "git diff con --output/--ext-diff no permitido. $allowedMsg" }
            exit 0
        }
        if ($cmd -match '^dotnet\s+list\s+(\S+\s+)?package\s' -and $cmd -match '\s--vulnerable(\s|$)') { exit 0 }
        Block "Comando no permitido: '$cmd'. $allowedMsg"
    }
}
exit 0
