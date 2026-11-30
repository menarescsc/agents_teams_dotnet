---
name: dotnet-appsec-osint
description: Auditoría de seguridad OWASP Top 10, CVEs en NuGet y detección de secretos.
---
# Seguridad AppSec y OSINT

- Ejecuta `dotnet list package --vulnerable --include-transitive` para detectar CVEs conocidos.
- Audita secretos hardcodeados (connection strings, API keys, contraseñas), IDOR, SQL Injection y XSS (`MarkupString` sin sanitizar).
