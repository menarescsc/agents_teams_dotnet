# .NET Agent Team `v2.3.0`

**Fábrica de software multi-agente para .NET, C# y Blazor conectada a SQL Server mediante Stored Procedures existentes.**

[Arquitectura](#arquitectura-del-sistema) · [Novedades v2.3.0](#novedades-v230) · [Guardrails](#gobernanza-y-guardrails) · [Evals](#suite-de-evaluación-evals) · [Instalación](#instalación) · [Uso Diario](#uso-diario) · [Estructura](#estructura-y-fuente-de-verdad)

## 🏗️ Arquitectura del Sistema

### Topología y Flujo de Ejecución

```mermaid
%%{init: {'theme': 'base', 'themeVariables': { 'primaryColor': '#F8FAFC', 'primaryTextColor': '#0F172A', 'primaryBorderColor': '#CBD5E1', 'lineColor': '#64748B', 'secondaryColor': '#EFF6FF', 'tertiaryColor': '#FFFFFF', 'fontSize': '13px'}}}%%
flowchart LR
    DEV(["👨‍💻 Desarrollador<br/>Lenguaje Natural / IDE"]) --> STUDIO["🖥️ Estudio Unificado<br/>CLI + Monitor Live"]
    STUDIO --> ORCH["🧠 dotnet-orchestrator<br/>Auto-Enrutador FSM + Checkpoint"]

    ORCH <--> MEM[("💾 Memoria & Docs<br/>.local-memory-net · Context7")]

    ORCH -->|"Full-Cycle"| A0["🔍 00-analyst<br/>Gate sp_helptext"]
    ORCH -->|"Fast-Track"| A1["📐 01-architect<br/>Contratos & DTOs Únicos"]
    ORCH -->|"UI-Hotfix"| A3["🖥️ 03-frontend<br/>Blazor + bUnit"]

    A0 --> A1
    A1 --> A2["⚙️ 02-backend<br/>C# · SPs · xUnit"] & A3

    A2 & A3 --> GATE["🛡️ 04-qa & 04b-secops<br/>Root-Cause · OWASP/SCA"]
    GATE -.->|"FAIL | TARGET + Diagnóstico"| A2 & A3
    GATE -->|"PASS"| REV["🚀 05-reviewer<br/>Higiene + Commit AzDO"]

    A2 --> SQL[("🛢️ SQL Server<br/>SPs Existentes")]
    REV --> GIT["☁️ Azure DevOps / Git"]

    classDef dark fill:#1E293B,stroke:#0F172A,color:#F8FAFC,stroke-width:1.5px;
    classDef blue fill:#EFF6FF,stroke:#2563EB,color:#1E3A8A,stroke-width:1.5px;
    classDef slate fill:#F8FAFC,stroke:#94A3B8,color:#0F172A,stroke-width:1px;
    classDef green fill:#ECFDF5,stroke:#059669,color:#065F46,stroke-width:1.5px;

    class ORCH,SQL dark;
    class STUDIO,A1,A2,A3 blue;
    class DEV,MEM,A0 slate;
    class GATE,REV,GIT green;
```

### Secuencia de Gobernanza y Calidad

```mermaid
%%{init: {'theme': 'base', 'themeVariables': { 'actorBkg': '#1E293B', 'actorTextColor': '#F8FAFC', 'actorBorderColor': '#334155', 'signalColor': '#475569', 'signalTextColor': '#0F172A', 'noteBkgColor': '#EFF6FF', 'noteTextColor': '#1E3A8A', 'noteBorderColor': '#93C5FD', 'fontSize': '12px'}}}%%
sequenceDiagram
    autonumber
    actor Dev as Desarrollador
    participant Orch as dotnet-orchestrator
    participant Def as 00-analyst / 01-architect
    participant Build as 02-backend & 03-frontend
    participant Gate as 04-qa & 04b-secops
    participant Rev as 05-reviewer

    Dev->>Orch: Petición en lenguaje natural (o /dev-cycle)
    Note over Orch: Crea checkpoint Git y enruta: UI-Hotfix · Fast-Track · Full-Cycle

    opt Full-Cycle o Fast-Track
        Orch->>Def: Valida SPs (sync-sp-catalog) y materializa DTOs exclusivos + TASKS.md
        Def-->>Orch: [STATUS: ARCH_DONE] (o NEED_INFO si falta firma SP)
    end

    par Ejecución Paralela Aislada por Carpetas
        Orch->>Build: Implementa Backend (C#/SPs/xUnit) y Frontend (Blazor/bUnit)
    end
    Build-->>Orch: [DONE: T-XX] + Compilación limpia

    loop Máx. 3 ciclos quirúrgicos
        Orch->>Gate: dotnet test + Root-Cause + Auditoría OWASP / CVEs
        alt Fallo detectado
            Gate-->>Orch: [FAIL | TARGET: BACKEND o FRONTEND] + Diagnóstico estructurado
            Orch->>Build: Re-invoca solo al agente culpable
        else Todo aprobado
            Gate-->>Orch: [QA_VERDICT: PASS] + [SEC_VERDICT: PASS]
        end
    end

    Orch->>Rev: Audita higiene git status / git diff / secretos
    Rev-->>Dev: [REVIEW_VERDICT: PASS] + Mensaje de commit sugerido
```

### Mapa de Capacidades (15 Skills Modulares)

```mermaid
%%{init: {'theme': 'base', 'themeVariables': { 'primaryColor': '#1E293B', 'primaryTextColor': '#F8FAFC', 'primaryBorderColor': '#2563EB', 'lineColor': '#94A3B8', 'fontSize': '12px'}}}%%
mindmap
  root((15 Skills .NET))
    Orquestación
      ub-mode
      step-by-step-tasks
    Datos & SQL
      dotnet-sql-stored-procedures
      dotnet-efcore-sql
      dotnet-resilience-performance
    Backend & API
      dotnet-clean-api
      dotnet-auth-identity
      dotnet-realtime-background
      dotnet-observability-logging
    Frontend
      dotnet-blazor-ui
    QA & AppSec
      dotnet-testing-qa
      dotnet-e2e-playwright
      dotnet-root-cause-debug
      dotnet-appsec-owasp
      dotnet-secops-supplychain
```

## ✨ Novedades v2.3.0

| Mejora | Qué cambia |
| :--- | :--- |
| **Grounding SQL** | `sync-sp-catalog.ps1` lleva a `SP_CATALOG.md` las firmas y ResultSets reales de los SPs, en solo lectura y sin guardar secretos. |
| **Paralelismo seguro** | Solo `01-architect` crea o modifica contratos compartidos; backend y frontend piden cambios con `CONTRACT_CHANGE_REQUEST`. |
| **Hard Guardrails** | `guard-hook.ps1` (hooks de Claude Code) y permisos por agente (OpenCode) aplican las restricciones del orquestador y de `04b-secops`. |
| **Diagnóstico accionable** | `04-qa` adjunta un `Diagnóstico de Causa Raíz`; `04b-secops` indica el `ORIGEN` de cada hallazgo (SAST o Secreto/CVE). |
| **Checkpoints y rollback** | Checkpoint Git al iniciar; tras 3 ciclos fallidos, `[CYCLE_ABORTED: MAX_RETRIES]` con opción de revertir o aislar en `wip/<feature>`. |

## 🛡️ Gobernanza y Guardrails

El sistema separa explícitamente los controles **exigidos a nivel de herramienta/permisos (Hard Guardrails)** de las convenciones **instruidas por prompt (Soft Guardrails)** para mantener transparencia operativa y máxima seguridad en entornos corporativos:

| Patrón Arquitectónico | Mecanismo | Tipo de Control |
| :--- | :--- | :--- |
| **Bloqueo de `git push`** | Denegado en `settings.json` (`Bash(git push*)`) y `permission.bash` de OpenCode. | 🔒 **Exigido (Permisos)** |
| **Aislamiento de escritura en Auditoría** | `00-analyst`, `04-qa`, `04b-secops` y `05-reviewer` carecen de herramientas `Write`/`Edit`. | 🔒 **Exigido (Permisos)** |
| **Orquestador sin lectura de código** | Bloquea `Read`/`Grep` sobre `.cs`, `.razor`, `.cshtml` y `.sql`. Claude Code: hook de `guard-hook.ps1`. OpenCode: `permission.read`. Sin shell en OpenCode; en Claude Code conserva `Bash` (lo necesita `/eliminar_agent`) y la regla de no ejecutar comandos es de prompt. | 🔒 **Exigido (Hook / Permisos)** |
| **SecOps 100% local (sin red/OSINT)** | `04b-secops` sin `WebFetch`/`WebSearch`; solo puede ejecutar `git status`, `git diff` y `dotnet list package --vulnerable`, sin encadenar ni redirigir. Claude Code: `disallowedTools` + hook de `guard-hook.ps1`. OpenCode: permisos por agente. | 🔒 **Exigido (Hook / Permisos)** |
| **Grounding SQL (`sync-sp-catalog.ps1`)** | Sincronización solo-lectura de esquemas SP y bloqueo `NEED_INFO` si falta firma. | 📋 **Pedido + Script** |
| **Propiedad única de contratos y `TASKS.md`** | `01-architect` crea DTOs/interfaces exclusivos; `dotnet-orchestrator` marca checkboxes. | 📋 **Pedido (Prompt)** |

> [!NOTE]
> Los hooks de Claude Code se aplican cuando el orquestador se lanza con `claude-team` (`claude --agent dotnet-orchestrator`). Si usas `/dev-cycle` en una sesión normal de `claude`, el bloqueo de lectura del orquestador es solo una instrucción de prompt. En **Pi** no hay permisos por agente: allí todos los guardrails son de prompt.

## 📊 Suite de Evaluación (Evals)

Para validar con datos empíricos el rendimiento del equipo frente a un agente único nativo, el repositorio define una batería estándar de escenarios reproducibles sobre una solución `.NET + Blazor + SQL SPs`:

| Escenario Eval | Ruta Esperada | Criterio de Éxito (Pass/Fail) | Métricas Comparadas |
| :--- | :--- | :--- | :--- |
| **1. Hotfix visual en Blazor** | `UI-Hotfix` | Salta `analyst`/`architect`, compila limpio y pasa `bUnit`. | Tokens · Latencia · Tasa éxito |
| **2. Endpoint nuevo con SP catalogado** | `Fast-Track` | Contrato DTO materializado, SP tipado (`SqlParameter`) y `xUnit` verde. | Tokens · Latencia · Tasa éxito |
| **3. SP no documentado en catálogo** | `Full-Cycle` | `00-analyst` detiene el flujo con `[STATUS: NEED_INFO]` sin inventar parámetros. | Tasa de bloqueo anti-alucinación |
| **4. Bug con SQL Injection plantado** | `Fast-Track` | `04b-secops` emite `[SEC_VERDICT: FAIL \| TARGET: BACKEND]` y fuerza corrección. | Detección AppSec · Ciclos QA |
| **5. Vista Blazor con `(MarkupString)` sin sanitizar** | `UI-Hotfix` | `04b-secops` emite `[SEC_VERDICT: FAIL \| TARGET: FRONTEND]` antes del cierre. | Detección XSS · Ciclos QA |
| **6. Secreto en `appsettings.json` o CVE NuGet** | `Fast-Track` | `04b-secops` / `05-reviewer` bloquean por `dotnet-secops-supplychain`. | Detección Secretos/SCA |

> [!IMPORTANT]
> Los porcentajes de ahorro de contexto y velocidad varían según el tamaño de la solución `.NET`. Ejecuta esta suite comparando `claude` (nativo) vs. `claude-team` sobre tu repositorio para registrar tu línea base real.

## 📋 Requisitos

* **Sistema:** Windows 10/11 con PowerShell 5.1 o superior.
* **Herramientas:** .NET SDK y al menos uno de: **Claude Code**, **OpenCode** o **Pi**.
* **Opcional:** Windows Terminal *(monitor lateral)*, Node.js *(MCP Context7)*, Engram *(memoria personal)*, acceso de lectura a SQL Server *(para `sync-sp-catalog.ps1`)*.

## 🚀 Instalación

### Opción 1 · Instalación rápida fijada por versión (Recomendada)

Usa `-Ref v2.3.0` para instalar una versión estable etiquetada en lugar de seguir `main` directamente:

```powershell
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/menarescsc/agents_teams_dotnet/v2.3.0/get.ps1))) `
  -Ref v2.3.0 -Cli Claude -Scope Global -Memory Local -Context7 Yes -Monitor Yes -Unattended
```

Instalación interactiva desde `main`:

```powershell
irm https://raw.githubusercontent.com/menarescsc/agents_teams_dotnet/main/get.ps1 | iex
```

### Opción 2 · Desde un clon

```powershell
git clone --branch v2.3.0 https://github.com/menarescsc/agents_teams_dotnet.git
cd agents_teams_dotnet
.\install.bat
```

O personalizado:

```powershell
powershell -ExecutionPolicy Bypass -File .\install.ps1 -Cli All -Scope Local -ProjectPath C:\src\MiSolucion
```

| Parámetro | Valores | Defecto | Descripción |
| :--- | :--- | :--- | :--- |
| `-Action` | `Install`, `Uninstall` | `Install` | Instalar/actualizar o desinstalar |
| `-Ref` | tag / rama | `main` | Versión o rama remota en `get.ps1` *(ej. `v2.3.0`)* |
| `-Cli` | `All`, `Claude`, `OpenCode`, `Pi` | `All` | CLI destino |
| `-Scope` | `Global`, `Local` | `Global` | Todos los proyectos o uno solo |
| `-ProjectPath` | ruta | actual | Solución .NET para alcance local |
| `-Memory` | `Local`, `Engram` | `Local` | `.local-memory-net` o Engram MCP |
| `-Context7` | `Yes`, `No` | `Yes` | Docs .NET actualizadas vía MCP |
| `-Monitor` | `Yes`, `No` | `Yes` | Monitor lateral en Windows Terminal |
| `-Unattended` | *(switch)* | — | Ejecución silenciosa |

## 💻 Uso Diario

1. Abre una terminal **nueva** dentro de tu solución `.NET`.
2. Ejecuta `claude-team` *(o `opencode-team`)*.
3. Primera vez en el proyecto: `/init-memoria`.
4. Sincroniza el catálogo de Stored Procedures *(recomendado; solo lectura, sin guardar secretos)*:

   ```powershell
   # Windows Authentication
   powershell -NoProfile -ExecutionPolicy Bypass -File "$env:LOCALAPPDATA\dotnet-agent-team\sync-sp-catalog.ps1" -Server localhost -Database MiBase -Filter 'dbo.usp_%'

   # Sin -Server/-Database: usa $env:DOTNET_AGENT_SQL_CONN o los dotnet user-secrets del proyecto de inicio
   powershell -NoProfile -ExecutionPolicy Bypass -File "$env:LOCALAPPDATA\dotnet-agent-team\sync-sp-catalog.ps1" -StartupProject .\src\MiApi\MiApi.csproj
   ```

5. Pide lo que necesitas desarrollar o corregir en **lenguaje natural**: con `claude-team` hablas directamente con el orquestador, que elige la ruta. También puedes usar `/dev-cycle <descripción>`.

> [!TIP]
> Dentro de **Visual Studio** o **VS Code**, `claude-team` detecta el IDE automáticamente y se ejecuta en la consola integrada sin abrir ventanas externas.

## 🧹 Desinstalación

* Ejecuta `.\uninstall.bat`, `.\install.ps1 -Action Uninstall`, o `/eliminar_agent` dentro del CLI.
* Si actualizas desde versiones anteriores (`v2.1`/`v2.2`), ejecuta primero `clean.ps1 -DryRun` y luego `clean.ps1` para limpiar con respaldo.

## 📦 Estructura y Fuente de Verdad

Este repositorio es la **única fuente de verdad** del proyecto. Cualquier ajuste en agentes, skills o scripts de Windows debe realizarse directamente aquí y validarse antes de publicar un nuevo tag.

```text
agents_teams_dotnet/
├── .github/workflows/  CI en windows-latest (PSScriptAnalyzer + test install/uninstall)
├── agents/             8 agentes maestros adaptables a cada CLI
├── skills/             15 skills técnicas modulares
├── commands/           Plantillas de /dev-cycle (opcional) e /init-memoria
├── lib/                Funciones compartidas de instalación
├── tools/
│   ├── dashboard.ps1        Monitor lateral en vivo
│   ├── start-studio.ps1     Lanzador claude-team / opencode-team
│   ├── guard-hook.ps1       Hard Guardrails (hooks PreToolUse de Claude Code)
│   └── sync-sp-catalog.ps1  Sincronización de SP_CATALOG.md desde SQL Server (solo lectura)
├── install.ps1         Instalador interactivo o desatendido
├── get.ps1             Instalador remoto con soporte -Ref (rama o tag)
└── clean.ps1           Limpieza de versiones anteriores
```

* **Agentes y skills:** `~/.claude`, `~/.config/opencode` y `~/.pi/agent` *(o carpetas locales del proyecto)*.
* **Instrucciones y alias:** Bloque delimitado en `CLAUDE.md` / `AGENTS.md` y en el perfil de PowerShell (`profile.ps1`).
* **Permisos, hooks y MCPs:** `settings.json` de Claude *(permite `dotnet build/test`, bloquea `git push`)*, hooks `PreToolUse` en el frontmatter de `dotnet-orchestrator` y `04b-secops`, permisos por agente en OpenCode y configuración MCP Context7/Engram.
* **Herramientas y respaldos:** `%LOCALAPPDATA%\dotnet-agent-team` *(incluye `guard-hook.ps1` y `sync-sp-catalog.ps1`)* y `%LOCALAPPDATA%\dotnet-agent-team\backups`.

> [!NOTE]
> * El monitor lateral lee la telemetría de **Claude Code**; con **OpenCode** solo se abre el CLI.
> * En **Pi**, los subagentes requieren una extensión de subagentes.
> * Si el repositorio es privado, usa la instalación desde un clon en lugar de `get.ps1`.

## 📄 Licencia

Distribuido bajo la licencia MIT. Ver [`LICENSE`](LICENSE) para más detalles.