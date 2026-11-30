---
name: dotnet-testing-qa
description: Gate obligatorio de QA: compilación completa de la solución y dotnet test (xUnit + bUnit) con salida mínima.
---
# QA Automatizado en .NET (Gate Obligatorio)

- **Compilación completa:** `dotnet build --nologo -v q` sobre la solución (indica el `.sln` si hay varios).
- **Tests:** `dotnet test --no-build --nologo --verbosity minimal` para toda la suite xUnit y bUnit.
- **Patrón AAA:** los tests siguen Arrange - Act - Assert con nombres `Metodo_Escenario_ResultadoEsperado`.
- **Auditoría de contratos:** DTOs, rutas y validaciones deben coincidir exactamente con `ARCHITECT_SPEC.md`.
- **Solo lectura:** QA no corrige código ni tests; reporta el culpable con `TARGET`.
