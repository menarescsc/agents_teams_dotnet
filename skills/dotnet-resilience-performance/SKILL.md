---
name: dotnet-resilience-performance
description: Resiliencia HTTP (Polly), caché en memoria, paginación y prevención de bloqueo de hilos.
---
# Resiliencia y Alto Rendimiento

- `async/await` de extremo a extremo; prohibido `.Result` y `.Wait()`.
- Pagina las consultas grandes y usa `IMemoryCache` para catálogos maestros de SQL Server.
