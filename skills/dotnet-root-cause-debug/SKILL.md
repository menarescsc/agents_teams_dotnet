---
name: dotnet-root-cause-debug
description: Diagnóstico sistemático de causa raíz antes de aplicar parches en bugs .NET / SQL / Blazor.
---
# Depuración de Causa Raíz

- Reproduce el fallo con un test o una traza exacta antes de tocar código productivo.
- Analiza el StackTrace completo, incluyendo `InnerException` y `SqlException.Number`.
- Corrige la causa raíz, no el síntoma, y deja un test de regresión.
