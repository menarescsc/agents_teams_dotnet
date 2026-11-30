---
name: dotnet-blazor-ui
description: Componentes Blazor (Server/WASM/Auto), ciclo de vida, EditForm, manejo de estado y tests bUnit.
---
# Estándares de Interfaz Blazor

- Separa la lógica compleja en `@code` o en clases `partial` `.razor.cs`.
- Implementa `IDisposable` / `IAsyncDisposable` si te suscribes a eventos o timers.
- Maneja explícitamente los 3 estados de UI: cargando (`_isLoading`), error (`_errorMessage`) y vacío/datos.
- Usa `EditForm` con `DataAnnotationsValidator` y deshabilita el botón de envío mientras haya una operación asíncrona en curso.
- Crea pruebas bUnit para vistas críticas y formularios antes de pasar a la Fase 4.
