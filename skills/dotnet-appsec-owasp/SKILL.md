---
name: dotnet-appsec-owasp
description: Reglas de seguridad SAST y OWASP Top 10 / ASVS para código C#, ASP.NET Core, Blazor y llamadas a SQL Server Stored Procedures.
---

# .NET AppSec & OWASP (SAST)

Este skill define las reglas obligatorias de codificación segura y auditoría estática de código productivo (`.cs`, `.razor`, `.cshtml`).

## 👥 Agentes Consumidores
- **`02-backend` y `03-frontend`**: Aplican estas reglas de forma preventiva al escribir código.
- **`04b-secops`**: Audita el `git diff` contra estas reglas antes de aprobar el pase a revisión.

---

## 1. Prevención de SQL Injection (SQLi) en Stored Procedures
- **Prohibido:** Concatenar strings o usar interpolación (`$"EXEC sp_Buscar '{filtro}'"`) en `SqlCommand`, `FromSqlRaw` o `ExecuteSqlRaw`.
- **Obligatorio:** Usar `CommandType.StoredProcedure` con colección explícita de `SqlParameter` tipados (`SqlDbType`, tamaño definido en `VarChar`/`NVarChar` y manejo explícito de `DBNull.Value`).
- **Validación de Ordenamiento Dinámico:** Si un SP recibe columnas para `ORDER BY` dinámico, el backend debe validar el valor contra una lista blanca (allowlist) estricta en C# antes de enviarlo al parámetro.

## 2. Prevención de XSS en Blazor y Razor
- **Prohibido:** Renderizar entrada de usuario o datos provenientes de BD sin sanitizar usando `(MarkupString)` o `@Html.Raw(...)`.
- **Obligatorio:** Confiar en el encoding automático de Razor (`@variable`). Si el requerimiento exige renderizar HTML enriquecido, debe sanitizarse explícitamente en el servidor/cliente con una librería aprobada (ej. `HtmlSanitizer`) antes de envolverlo en `MarkupString`.
- **JavaScript Interop (`IJSRuntime`):** Nunca pasar cadenas construidas con input de usuario a `eval` o funciones JS que manipulen `innerHTML`.

## 3. Control de Acceso y Autorización (Broken Access Control / IDOR)
- **Endpoints y Componentes:** Todo controlador, Minimal API endpoint o página `@page` en Blazor debe tener `[Authorize]` explícito (o `[AllowAnonymous]` justificado si es público).
- **Prevención de IDOR:** En operaciones de lectura/modificación por ID (`GetById`, `Update`, `Delete`), validar que el recurso pertenezca al usuario o tenant autenticado (extraído de `ClaimsPrincipal`, nunca confiado desde un campo oculto o parámetro del request sin verificar).

## 4. Protección CSRF, Deserialización y Manejo de Errores
- **CSRF:** Todo formulario o endpoint que muta estado (`POST`, `PUT`, `DELETE`) autenticado por cookies debe validar tokens Antiforgery (`[ValidateAntiForgeryToken]` o middleware de Antiforgery en Blazor/.NET 8+).
- **Deserialización:** Prohibido usar `BinaryFormatter` o `TypeNameHandling.All` en `Newtonsoft.Json`. Usar `System.Text.Json` con contratos tipados.
- **Exposición de Stack Traces:** Nunca devolver `ex.ToString()` o `ex.StackTrace` en respuestas HTTP de producción; usar `ProblemDetails` genérico y registrar el detalle en el logger estructurado.

---

## 🚨 Formato de Veredicto para `04b-secops`
Si se detecta una violación en código productivo, bloquear el avance emitiendo exactamente:
- Si el fallo está en API, Servicios, Repositorios o SQL:
  `[SEC_VERDICT: FAIL | TARGET: BACKEND]` + Archivo, línea y regla OWASP vulnerada.
- Si el fallo está en componentes `.razor`, JS Interop o manejo de UI:
  `[SEC_VERDICT: FAIL | TARGET: FRONTEND]` + Archivo, línea y regla OWASP vulnerada.
