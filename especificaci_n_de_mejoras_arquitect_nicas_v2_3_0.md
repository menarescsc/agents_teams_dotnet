# Tarea: Actualización Arquitectónica v2.3.0 (Auto-Enrutamiento, Grounding SQL, Paralelismo Seguro, Hard Guardrails, Diagnóstico, Rollback y README)

Ejecuta las siguientes mejoras sobre el repositorio `agents_teams_dotnet` para evolucionar la arquitectura a la versión `v2.3.0`, integrando activación automática en lenguaje natural, sincronización segura de SQL Server, aislamiento de contratos en paralelo, endurecimiento de guardrails y la actualización completa de la documentación en `README.md`.

## 0. Activación Automática del Ciclo en Lenguaje Natural (`dotnet-orchestrator` y `CLAUDE.md`/`AGENTS.md`)

Elimina la obligación de escribir `/dev-cycle` manualmente en el uso diario:

* **En `agents/dotnet-orchestrator.md`, `install.ps1` (bloque inyectado en `CLAUDE.md` / `AGENTS.md`) y `commands/dev-cycle.md`:**
  * Configura `dotnet-orchestrator` para que ante **cualquier petición de desarrollo, corrección de bugs o refactorización en lenguaje natural**, active automáticamente la máquina de estados (FSM) y clasifique la ruta (`UI-Hotfix`, `Fast-Track` o `Full-Cycle`) sin exigir el prefijo `/dev-cycle`.
  * Distingue claramente entre **consultas informativas** (preguntas sobre arquitectura o dudas, que responde directo sin modificar código) y **solicitudes de cambio** (que disparan el ciclo completo con checkpoint Git, `TASKS.md`, QA y SecOps).
  * Mantén `/dev-cycle <requerimiento>` disponible únicamente como un alias opcional para forzar explícitamente una ejecución `Full-Cycle` auditada de punta a punta.

## 1. Automatización Segura de `SP_CATALOG.md` (Grounding SQL)

Crea el script `tools/sync-sp-catalog.ps1` para extraer metadatos de Stored Procedures de SQL Server en modo estrictamente **solo lectura** y generar/actualizar `.local-memory-net/SP_CATALOG.md`.

### Requisitos del Script (`tools/sync-sp-catalog.ps1`):

* **Seguridad (Zero-Secrets):**
  * **Prohibido** aceptar o guardar passwords en texto plano en archivos del repositorio.
  * Debe soportar conexión vía **Windows Authentication (`Integrated Security=True;TrustServerCertificate=True`)** o leer la cadena de conexión desde una variable de entorno (`$env:DOTNET_AGENT_SQL_CONN`) o desde `dotnet user-secrets` del proyecto de inicio.
* **Extracción de Metadatos (Solo Lectura):**
  * Consultar `sys.procedures` y `sys.schemas` para listar los SPs (permitiendo filtrar por esquema o prefijo mediante parámetro `-Filter`).
  * Consultar `sys.parameters` + `sys.types` para obtener: nombre del parámetro (`@Param`), tipo SQL (`VARCHAR`, `INT`, `DECIMAL`, etc.), longitud máxima (`max_length`), precisión/escala y dirección (`INPUT` / `OUTPUT`).
  * Ejecutar `sys.dm_exec_describe_first_result_set_for_object(object_id, 0)` para documentar las columnas del `ResultSet` de salida (nombre, tipo y si admite `NULL`).
* **Salida:**
  * Escribir el resultado estructurado en `.local-memory-net/SP_CATALOG.md` con marca de tiempo de sincronización.
* **Integración con `00-analyst` y `/init-memoria`:**
  * Actualiza `commands/init-memoria.md` y `agents/00-analyst.md` para indicar que si falta un SP, se puede ejecutar `tools/sync-sp-catalog.ps1` antes de emitir `[STATUS: NEED_INFO]`.

## 2. Prevención de Colisiones en Ejecución Paralela (`01-architect`, `02-backend`, `03-frontend`)

