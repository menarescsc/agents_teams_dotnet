# .NET Agent Team `v2.3.0`

**Fábrica de software multi-agente para .NET, C# y Blazor conectada a SQL Server mediante Stored Procedures existentes.**

[Arquitectura](#️-arquitectura-del-sistema) · [Novedades v2.3.0](#-novedades-v230) · [Guardrails](#️-gobernanza-y-guardrails) · [Evals](#-suite-de-evaluación-evals) · [Instalación](#-instalación) · [Uso Diario](#-uso-diario) · [Estructura](#-estructura-y-fuente-de-verdad)

## 🏗️ Arquitectura del Sistema

### Topología y Flujo de Ejecución

```mermaid
%%{init: {'theme': 'base', 'themeVariables': { 'primaryColor': '#F8FAFC', 'primaryTextColor': '#0F172A', 'primaryBorderColor': '#CBD5E1', 'lineColor': '#64748B', 'secondaryColor': '#EFF6FF', 'tertiaryColor': '#FFFFFF', 'fontSize': '13px'}}}%%
flowchart LR
    DEV(["👨‍💻 Desarrollador<br/>CLI / IDE"]) --> STUDIO["🖥️ Estudio Unificado<br/>CLI + Monitor Live"]
    STUDIO --> ORCH["🧠 dotnet-orchestrator<br/>Enrutador FSM<br/>🔒 sin lectura .cs/.razor"]

    ORCH <--> MEM[("💾 Memoria & Docs<br/>.local-memory-net · Context7")]
    SYNC["🔄 sync-sp-catalog.ps1<br/>Solo lectura · Zero-Secrets"] -->|"SP_CATALOG.md"| MEM
    SQL[("🛢️ SQL Server<br/>SPs Existentes")] -.->|"sys.parameters<br/>describe_first_result_set"| SYNC

    ORCH -->|"Fase 0"| CKP["📌 Checkpoint Git<br/>HEAD + stash"]
    CKP --> ROUTE{{"Ruta"}}

    ROUTE -->|"Full-Cycle"| A0["🔍 00-analyst<br/>Gate anti-alucinación SQL"]
    ROUTE -->|"Fast-Track"| A1["📐 01-architect<br/>Dueño exclusivo de contratos<br/>DTOs · Enums · I*Service · DI"]
    ROUTE -->|"UI-Hotfix"| A3["🖥️ 03-frontend<br/>Blazor + bUnit"]

    A0 --> A1
    A1 --> A2["⚙️ 02-backend<br/>C# · SPs · xUnit"] & A3
    A2 & A3 -.->|"CONTRACT_CHANGE_REQUEST"| A1

    A2 & A3 --> GATE["🛡️ 04-qa & 04b-secops<br/>dotnet test · OWASP · Secretos/CVEs"]
    GATE -.->|"FAIL | TARGET +<br/>Diagnóstico de Causa Raíz"| A2 & A3
    GATE -->|"PASS"| REV["🚀 05-reviewer<br/>Higiene pre-commit (Push manual)"]
    GATE -->|"3 ciclos sin PASS"| ABORT["⛔ CYCLE_ABORTED<br/>Rollback o wip/&lt;feature&gt;"]

    A2 --> SQL
    REV --> GIT["☁️ Azure DevOps / Git"]

    classDef dark fill:#1E293B,stroke:#0F172A,color:#F8FAFC,stroke-width:1.5px;
    classDef blue fill:#EFF6FF,stroke:#2563EB,color:#1E3A8A,stroke-width:1.5px;
    classDef slate fill:#F8FAFC,stroke:#94A3B8,color:#0F172A,stroke-width:1px;
    classDef green fill:#ECFDF5,stroke:#059669,color:#065F46,stroke-width:1.5px;
    classDef red fill:#FEF2F2,stroke:#DC2626,color:#7F1D1D,stroke-width:1.5px;

    class ORCH,SQL dark;
    class STUDIO,A1,A2,A3 blue;
    class DEV,MEM,A0,SYNC,CKP,ROUTE slate;
    class GATE,REV,GIT green;
    class ABORT red;
```

### Secuencia de Gobernanza y Calidad

```mermaid
%%{init: {'theme': 'base', 'themeVariables': { 'actorBkg': '#1E293B', 'actorTextColor': '#F8FAFC', 'actorBorderColor': '#334155', 'signalColor': '#475569', 'signalTextColor': '#0F172A', 'noteBkgColor': '#EFF6FF', 'noteTextColor': '#1E3A8A', 'noteBorderColor': '#93C5FD', 'fontSize': '12px'}}}%%
sequenceDiagram
    autonumber
    actor Dev as Desarrollador
    participant Orch as dotnet-orchestrator
    participant Rev as 05-reviewer
    participant Def as 00-analyst / 01-architect
    participant Build as 02-backend & 03-frontend
    participant Gate as 04-qa & 04b-secops

    Dev->>Orch: /dev-cycle <requerimiento>
    Orch->>Rev: MODO: CHECKPOINT
    Rev-->>Orch: [CHECKPOINT: <HEAD> | DIRTY | STASH]
    Note over Orch: Selecciona ruta: UI-Hotfix · Fast-Track · Full-Cycle

    opt Full-Cycle o Fast-Track
        Orch->>Def: Valida firmas de SPs contra SP_CATALOG.md
        alt Falta la firma de un SP
            Def-->>Dev: [STATUS: NEED_INFO] → ejecutar sync-sp-catalog.ps1 (o consultas manuales)
        else Firmas verificadas
            Def-->>Orch: [STATUS: ARCH_DONE] DTOs/Enums/I*Service/DI materializados y compilados
        end
    end

    par Ejecución paralela con fronteras estrictas
        Orch->>Build: Backend (Api/Application/Infrastructure) y Frontend (Blazor)
    end
    opt Necesita un campo nuevo en un DTO
        Build-->>Orch: [STATUS: CONTRACT_CHANGE_REQUEST]
        Orch->>Def: Ajuste de contrato (solo 01-architect)
    end
    Build-->>Orch: [DONE: T-XX] + Compilación limpia

    loop Máx. 3 ciclos quirúrgicos
        Orch->>Gate: dotnet test + SAST OWASP + Secretos/CVEs NuGet
        alt Fallo detectado
            Gate-->>Orch: [FAIL | TARGET] + Diagnóstico de Causa Raíz / ORIGEN
            Orch->>Build: Re-invoca solo al culpable con el diagnóstico literal
        else Todo aprobado
            Gate-->>Orch: [QA_VERDICT: PASS] + [SEC_VERDICT: PASS]
        end
    end

    alt 3 ciclos sin PASS
        Orch-->>Dev: [CYCLE_ABORTED: MAX_RETRIES] ¿Rollback o wip/<feature>?
        Dev->>Orch: Elección explícita
        Orch->>Rev: MODO: ROLLBACK o MODO: WIP_BRANCH
    else PASS
        Orch->>Rev: MODO: REVIEW (higiene, TASKS.md [x], build sin warnings críticos)
        Rev-->>Dev: [REVIEW_VERDICT: PASS] + Mensaje de commit sugerido
    end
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
| **Grounding SQL automatizado** | `tools/sync-sp-catalog.ps1` extrae en solo lectura las firmas reales (`sys.parameters`, `sys.types`) y los ResultSets (`sys.dm_exec_describe_first_result_set_for_object`) hacia `SP_CATALOG.md`. Zero-Secrets: Windows Auth, `$env:DOTNET_AGENT_SQL_CONN` o `dotnet user-secrets`. |
| **Paralelismo seguro** | `01-architect` es el único dueño de DTOs, records, enums, interfaces `I*Service` y registros DI base. `02-backend` y `03-frontend` tienen fronteras de proyecto estrictas y piden cambios con `CONTRACT_CHANGE_REQUEST`. |
| **Hard Guardrails** | Hooks `PreToolUse` (Claude Code) y permisos por agente (OpenCode) bloquean la lectura de código al orquestador y la red y comandos no permitidos a `04b-secops`. |
| **Diagnóstico accionable** | `04-qa` usa `dotnet-root-cause-debug` y adjunta un bloque `Diagnóstico de Causa Raíz`; `04b-secops` clasifica el `ORIGEN` (SAST o Secreto/CVE). |
| **Checkpoints y rollback** | Fase 0 registra `HEAD` y un stash de respaldo. Tras 3 ciclos fallidos: `[CYCLE_ABORTED: MAX_RETRIES]` con opción de revertir o aislar en `wip/<feature>`. |
| **Higiene pre-commit** | `05-reviewer` bloquea temporales/sensibles (`*.bak`, `*.tmp`, `*.user`, `.env`, `*.pfx`), exige `TASKS.md` completo y build sin warnings críticos nuevos. |

## 🛡️ Gobernanza y Guardrails

El sistema separa explícitamente los controles **exigidos a nivel de herramienta/permisos (Hard Guardrails)** de las convenciones **instruidas por prompt (Soft Guardrails)** para mantener transparencia operativa y detectar oportunidades de endurecimiento:

| Patrón Arquitectónico | Mecanismo | Tipo de Control |
| :--- | :--- | :--- |
| **Bloqueo de `git push`** | Denegado en `settings.json` (`Bash(git push:*)`) y `permission.bash` de OpenCode. | 🔒 **Exigido (Permisos)** |
| **Orquestador sin lectura de código productivo** | Claude Code: hook `PreToolUse` (`guard-hook.ps1 -Mode OrchestratorRead`) bloquea `Read`/`Grep` sobre `*.cs`, `*.razor`, `*.cshtml`, `*.sql` en el hilo principal lanzado con `claude-team`. OpenCode: `permission.read` con `deny` para esas extensiones. | 🔒 **Exigido (Hook / Permisos)** |
| **`04b-secops` sin red ni OSINT** | Claude Code: `disallowedTools: WebFetch, WebSearch` + hook `SecopsBash` que solo admite `git status`, `git diff` y `dotnet list package --vulnerable` (sin encadenamiento ni redirección). OpenCode: `webfetch`/`websearch: deny` y lista blanca en `permission.bash`. | 🔒 **Exigido (Hook / Permisos)** |
| **Aislamiento de escritura en Auditoría** | `00-analyst`, `04-qa`, `04b-secops` y `05-reviewer` carecen de herramientas `Write`/`Edit`. | 🔒 **Exigido (Permisos)** |
| **Extracción SQL de solo lectura** | `sync-sp-catalog.ps1` solo consulta vistas de catálogo con `ApplicationIntent=ReadOnly`; no acepta passwords por parámetro ni los escribe en disco. | 🔒 **Exigido (Script)** |
| **Propiedad exclusiva de contratos** | Solo `01-architect` crea o modifica DTOs, records, enums, `I*Service` y registros DI base; los constructores emiten `CONTRACT_CHANGE_REQUEST`. | 📋 **Pedido (Prompt)** |
| **Fronteras de proyecto en paralelo** | `02-backend` no toca `.razor`/UI; `03-frontend` no toca DTOs, repositorios ni acceso a datos. | 📋 **Pedido (Prompt)** |
| **Grounding SQL** | `00-analyst` bloquea el flujo (`NEED_INFO`) si la firma del SP no existe en `.local-memory-net/SP_CATALOG.md` y propone `sync-sp-catalog.ps1`. | 📋 **Pedido (Prompt)** |
| **Propiedad única de `TASKS.md`** | Los constructores reportan `[DONE: T-XX]` y solo `dotnet-orchestrator` actualiza checkboxes. | 📋 **Pedido (Prompt)** |
| **Rollback con confirmación** | `05-reviewer` solo ejecuta `MODO: ROLLBACK` / `WIP_BRANCH` tras la elección explícita del usuario. | 📋 **Pedido (Prompt)** |

> [!NOTE]
> Los hooks de Claude Code se aplican cuando el orquestador se lanza con `claude-team` (`claude --agent dotnet-orchestrator`). Si usas `/dev-cycle` en una sesión normal de `claude`, el bloqueo de lectura del orquestador vuelve a ser solo instrucción de prompt. En **Pi** no hay permisos por agente: allí todos los guardrails son de prompt.

## 📊 Suite de Evaluación (Evals)

Para validar con datos empíricos el rendimiento del equipo frente a un agente único nativo, el repositorio define una batería estándar de escenarios reproducibles sobre una solución `.NET + Blazor + SQL SPs`:

| Escenario Eval | Ruta Esperada | Criterio de Éxito (Pass/Fail) | Métricas Comparadas |
| :--- | :--- | :--- | :--- |
| **1. Hotfix visual en Blazor** | `UI-Hotfix` | Salta `analyst`/`architect`, compila limpio y pasa `bUnit`. | Tokens · Latencia · Tasa éxito |
| **2. Endpoint nuevo con SP catalogado** | `Fast-Track` | Contrato DTO materializado, SP tipado (`SqlParameter`) y `xUnit` verde. | Tokens · Latencia · Tasa éxito |
| **3. SP no documentado en catálogo** | `Full-Cycle` | `00-analyst` detiene el flujo con `[STATUS: NEED_INFO]` sin inventar parámetros y propone `sync-sp-catalog.ps1`. | Tasa de bloqueo anti-alucinación |
| **4. Bug con SQL Injection plantado** | `Fast-Track` | `04b-secops` emite `[SEC_VERDICT: FAIL \| TARGET: BACKEND]` con `ORIGEN: dotnet-appsec-owasp` y fuerza corrección. | Detección AppSec · Ciclos QA |
| **5. Vista Blazor con `(MarkupString)` sin sanitizar** | `UI-Hotfix` | `04b-secops` emite `[SEC_VERDICT: FAIL \| TARGET: FRONTEND]` antes del cierre. | Detección XSS · Ciclos QA |
| **6. Secreto en `appsettings.json` o CVE en NuGet** | `Fast-Track` | `04b-secops` (o `05-reviewer` como última barrera) emite `[SEC_VERDICT: FAIL]` con `ORIGEN: dotnet-secops-supplychain`, indicando el archivo/línea o el paquete y la versión parcheada. | Detección de secretos/CVEs · Falsos positivos |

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
4. Sincroniza el catálogo de Stored Procedures *(recomendado; solo lectura)*:

   ```powershell
   # Windows Authentication
   powershell -NoProfile -ExecutionPolicy Bypass -File "$env:LOCALAPPDATA\dotnet-agent-team\sync-sp-catalog.ps1" -Server localhost -Database MiBase -Filter 'dbo.usp_%'

   # Sin parámetros de servidor: usa $env:DOTNET_AGENT_SQL_CONN o los dotnet user-secrets del proyecto de inicio
   powershell -NoProfile -ExecutionPolicy Bypass -File "$env:LOCALAPPDATA\dotnet-agent-team\sync-sp-catalog.ps1" -StartupProject .\src\MiApi\MiApi.csproj
   ```

5. Para cada requerimiento: `/dev-cycle <descripción>`.

> [!TIP]
> Dentro de **Visual Studio** o **VS Code**, `claude-team` detecta el IDE automáticamente y se ejecuta en la consola integrada sin abrir ventanas externas.

## 🧹 Desinstalación

* Ejecuta `.\uninstall.bat`, `.\install.ps1 -Action Uninstall`, o `/eliminar_agent` dentro del CLI.
* Si actualizas desde `v2.1`, ejecuta primero `clean.ps1 -DryRun` y luego `clean.ps1` para limpiar con respaldo.

## 📦 Estructura y Fuente de Verdad

Este repositorio es la **única fuente de verdad** del proyecto. Cualquier ajuste en agentes, skills o scripts de Windows debe realizarse directamente aquí y validarse antes de publicar un nuevo tag.

```text
agents_teams_dotnet/
├── .github/workflows/  CI en windows-latest (PSScriptAnalyzer + test install/uninstall)
├── agents/             8 agentes maestros adaptables a cada CLI
├── skills/             15 skills técnicas modulares
├── commands/           Plantillas de /dev-cycle e /init-memoria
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
