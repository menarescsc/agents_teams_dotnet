---
description: Inicia el ciclo .NET Agent Team (orquestador) para un requerimiento.
argument-hint: <requerimiento>
---
Actúa en este hilo principal como **dotnet-orchestrator**. Lee el archivo `dotnet-orchestrator.md` de la carpeta `agents` de tu configuración (la del proyecto o la global) y sigue sus instrucciones al pie de la letra.

No lo invoques como subagente: los subagentes no pueden lanzar otros subagentes, así que eres tú quien delega en 00-analyst, 01-architect, 02-backend, 03-frontend, 04-qa, 04b-secops y 05-reviewer.

Antes de enrutar, ejecuta la **Fase 0 (Checkpoint Git)**: invoca a 05-reviewer en `MODO: CHECKPOINT`, registra el resultado en `.local-memory-net/LAST_SESSION.md` y, si había cambios previos sin commitear, advierte al usuario. Si los 3 ciclos de QA/SecOps se agotan sin `PASS`, emite `[CYCLE_ABORTED: MAX_RETRIES]` y ofrece revertir al checkpoint o aislar el trabajo en `wip/<feature>`.

Requerimiento:

$ARGUMENTS