Elimina las condiciones de carrera cuando `02-backend` y `03-frontend` trabajan en paralelo sobre archivos compartidos.

### Cambios en `agents/01-architect.md`:

* Establece como responsabilidad **exclusiva** de `01-architect` crear y compilar los contratos compartidos antes de emitir `[STATUS: ARCH_DONE]`:
  * Todos los `DTOs`, `Records`, `Enums` de dominio/aplicación y las interfaces de servicio (`I*Service.cs`) en el proyecto `Shared` o `Application`.
  * Si existen registros de inyección de dependencias compartidos en `Program.cs`, `01-architect` debe dejar los registros base o interfaces listas.

### Cambios en `agents/02-backend.md` y `agents/03-frontend.md`:

* Agrega una regla de frontera estricta:
  * **`02-backend`:** Solo puede crear/editar archivos en proyectos de Backend (`Api`, `Application`, `Infrastructure`, `Domain`, `Tests.Unit/Integration`). **Prohibido** modificar archivos `.razor` o proyectos exclusivamente de UI.
  * **`03-frontend`:** Solo puede crear/editar archivos en proyectos de Frontend/Blazor (`Client`, `Web.UI`, `Components`, `Tests.bUnit`). **Prohibido** modificar DTOs compartidos, repositorios o lógica de acceso a datos.
  * Si alguno necesita un campo adicional en un DTO durante la implementación, debe detenerse y solicitar ajuste de contrato al orquestador en lugar de editar el archivo compartido unilateralmente.

## 3. De "Soft Guardrails" a "Hard Guardrails" (`dotnet-orchestrator` y `04b-secops`)

Endurece las restricciones a nivel de configuración y herramientas (`install.ps1` y definiciones de agentes) para que no dependan únicamente de instrucciones de prompt.

### Aislamiento de Contexto en `dotnet-orchestrator`:

* En `agents/dotnet-orchestrator.md` y en la generación de permisos de `install.ps1` (para Claude Code `settings.json` / hooks y OpenCode):
  * Bloquea el acceso de lectura directa (`Read`) del orquestador sobre archivos de código productivo (`**/*.cs`, `**/*.razor`, `**/*.cshtml`, `**/*.sql`).
  * El orquestador solo puede leer archivos de gobernanza y estado (`TASKS.md`, `.local-memory-net/*.md`, logs de resumen de `04-qa` y `04b-secops`).

### Aislamiento Local en `04b-secops`:

* Ahora que OSINT fue removido, restringe las herramientas permitidas en `agents/04b-secops.md` y `install.ps1`:
  * Deniega herramientas de red/navegación (`WebFetch`, `WebSearch`).
  * Limita su ejecución de comandos exclusivamente a auditoría local: `git status`, `git diff`, y `dotnet list package --vulnerable --include-transitive`.

## 4. Diagnóstico Accionable en el Bucle Quirúrgico (`04-qa` y `04b-secops`)

Mejora la calidad de la retroalimentación cuando un Gate falla para evitar que los agentes constructores entren en bucles de prueba y error.

### Cambios en `agents/04-qa.md`:

* Integra el uso obligatorio del skill `dotnet-root-cause-debug` cada vez que `dotnet test` o `dotnet build` falle.
* Al emitir `[QA_VERDICT: FAIL | TARGET: BACKEND]` o `[QA_VERDICT: FAIL | TARGET: FRONTEND]`, `04-qa` debe adjuntar obligatoriamente este bloque estructurado:

  ```markdown
  ### Diagnóstico de Causa Raíz
  - **Archivo y Línea:** <ruta/archivo.cs:linea>
  - **Prueba Fallida:** <NombreDelTest>
  - **Hipótesis de Causa Raíz:** <Explicación técnica concisa del porqué falla>
  - **Acción Correctiva Sugerida:** <Qué ajustar sin romper el contrato>
  ```

### Cambios en `agents/04b-secops.md`:

