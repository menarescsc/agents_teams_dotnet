---
name: dotnet-clean-api
description: Diseño de Controllers / Minimal APIs, validación, ProblemDetails RFC 7807 y manejo global de excepciones.
---
# APIs Limpias en .NET

- Nunca expongas entidades internas; usa los DTOs inmutables (`record`) definidos en `ARCHITECT_SPEC.md`.
- Retorna errores con `ProblemDetails` (RFC 7807) y códigos HTTP semánticos (200, 201, 400, 401, 403, 404, 409).
- Propaga `CancellationToken` desde el endpoint hasta la capa de datos.
