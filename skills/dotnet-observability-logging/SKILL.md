---
name: dotnet-observability-logging
description: Logging estructurado con ILogger, correlación y HealthChecks para SQL Server.
---
# Observabilidad y Trazabilidad

- Usa `ILogger<T>` con plantillas estructuradas: `_logger.LogInformation("Ejecutando SP {SpName} para {UserId}", sp, id)`. Prohibido `Console.WriteLine`.
- Registra contexto útil en los `catch` sin exponer datos sensibles ni contraseñas.