* Al emitir `[SEC_VERDICT: FAIL | TARGET: ...]`, debe clasificar explícitamente si el bloqueo proviene de `dotnet-appsec-owasp` (SAST) o `dotnet-secops-supplychain` (Secreto/CVE), indicando el archivo, línea y la remediación exacta.

## 5. Rollback Automático (Checkpoints) e Higiene Pre-Commit (`05-reviewer`)

Protege el repositorio local frente a ciclos fallidos y archivos residuales antes del commit.

### Checkpoints en `commands/dev-cycle.md` y `agents/dotnet-orchestrator.md`:

* **Al iniciar cualquier ciclo de cambio:** Verificar el estado de Git. Si hay cambios previos sin commitear, advertir al usuario; crear un punto de restauración ligero (`git stash push -u -m "checkpoint-pre-dev-cycle"` seguido de `git stash apply`, o registrar el hash `HEAD` inicial).
* **Si se agotan los 3 ciclos de QA/SecOps sin lograr `PASS`:**
  * El orquestador detiene el flujo con `[CYCLE_ABORTED: MAX_RETRIES]` y ofrece explícitamente revertir al estado limpio inicial o aislar el trabajo incompleto en una rama `wip/<feature>` para no dejar la rama principal rota.

### Higiene Pre-Commit en `agents/05-reviewer.md`:

* Apoyándose en `dotnet-secops-supplychain`, antes de emitir `[REVIEW_VERDICT: PASS]` y sugerir el mensaje de commit:
  * Verificar que no existan archivos temporales o sensibles sin rastrear (`*.bak`, `*.tmp`, `*.user`, `.env`, `*.pfx`) en `git status`.
  * Verificar que `TASKS.md` tenga todos los checkboxes marcados (`[x]`) y que la solución compile sin errores ni warnings críticos nuevos.

## 6. Generación y Actualización del `README.md` (`v2.3.0`)

Reescribe o actualiza el archivo `README.md` en la raíz del repositorio para documentar todos los cambios de esta versión:

* **Versión y Cabecera:** Actualizar la versión a `v2.3.0` y asegurar que todas las URLs de instalación (`irm`) y comandos `git clone` apunten a `menarescsc/agents_teams_dotnet` (con tag `v2.3.0`).
* **Uso Diario Simplificado:** Documentar que basta con describir el requerimiento en lenguaje natural para activar el ciclo automático (dejando `/dev-cycle` como atajo opcional).
* **Diagramas Mermaid:**
  * Actualizar el `flowchart` y el `sequenceDiagram` reflejando la activación en lenguaje natural, los checkpoints Git del orquestador, la sincronización con `sync-sp-catalog.ps1`, los contratos exclusivos de `01-architect` y el diagnóstico estructurado en los reintentos de QA/SecOps.
  * Actualizar el `mindmap` a **15 Skills Modulares**, asegurando que bajo `QA & AppSec` figuren `dotnet-appsec-owasp` y `dotnet-secops-supplychain`.
* **Tabla de Gobernanza y Guardrails:** Incluir los nuevos Hard Guardrails (`dotnet-orchestrator` sin lectura de código `.cs`/`.razor` y `04b-secops` sin red/OSINT) y la propiedad exclusiva de contratos por `01-architect`.
* **Suite de Evals:** Añadir el escenario 6 de detección de secretos en `appsettings.json` o CVEs en NuGet (`dotnet-secops-supplychain`).
* **Estructura del Repositorio:** Incluir `tools/sync-sp-catalog.ps1` y actualizar el conteo a 15 skills.

## 7. Verificación Final

1. Ejecuta `PSScriptAnalyzer` (si está disponible) sobre `tools/sync-sp-catalog.ps1` e `install.ps1` para validar que no existan errores de sintaxis ni credenciales hardcodeadas.
2. Verifica la coherencia de referencias entre `agents/`, `commands/`, `tools/` y `README.md` (confirmando que no queden URLs de plantilla ni referencias a `dotnet-appsec-osint`).
3. Presenta un resumen con `git status` de todos los archivos creados y actualizados para la versión `v2.3.0`.