---
name: step-by-step-tasks
description: Contratos compactos en ARCHITECT_SPEC.md, catálogo verificado de Stored Procedures, materialización de DTOs/interfaces compartidas y TASKS.md.
---
# Gestión Paso a Paso y Materialización de Contratos

- **PROJECT_MAP.md:** mantén un mapa ligero en `.local-memory-net/PROJECT_MAP.md` con los `.csproj`, su tipo (API, Blazor, Shared, Tests) y sus referencias.
- **SP_CATALOG.md:** por cada Stored Procedure verificado registra nombre exacto, parámetros (nombre, tipo SQL, tamaño, precisión/escala, IN/OUTPUT) y columnas del primer resultado. Fuente válida: archivos `.sql` del repo o la salida pegada por el usuario de `sys.parameters` / `sp_describe_first_result_set`.
- **ARCHITECT_SPEC.md (cero prosa):** solo nombres exactos de SPs, parámetros `@Input/@Output` con su `SqlDbType` y `Size`, firmas de DTOs (`record`), interfaces y rutas HTTP.
- **Materialización antes del paralelismo:** antes de cerrar la Fase 2 crea físicamente los DTOs e interfaces en el proyecto compartido (Shared/Contracts) y compílalo con `dotnet build <Shared>.csproj --no-restore -v q`.
- **TASKS.md:** lista atómica con checkboxes `- [ ] **T-01** [BACKEND|FRONTEND]: descripción (Archivos: x.cs)`. Es de solo lectura para los constructores.
