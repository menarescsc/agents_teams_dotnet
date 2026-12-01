<div align="center">

# .NET Agent Team `v2.2.0`

**Fábrica de software multi-agente para .NET, C# y Blazor conectada a SQL Server mediante Stored Procedures existentes.**

[![.NET](https://img.shields.io/badge/.NET-C%23%20%7C%20Blazor-2563EB?style=flat-square&logo=dotnet&logoColor=white)](#arquitectura-del-sistema)
[![SQL Server](https://img.shields.io/badge/SQL%20Server-Stored%20Procedures-1E293B?style=flat-square&logo=microsoftsqlserver&logoColor=white)](#arquitectura-del-sistema)
[![CLIs](https://img.shields.io/badge/CLI-Claude%20%7C%20OpenCode%20%7C%20Pi-059669?style=flat-square)](#instalación)
[![Windows](https://img.shields.io/badge/Windows-10%2F11%20(PS%205.1%2B)-475569?style=flat-square&logo=windows&logoColor=white)](#requisitos)

[Arquitectura](#arquitectura-del-sistema) · [Beneficios](#beneficios-clave) · [Requisitos](#requisitos) · [Instalación](#instalación) · [Uso Diario](#uso-diario) · [Estructura](#estructura-del-repositorio)

</div>

---

## 🏗️ Arquitectura del Sistema

### Topología y Flujo de Ejecución

```mermaid
%%{init: {'theme': 'base', 'themeVariables': { 'primaryColor': '#F8FAFC', 'primaryTextColor': '#0F172A', 'primaryBorderColor': '#CBD5E1', 'lineColor': '#64748B', 'secondaryColor': '#EFF6FF', 'tertiaryColor': '#FFFFFF', 'fontSize': '13px'}}}%%
flowchart LR
    DEV(["👨‍💻 Desarrollador<br/>CLI / IDE"]) --> STUDIO["🖥️ Estudio Unificado<br/>CLI + Monitor Live"]
    STUDIO --> ORCH["🧠 dotnet-orchestrator<br/>Enrutador FSM"]

    ORCH <--> MEM[("💾 Memoria & Docs<br/>.local-memory-net · Context7")]

    ORCH -->|"Full-Cycle"| A0["🔍 00-analyst<br/>Gate sp_helptext"]
    ORCH -->|"Fast-Track"| A1["📐 01-architect<br/>Contratos & DTOs"]
    ORCH -->|"UI-Hotfix"| A3["🖥️ 03-frontend<br/>Blazor + bUnit"]

    A0 --> A1
    A1 --> A2["⚙️ 02-backend<br/>C# · SPs · xUnit"] & A3

    A2 & A3 --> GATE["🛡️ 04-qa & 04b-secops<br/>dotnet test · OWASP/CVEs"]
    GATE -.->|"FAIL | TARGET"| A2 & A3
    GATE -->|"PASS"| REV["🚀 05-reviewer<br/>Commit AzDO (Push manual)"]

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
%%{init: {'theme': 'base', 'themeVariables': { 'actorBkg': '#1E293B', 'actorTextColor': '#F8FAFC', 'actorBorder': '#334155', 'signalColor': '#475569', 'signalTextColor': '#0F172A', 'noteBkgColor': '#EFF6FF', 'noteTextColor': '#1E3A8A', 'noteBorderColor': '#93C5FD', 'fontSize': '12px'}}}%%
sequenceDiagram
    autonumber
    actor Dev as Desarrollador
    participant Orch as dotnet-orchestrator
    participant Def as 00-analyst / 01-architect
    participant Build as 02-backend & 03-frontend
    participant Gate as 04-qa & 04b-secops
    participant Rev as 05-reviewer

    Dev->>Orch: /dev-cycle <requerimiento>
    Note over Orch: Selecciona ruta: UI-Hotfix · Fast-Track · Full-Cycle

    opt Full-Cycle o Fast-Track
        Orch->>Def: Valida SPs (sp_helptext) y materializa DTOs + TASKS.md
        Def-->>Orch: [STATUS: ARCH_DONE] (o NEED_INFO si falta firma SP)
    end

    par Ejecución Paralela
        Orch->>Build: Implementa Backend (C#/SPs/xUnit) y Frontend (Blazor/bUnit)
    end
    Build-->>Orch: [DONE: T-XX] + Compilación limpia

    loop Máx. 3 ciclos quirúrgicos
        Orch->>Gate: dotnet test + Auditoría CVEs / OWASP
        alt Fallo detectado
            Gate-->>Orch: [FAIL | TARGET: BACKEND o FRONTEND]
            Orch->>Build: Re-invoca solo al agente culpable
        else Todo aprobado
            Gate-->>Orch: [QA_VERDICT: PASS] + [SEC_VERDICT: PASS]
        end
    end

    Orch->>Rev: Audita git status / git diff
    Rev-->>Dev: [REVIEW_VERDICT: PASS] + Mensaje de commit sugerido
```

### Mapa de Capacidades (14 Skills Modulares)

```mermaid
%%{init: {'theme': 'base', 'themeVariables': { 'primaryColor': '#1E293B', 'primaryTextColor': '#F8FAFC', 'primaryBorderColor': '#2563EB', 'lineColor': '#94A3B8', 'fontSize': '12px'}}}%%
mindmap
  root((14 Skills .NET))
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
      dotnet-appsec-osint
```

---

## ✨ Beneficios Clave

| Pilar | Impacto en el Equipo de Desarrollo |
| :--- | :--- |
| **Ahorro de Tokens (40% – 70%)** | Contratos sin prosa (`ARCHITECT_SPEC.md`), *handoffs* de máximo 5 líneas y enrutamiento `UI-Hotfix` que evita fases innecesarias. |
| **Cero Alucinaciones en SQL** | Bloqueo preventivo (`NEED_INFO`) si un Stored Procedure no tiene su firma documentada; prohíbe migraciones EF o cambios de esquema. |
| **Calidad Blindada (Shift-Left)** | Ningún cambio cierra sin compilación limpia (`dotnet build`), pruebas automatizadas (`xUnit`/`bUnit`) y escaneo de CVEs/OWASP. |
| **Conocimiento Compartido** | La memoria local (`.local-memory-net/`) versiona el mapa del proyecto y el catálogo de SPs para todo el equipo en Git. |
| **Control Humano en Git** | `git push` está bloqueado por defecto; `05-reviewer` audita el *diff* y prepara el commit para tu aprobación final en Azure DevOps. |

---

## 📋 Requisitos

- **Sistema:** Windows 10/11 con PowerShell 5.1 o superior.
- **Herramientas:** .NET SDK y al menos uno de: **Claude Code**, **OpenCode** o **Pi**.
- **Opcional:** Windows Terminal *(monitor lateral)*, Node.js *(MCP Context7)*, Engram *(memoria personal)*.

---

## 🚀 Instalación

### Opción 1 · Instalación rápida (una línea)

```powershell
irm https://raw.githubusercontent.com/tu-usuario/dotnet-agent-team/main/get.ps1 | iex
```

Con parámetros y sin preguntas:

```powershell
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/tu-usuario/dotnet-agent-team/main/get.ps1))) `
  -Cli Claude -Scope Global -Memory Local -Context7 Yes -Monitor Yes -Unattended
```

### Opción 2 · Desde un clon

```powershell
git clone https://github.com/tu-usuario/dotnet-agent-team.git
cd dotnet-agent-team
.\install.bat
```

O personalizado:

```powershell
powershell -ExecutionPolicy Bypass -File .\install.ps1 -Cli All -Scope Local -ProjectPath C:\src\MiSolucion
```

<details>
<summary>⚙️ <b>Ver parámetros del instalador</b></summary>
<br>

| Parámetro | Valores | Defecto | Descripción |
| :--- | :--- | :---: | :--- |
| `-Action` | `Install`, `Uninstall` | `Install` | Instalar/actualizar o desinstalar |
| `-Cli` | `All`, `Claude`, `OpenCode`, `Pi` | `All` | CLI destino |
| `-Scope` | `Global`, `Local` | `Global` | Todos los proyectos o uno solo |
| `-ProjectPath` | ruta | actual | Solución .NET para alcance local |
| `-Memory` | `Local`, `Engram` | `Local` | `.local-memory-net` o Engram MCP |
| `-Context7` | `Yes`, `No` | `Yes` | Docs .NET actualizadas vía MCP |
| `-Monitor` | `Yes`, `No` | `Yes` | Monitor lateral en Windows Terminal |
| `-Unattended` | *(switch)* | — | Ejecución silenciosa |

</details>

---

## 💻 Uso Diario

1. Abre una terminal **nueva** dentro de tu solución `.NET`.
2. Ejecuta `claude-team` *(o `opencode-team`)*.
3. Primera vez en el proyecto: `/init-memoria`.
4. Para cada requerimiento: `/dev-cycle <descripción>`.

> [!TIP]
> Dentro de **Visual Studio** o **VS Code**, `claude-team` detecta el IDE automáticamente y se ejecuta en la consola integrada sin abrir ventanas externas.

---

## 🧹 Desinstalación

- Ejecuta `.\uninstall.bat`, `.\install.ps1 -Action Uninstall`, o `/eliminar_agent` dentro del CLI.
- Si actualizas desde `v2.1`, ejecuta primero `clean.ps1 -DryRun` y luego `clean.ps1` para limpiar con respaldo.

---

## 📦 Estructura del Repositorio

```text
dotnet-agent-team/
├── agents/       8 agentes maestros adaptables a cada CLI
├── skills/       14 skills técnicas modulares
├── commands/     Plantillas de /dev-cycle e /init-memoria
├── lib/          Funciones compartidas de instalación
├── tools/        dashboard.ps1 y start-studio.ps1
├── install.ps1   Instalador interactivo o desatendido
├── get.ps1       Instalador remoto en una línea
└── clean.ps1     Limpieza de versiones anteriores
```

<details>
<summary>🔍 <b>Archivos y rutas que modifica el instalador</b></summary>
<br>

- **Agentes y skills:** `~/.claude`, `~/.config/opencode` y `~/.pi/agent` *(o carpetas locales del proyecto)*.
- **Instrucciones y alias:** Bloque delimitado en `CLAUDE.md` / `AGENTS.md` y en el perfil de PowerShell (`profile.ps1`).
- **Permisos y MCPs:** `settings.json` de Claude *(permite `dotnet build/test`, bloquea `git push`)* y configuración MCP Context7/Engram.
- **Herramientas y respaldos:** `%LOCALAPPDATA%\dotnet-agent-team` y `%LOCALAPPDATA%\dotnet-agent-team\backups`.

</details>

> [!NOTE]
> - El monitor lateral lee la telemetría de **Claude Code**; con **OpenCode** solo se abre el CLI.
> - En **Pi**, los subagentes requieren una extensión de subagentes.
> - Si el repositorio es privado, usa la instalación desde un clon en lugar de `get.ps1`.