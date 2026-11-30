# .NET Agent Team 2.2.0

Equipo de 8 agentes y 14 skills para proyectos **.NET / C# / Blazor** conectados a **SQL Server mediante Stored Procedures existentes**. Funciona con **Claude Code**, **OpenCode** y **Pi**, incluye memoria compartida del equipo (`.local-memory-net`) y un monitor lateral en vivo para Windows Terminal.

## Requisitos

- Windows 10/11 con PowerShell 5.1 o superior.
- .NET SDK y al menos uno de: Claude Code, OpenCode o Pi.
- Opcional: Windows Terminal (monitor lateral), Node.js (MCP Context7), Engram (memoria personal).

## Instalación rápida (una línea)

```powershell
irm https://raw.githubusercontent.com/tu-usuario/dotnet-agent-team/main/get.ps1 | iex
```

Con opciones y sin preguntas:

```powershell
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/tu-usuario/dotnet-agent-team/main/get.ps1))) -Cli Claude -Scope Global -Memory Local -Context7 Yes -Monitor Yes -Unattended
```

## Instalación desde un clon

```powershell
git clone https://github.com/tu-usuario/dotnet-agent-team.git
cd dotnet-agent-team
.\install.bat
```

O con parámetros: `powershell -ExecutionPolicy Bypass -File .\install.ps1 -Cli All -Scope Local -ProjectPath C:\src\MiSolucion`

## Opciones del instalador

| Parámetro | Valores | Por defecto | Descripción |
|---|---|---|---|
| `-Action` | `Install`, `Uninstall` | `Install` | Instalar/actualizar o desinstalar |
| `-Cli` | `All`, `Claude`, `OpenCode`, `Pi` | `All` | CLI donde se instala |
| `-Scope` | `Global`, `Local` | `Global` | Todos tus proyectos o uno solo |
| `-ProjectPath` | ruta | carpeta actual | Solución .NET para la instalación local |
| `-Memory` | `Local`, `Engram` | `Local` | `.local-memory-net` (equipo) o Engram MCP (personal) |
| `-Context7` | `Yes`, `No` | `Yes` | MCP con documentación .NET actualizada |
| `-Monitor` | `Yes`, `No` | `Yes` | Monitor lateral en Windows Terminal |
| `-Unattended` | (switch) | | No pregunta nada |

## Uso

1. Abre una terminal **nueva** dentro de tu solución .NET.
2. Ejecuta `claude-team` (o `opencode-team`).
3. Primera vez en el proyecto: `/init-memoria`.
4. Para cada requerimiento: `/dev-cycle <descripción>`.

## Desinstalación

`.\uninstall.bat`, `.\install.ps1 -Action Uninstall`, o el comando `/eliminar_agent` desde el CLI.

Si vienes de una versión anterior (v2.1), ejecuta antes `clean.ps1 -DryRun` para ver qué se quitará y luego `clean.ps1` para limpiar todo con copia de seguridad.

## Qué modifica el instalador

- Agentes, skills y comandos en `~/.claude`, `~/.config/opencode` y `~/.pi/agent` (o `.claude/`, `.opencode/`, `.pi/` del proyecto en modo local). Solo borra archivos del equipo, por nombre exacto.
- Un bloque delimitado en `CLAUDE.md` / `AGENTS.md`.
- Un bloque delimitado con los alias en `Documents\WindowsPowerShell\profile.ps1` (y en el de PowerShell 7 si está instalado).
- Permisos en `settings.json` de Claude (permite `dotnet build/test`, `git status/diff`; bloquea `git push`).
- MCP Context7/Engram: en Claude con `claude mcp add`; en OpenCode en `opencode.json`. No reemplaza entradas existentes.
- Herramientas (monitor, lanzador, desinstalador) en `%LOCALAPPDATA%\dotnet-agent-team`.
- Copia de seguridad de cada archivo modificado en `%LOCALAPPDATA%\dotnet-agent-team\backups`.

## Estructura del repositorio

```
agents/      8 agentes en formato maestro (install.ps1 los adapta a cada CLI)
skills/      14 skills técnicas
commands/    plantillas de /dev-cycle, /init-memoria
lib/         funciones compartidas por install y uninstall
tools/       dashboard.ps1 y start-studio.ps1
install.ps1  instalador (interactivo o con parámetros)
get.ps1      instalador remoto en una línea
clean.ps1    limpieza total de versiones anteriores
```

## Notas

- El monitor lateral lee la telemetría de Claude Code; con OpenCode solo se abre el CLI.
- En Pi, los subagentes requieren una extensión de subagentes.
- Si el repositorio es privado, `get.ps1` no podrá descargarlo; usa la instalación desde un clon.
