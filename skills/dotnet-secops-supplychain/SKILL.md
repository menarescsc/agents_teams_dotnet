---
name: dotnet-secops-supplychain
description: Auditoría de secretos expuestos en git diff/configuración y escaneo de vulnerabilidades (CVEs) en dependencias NuGet.
---

# .NET SecOps: Secretos y Supply Chain (SCA)

Este skill regula la higiene del repositorio antes del commit, asegurando que no se filtren credenciales ni se introduzcan paquetes NuGet con vulnerabilidades conocidas.

## 👥 Agentes Consumidores
- **`04b-secops`**: Ejecuta el escaneo de dependencias y auditoría de secretos en el Gate de Seguridad.
- **`05-reviewer`**: Verifica `git status` y `git diff --staged` como última barrera antes de redactar el commit.

---

## 1. Detección de Secretos y Credenciales (Secret Scanning)
Auditar todos los archivos nuevos o modificados (`git status` y `git diff`) buscando:
- **Cadenas de conexión SQL:** `Server=...;User Id=...;Password=...` o credenciales embebidas en `appsettings.json`, `appsettings.Development.json`, `.cs` o scripts `.ps1`/`.sql`.
- **Tokens y Llaves:** Tokens PAT de Azure DevOps, API Keys, secretos JWT (`SigningKey`), Client Secrets de Entra ID / Azure AD o claves privadas.
- **Regla de Remediación:** Las credenciales deben consumirse vía `IConfiguration` respaldada por `dotnet user-secrets` (local) o Azure Key Vault / Variables de entorno (CI/CD), dejando solo placeholders vacíos en `appsettings.json`.

## 2. Archivos Sensibles Prohibidos en Git
Bloquear inmediatamente si aparecen en `git status` archivos como:
- Certificados y llaves: `*.pfx`, `*.p12`, `*.pem`, `*.key`
- Variables de entorno locales: `.env`, `.env.*`
- Volcados de memoria o backups de BD: `*.dmp`, `*.bak`, `*.bacpac`
- Configuraciones locales de usuario: `*.user`, `launchSettings.json` con secretos inyectados.

## 3. Auditoría de Dependencias NuGet (SCA / CVEs)
Siempre que se modifique un archivo `*.csproj`, `Directory.Packages.props` o `packages.lock.json`, ejecutar el comando nativo del SDK:

```bash
dotnet list package --vulnerable --include-transitive
```

- **Criterio de Bloqueo:** Si el comando reporta vulnerabilidades con severidad **High** o **Critical** en paquetes directos o transitivos:
  - Identificar el paquete afectado y la versión parcheada recomendada.
  - Bloquear el pase para que `02-backend` o `03-frontend` actualice la referencia en el `.csproj`.

---

## 🚨 Formato de Veredicto para `04b-secops` y `05-reviewer`
- Si hay secretos expuestos o CVEs High/Critical en proyectos de backend/solución:
  `[SEC_VERDICT: FAIL | TARGET: BACKEND]` + Detalle del secreto/archivo o salida del CVE de NuGet.
- Si el CVE o archivo sensible pertenece exclusivamente al proyecto Blazor/Frontend:
  `[SEC_VERDICT: FAIL | TARGET: FRONTEND]` + Detalle del hallazgo.
- Si todo está limpio:
  `[SEC_VERDICT: PASS]`
