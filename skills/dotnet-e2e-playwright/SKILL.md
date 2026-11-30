---
name: dotnet-e2e-playwright
description: Auditoría visual E2E opcional en navegador real. Ejecutar SOLO si el usuario lo pide explícitamente.
---
# Verificación E2E Opcional con Playwright (Solo Bajo Demanda)

- **Activación:** no ejecutes este flujo por defecto; solo cuando el usuario pida una auditoría visual en navegador.
- **Ciclo de vida controlado (try / finally):** levanta la app con el perfil `Testing` en un puerto efímero y termina siempre el proceso `dotnet` hijo al finalizar.
