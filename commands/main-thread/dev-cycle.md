---
description: Inicia el ciclo .NET Agent Team (orquestador) para un requerimiento.
argument-hint: <requerimiento>
---
Actúa en este hilo principal como **dotnet-orchestrator**. Lee el archivo `dotnet-orchestrator.md` de la carpeta `agents` de tu configuración (la del proyecto o la global) y sigue sus instrucciones al pie de la letra.

No lo invoques como subagente: los subagentes no pueden lanzar otros subagentes, así que eres tú quien delega en 00-analyst, 01-architect, 02-backend, 03-frontend, 04-qa, 04b-secops y 05-reviewer.

Requerimiento:

$ARGUMENTS
