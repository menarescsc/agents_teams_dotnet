---
name: dotnet-realtime-background
description: SignalR Hubs, System.Threading.Channels y BackgroundService con manejo seguro de scopes.
---
# Tiempo Real y Procesos en Segundo Plano

- En `BackgroundService` / `IHostedService`, resuelve servicios Scoped con `IServiceScopeFactory.CreateAsyncScope()`.
- Usa `System.Threading.Channels` para colas productor-consumidor en memoria sin bloquear hilos.
