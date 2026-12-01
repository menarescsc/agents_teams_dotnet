<div align="center">

# ⚡ .NET Agent Team `v2.2.0`

**Fábrica de software autónoma multi-agente para .NET, C# y Blazor conectada a SQL Server mediante Stored Procedures existentes.**

[![.NET](https://img.shields.io/badge/.NET-C%23%20%7C%20Blazor-512BD4?style=for-the-badge&logo=dotnet&logoColor=white)](#arquitectura-del-sistema)
[![SQL Server](https://img.shields.io/badge/SQL%20Server-Stored%20Procedures-CC2927?style=for-the-badge&logo=microsoftsqlserver&logoColor=white)](#arquitectura-del-sistema)
[![CLIs](https://img.shields.io/badge/CLI-Claude%20%7C%20OpenCode%20%7C%20Pi-0284C7?style=for-the-badge)](#instalación)
[![OS](https://img.shields.io/badge/Windows-10%20%7C%2011%20(PS%205.1%2B)-0078D6?style=for-the-badge&logo=windows&logoColor=white)](#requisitos)

<p>
  <a href="#arquitectura-del-sistema">Arquitectura</a> •
  <a href="#requisitos">Requisitos</a> •
  <a href="#instalación">Instalación</a> •
  <a href="#uso-diario">Uso Diario</a> •
  <a href="#estructura-del-repositorio">Estructura</a>
</p>

</div>

---

## 🏗️ Arquitectura del Sistema

### Plano 1 · Topología de Contenedores, Agentes y Gobernanza (C4 View)

```mermaid
%%{init: {'theme': 'base', 'themeVariables': { 'primaryColor': '#0f172a', 'primaryTextColor': '#f8fafc', 'primaryBorderColor': '#38bdf8', 'lineColor': '#475569', 'secondaryColor': '#1e293b', 'tertiaryColor': '#f8fafc', 'fontSize': '14px'}}}%%
flowchart TB
    DEV(["👨‍💻 <b>Desarrollador .NET</b><br/>Windows Terminal · Visual Studio · VS Code"])

    subgraph STUDIO ["🖥️ ESTUDIO UNIFICADO (Multi-CLI Runtime)"]
        direction LR
        CLI["<b>CLI Host</b><br/>Claude Code · OpenCode · Pi"]
        MON["📊 <b>dashboard.ps1 (Monitor en Vivo)</b><br/>Telemetría 30 cols · Ctx % · Tsk % · Agente · QA/Sec"]
        CLI -.->|"Telemetría .jsonl + TASKS.md"| MON
    end

    DEV ==>|"claude-team / opencode-team"| STUDIO

    subgraph CONTROL ["🧠 CONTROL PLANE · Orquestación & Contexto"]
        direction TB
        ORCH["<b>dotnet-orchestrator (Smart)</b><br/>Engineering Manager · FSM Router<br/><i>Guardrail: Cero lectura de .cs/.razor/.sql</i>"]
        subgraph MEM_DOCS ["Memoria Persistente & Documentación"]
            direction LR
            MEM[("💾 <b>.local-memory-net/</b><br/>PROJECT_MAP · SP_CATALOG<br/>DECISIONS · OBSERVATIONS")]
            ENG[("🧠 <b>Engram MCP</b><br/>Memoria FTS5")]
            C7["📚 <b>Context7 MCP</b><br/>Docs .NET / Blazor"]
        end
        ORCH <--> MEM & ENG
        ORCH -.-> C7
    end

    CLI ==> ORCH

    subgraph EXECUTION ["⚙️ EXECUTION PLANE · Célula de 7 Subagentes"]
        direction TB
        subgraph DEF ["1. Definición & Contratos"]
            direction LR
            A0["<b>00-analyst (Fast)</b><br/><i>Gate Anti-Alucinación SQL</i><br/>Exige sp_helptext / .sql"]
            A1["<b>01-architect (Smart)</b><br/><i>Contratos sin prosa</i><br/>ARCHITECT_SPEC + DTOs Físicos"]
            A0 -->|"READY"| A1
        end

        subgraph PAR ["2. Construcción Paralela (Aislamiento de Escritura)"]
            direction LR
            A2["<b>02-backend (Smart)</b><br/>C# · ADO.NET/Dapper · xUnit<br/><i>Shift-Left dotnet build</i>"]
            A3["<b>03-frontend (Fast)</b><br/>Blazor · EditForm · bUnit<br/><i>Shift-Left dotnet build</i>"]
        end

        subgraph GATE ["3. Aseguramiento, Seguridad & Release"]
            direction LR
            A4["<b>04-qa (Fast)</b><br/>Gate dotnet test<br/><i>Enruta TARGET</i>"]
            A4B["<b>04b-secops (Smart)</b><br/>NuGet CVEs · OWASP<br/><i>Enruta TARGET</i>"]
            A5["<b>05-reviewer (Smart)</b><br/>git diff · Commit AzDO<br/><i>git push bloqueado</i>"]
            A4 -->|"PASS"| A4B -->|"PASS"| A5
        end

        A1 -->|"ARCH_DONE"| A2 & A3
        A2 & A3 -->|"DONE: T-XX"| A4
        A4 -.->|"FAIL | TARGET"| A2 & A3
        A4B -.->|"FAIL | TARGET"| A2 & A3
    end

    ORCH ==>|"Full-Cycle"| A0
    ORCH ==>|"Fast-Track"| A1
    ORCH ==>|"UI-Hotfix"| A3

    subgraph INFRA ["🗄️ SOLUCIÓN .NET & INFRAESTRUCTURA EMPRESARIAL"]
        direction LR
        REPO[("📂 <b>Solución .NET</b><br/>Domain · App · Infra · UI · Tests")]
        SQL[("🛢️ <b>SQL Server</b><br/>Stored Procedures Existentes<br/><i>(Solo lectura firma · Cero DDL)</i>")]
        GIT["☁️ <b>Azure DevOps / Git</b><br/><i>Push Manual Controlado</i>"]
    end

    A2 & A3 <-->|"Lee/Escribe código y tests"| REPO
    A0 -.->|"Valida firmas SP"| SQL
    A2 -->|"Ejecuta SPs tipados"| SQL
    A5 -->|"Prepara commit"| GIT

    style STUDIO fill:#f8fafc,stroke:#64748b,stroke-width:2px,color:#0f172a
    style CONTROL fill:#0f172a,stroke:#38bdf8,stroke-width:2.5px,color:#f8fafc
    style MEM_DOCS fill:#1e293b,stroke:#38bdf8,stroke-width:1px,color:#f8fafc
    style EXECUTION fill:#1e293b,stroke:#0284c7,stroke-width:2px,color:#f8fafc
    style DEF fill:#0c4a6e,stroke:#38bdf8,stroke-width:1.5px,color:#f8fafc
    style PAR fill:#064e3b,stroke:#34d399,stroke-width:1.5px,color:#f8fafc
    style GATE fill:#312e81,stroke:#818cf8,stroke-width:1.5px,color:#f8fafc
    style INFRA fill:#f1f5f9,stroke:#475569,stroke-width:2px,color:#0f172a
```

---

### Plano 2 · Máquina de Estados Dinámica y Secuencia de Ejecución

```mermaid
%%{init: {'theme': 'base', 'themeVariables': { 'actorBkg': '#0f172a', 'actorTextColor': '#f8fafc', 'actorBorder': '#38bdf8', 'signalColor': '#334155', 'signalTextColor': '#0f172a', 'noteBkgColor': '#e0f2fe', 'noteTextColor': '#0c4a6e', 'noteBorderColor': '#0284c7'}}}%%
sequenceDiagram
    autonumber
    actor Dev as 👨‍💻 Desarrollador
    participant Orch as 🧠 dotnet-orchestrator
    participant Ana as 🔍 00-analyst
    participant Arch as 📐 01-architect
    participant Build as ⚙️ 02-backend & 03-frontend
    participant Gate as 🛡️ 04-qa & 04b-secops
    participant Rev as 🚀 05-reviewer

    Dev->>Orch: /dev-cycle <requerimiento>
    Note over Orch: Enrutamiento en 3 Vías:<br/>⚡ UI-Hotfix (Solo Fase 3-5)<br/>⏩ Fast-Track (SP ya en catálogo)<br/>🔄 Full-Cycle (Flujo completo)

    alt Ruta Full-Cycle
        Orch->>Ana: Audita requerimiento vs SP_CATALOG.md y .sql
        alt SP no documentado
            Ana-->>Dev: 🛑 [STATUS: NEED_INFO] Exige EXEC sp_helptext '...'
        else SPs verificados
            Ana-->>Orch: ✅ [STATUS: READY] (Handoff ≤ 5 líneas)
        end
    end

    opt Full-Cycle o Fast-Track
        Orch->>Arch: Genera ARCHITECT_SPEC.md (Cero prosa)
        Arch->>Arch: Materializa DTOs/Interfaces físicos + TASKS.md
        Arch-->>Orch: ✅ [STATUS: ARCH_DONE]
    end

    par Ejecución Paralela (Cero Race Conditions)
        Orch->>Build: [BACKEND] C# + SQL SPs + xUnit + dotnet build
        Orch->>Build: [FRONTEND] Blazor + EditForm + bUnit + dotnet build
    end
    Build-->>Orch: ✅ [DONE: T-01..T-04]
    Orch->>Orch: Marca [x] en TASKS.md (Propiedad exclusiva)

    loop Reparación Quirúrgica (Máx. 3 ciclos)
        Orch->>Gate: dotnet test + Auditoría NuGet CVEs / OWASP
        alt PASS
            Gate-->>Orch: ✅ [QA_VERDICT: PASS] + [SEC_VERDICT: PASS]
        else FAIL con TARGET específico
            Gate-->>Orch: ❌ [FAIL | TARGET: BACKEND o FRONTEND]
            Orch->>Build: Re-invoca ÚNICAMENTE al culpable
        end
    end

    Orch->>Rev: git status -s & git diff --stat
    Rev-->>Dev: 🚀 [REVIEW_VERDICT: PASS] + Mensaje Commit (Push manual)
```

---

### Plano 3 · Ecosistema de las 14 Skills Modulares (Carga Bajo Demanda)

```mermaid
%%{init: {'theme': 'base', 'themeVariables': { 'primaryColor': '#0f172a', 'primaryTextColor': '#f8fafc', 'primaryBorderColor': '#38bdf8', 'lineColor': '#64748b'}}}%%
mindmap
  root((⚡ 14 Skills<br/>.NET Agent Team))
    🎯 Orquestación & TDD
      ub-mode
      step-by-step-tasks
    🛢️ SQL Server & Datos
      dotnet-sql-stored-procedures
      dotnet-efcore-sql
      dotnet-resilience-performance
    ⚙️ Backend & APIs
      dotnet-clean-api
      dotnet-auth-identity
      dotnet-realtime-background
      dotnet-observability-logging
    🖥️ Frontend Blazor
      dotnet-blazor-ui
    🛡️ QA, Debug & AppSec
      dotnet-testing-qa
      dotnet-e2e-playwright
      dotnet-root-cause-debug
      dotnet-appsec-osint
```

---

## 📋 Requisitos

- **Sistema:** Windows 10/11 con PowerShell 5.1 o superior.
- **SDK & CLIs:** .NET SDK y al menos uno de **Claude Code**, **OpenCode** o **Pi**.
- **Opcional:** Windows Terminal *(monitor lateral en vivo)*, Node.js *(MCP Context7)*, Engram *(memoria personal)*.

---

## 🚀 Instalación

### Opción 1 · Instalación rápida en una línea

```powershell
irm https://raw.githubusercontent.com/tu-usuario/dotnet-agent-team/main/get.ps1 | iex
```

Con opciones y sin preguntas:

```powershell
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/tu-usuario/dotnet-agent-team/main/get.ps1))) `
  -Cli Claude -Scope Global -Memory Local -Context7 Yes -Monitor Yes -Unattended
```

### Opción 2 · Instalación desde un clon

```powershell
git clone https://github.com/tu-usuario/dotnet-agent-team.git
cd dotnet-agent-team
.\install.bat
```

O con parámetros:

```powershell
powershell -ExecutionPolicy Bypass -File .\install.ps1 -Cli All -Scope Local -ProjectPath C:\src\MiSolucion
```

<details>
<summary>⚙️ <b>Opciones del instalador (Parámetros)</b></summary>
<br>

| Parámetro | Valores | Por defecto | Descripción |
| :--- | :--- | :---: | :--- |
| `-Action` | `Install`, `Uninstall` | `Install` | Instalar/actualizar o desinstalar |
| `-Cli` | `All`, `Claude`, `OpenCode`, `Pi` | `All` | CLI donde se instala |
| `-Scope` | `Global`, `Local` | `Global` | Todos tus proyectos o uno solo |
| `-ProjectPath` | ruta | carpeta actual | Solución .NET para la instalación local |
| `-Memory` | `Local`, `Engram` | `Local` | `.local-memory-net` (equipo) o Engram MCP (personal) |
| `-Context7` | `Yes`, `No` | `Yes` | MCP con documentación .NET actualizada |
| `-Monitor` | `Yes`, `No` | `Yes` | Monitor lateral en Windows Terminal |
| `-Unattended` | *(switch)* | — | No pregunta nada |

</details>

---

## 💻 Uso Diario

1. Abre una terminal **nueva** dentro de tu solución `.NET`.
2. Ejecuta `claude-team` *(o `opencode-team`)*.
3. Primera vez en el proyecto: `/init-memoria`.
4. Para cada requerimiento: `/dev-cycle <descripción>`.

> [!TIP]
> Si ejecutas `claude-team` dentro de **Visual Studio** o **VS Code**, detecta el IDE automáticamente y corre en la misma consola sin abrir ventanas externas.

---

## 🧹 Desinstalación

- Ejecuta `.\uninstall.bat`, `.\install.ps1 -Action Uninstall`, o el comando `/eliminar_agent` desde el CLI.
- Si vienes de una versión anterior (`v2.1`), ejecuta antes `clean.ps1 -DryRun` para ver qué se quitará y luego `clean.ps1` para limpiar todo con copia de seguridad.

---

## 📦 Estructura del Repositorio

```text
dotnet-agent-team/
├── 📂 agents/       # 8 agentes en formato maestro (install.ps1 los adapta a cada CLI)
├── 📂 skills/       # 14 skills técnicas modulares
├── 📂 commands/     # Plantillas de /dev-cycle, /init-memoria
├── 📂 lib/          # Funciones compartidas por install y uninstall
├── 📂 tools/        # dashboard.ps1 y start-studio.ps1
├── 📜 install.ps1   # Instalador (interactivo o con parámetros)
├── 📜 get.ps1       # Instalador remoto en una línea
└── 📜 clean.ps1     # Limpieza total de versiones anteriores
```

<details>
<summary>🔍 <b>Qué modifica el instalador</b></summary>
<br>

- Agentes, skills y comandos en `~/.claude`, `~/.config/opencode` y `~/.pi/agent` *(o `.claude/`, `.opencode/`, `.pi/` del proyecto en modo local)*. Solo borra archivos del equipo, por nombre exacto.
- Un bloque delimitado en `CLAUDE.md` / `AGENTS.md`.
- Un bloque delimitado con los alias en `Documents\WindowsPowerShell\profile.ps1` *(y en el de PowerShell 7 si está instalado)*.
- Permisos en `settings.json` de Claude *(permite `dotnet build/test`, `git status/diff`; bloquea `git push`)*.
- MCP Context7/Engram: en Claude con `claude mcp add`; en OpenCode en `opencode.json`. No reemplaza entradas existentes.
- Herramientas *(monitor, lanzador, desinstalador)* en `%LOCALAPPDATA%\dotnet-agent-team`.
- Copia de seguridad de cada archivo modificado en `%LOCALAPPDATA%\dotnet-agent-team\backups`.

</details>

> [!NOTE]
> - El monitor lateral lee la telemetría de **Claude Code**; con **OpenCode** solo se abre el CLI.
> - En **Pi**, los subagentes requieren una extensión de subagentes.
> - Si el repositorio es privado, `get.ps1` no podrá descargarlo; usa la instalación desde un clon.