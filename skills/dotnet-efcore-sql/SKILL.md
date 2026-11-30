---
name: dotnet-efcore-sql
description: Consultas de lectura eficientes cuando exista un DbContext (AsNoTracking, proyecciones a DTO y prevención de N+1).
---
# EF Core Complementario (Solo Lectura / Mapeo)

- Usa `.AsNoTracking()` en todas las consultas de lectura.
- Proyecta directamente a DTOs con `.Select(...)` en lugar de materializar entidades completas.
- Nunca compartas una instancia de `DbContext` entre hilos (`Task.WhenAll`).
