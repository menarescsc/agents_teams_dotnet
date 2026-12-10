---
description: Inicializa la memoria compartida .local-memory-net del proyecto sin tocar código fuente.
---
Inicializa la memoria del equipo en este repositorio sin modificar código fuente:

1. Crea `.local-memory-net/PROJECT_MAP.md` con los proyectos `.csproj`, su tipo (API, Blazor, Shared, Tests), sus referencias y su frontera (BACKEND, FRONTEND o SHARED).
2. Crea `.local-memory-net/SP_CATALOG.md` con los Stored Procedures que encuentres en archivos `.sql` o en llamadas existentes (`CommandType.StoredProcedure`, Dapper). Marca como **NO VERIFICADO** todo SP cuya firma no esté en un `.sql` del repo.
3. **Sincronización con SQL Server (recomendada):** indica al usuario que puede completar y verificar las firmas reales ejecutando él mismo, en modo solo lectura y sin guardar secretos en el repo:
   `powershell -NoProfile -ExecutionPolicy Bypass -File "$env:LOCALAPPDATA\dotnet-agent-team\sync-sp-catalog.ps1" -Server <servidor> -Database <base> [-Filter 'dbo.usp_%']`
   (Windows Auth; sin `-Server/-Database` usa `$env:DOTNET_AGENT_SQL_CONN` o los `dotnet user-secrets` del proyecto de inicio). El script escribe su sección entre marcadores `SYNC-SP-CATALOG` y conserva lo manual.
4. Crea `.local-memory-net/DECISIONS.md` y `.local-memory-net/LAST_SESSION.md` con un encabezado, y `.local-memory-net/OBSERVATIONS.jsonl` vacío.
5. Si existe `.git/info/exclude`, asegúrate de que contenga `ARCHITECT_SPEC.md`, `TASKS.md`, `.local-memory-net/LAST_SESSION.md` y `.local-memory-net/archive/`.

Responde con un resumen de máximo 5 líneas.
