---
description: Inicia el ciclo .NET Agent Team (orquestador) para un requerimiento.
agent: dotnet-orchestrator
---
Inicializa la máquina de estados: consulta `.local-memory-net/LAST_SESSION.md`, ejecuta la Fase 0 (Checkpoint Git con 05-reviewer en `MODO: CHECKPOINT`), elige la ruta (Full-Cycle, Fast-Track o UI-Hotfix) y ejecuta el flujo. Si los 3 ciclos de QA/SecOps se agotan sin `PASS`, emite `[CYCLE_ABORTED: MAX_RETRIES]` y ofrece revertir al checkpoint o aislar el trabajo en `wip/<feature>`. Requerimiento:

$ARGUMENTS
