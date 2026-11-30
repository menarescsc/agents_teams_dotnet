---
name: ub-mode
description: Disciplina TDD Red-Green-Refactor, tests obligatorios, compilación Shift-Left por proyecto y aislamiento de escritura entre agentes.
---
# UB-Mode 2.2.0 (Disciplina de Ingeniería y Concurrencia)

- **Definition of Done con tests:** todo desarrollo funcional incluye sus tests unitarios (xUnit en backend) o de componentes (bUnit en frontend para vistas críticas y formularios) antes de cerrar tu turno.
- **Compilación Shift-Left aislada:** compila SOLO los proyectos que tocaste, primero el proyecto de código y luego su proyecto de tests: `dotnet build <Proyecto>.csproj --no-restore --no-dependencies -v q`. Nunca compiles la solución completa en Fase 3: otro constructor puede estar compilando en paralelo y ambos competirían por `obj/` y `bin/`. La compilación completa la hace 04-qa en Fase 4.
- **Paquetes NuGet:** si agregas un paquete, ejecuta `dotnet restore <Proyecto>.csproj` solo sobre tu proyecto.
- **Aislamiento de escritura:** NUNCA modifiques `TASKS.md` ni los DTOs/interfaces compartidos ya materializados por 01-architect. Reporta en tu handoff `[DONE: T-01, T-02]`; solo dotnet-orchestrator actualiza `TASKS.md`.
- **Clean Code:** nombres expresivos, métodos cortos (<30 líneas), inyección de dependencias por interfaz y cero código muerto.
