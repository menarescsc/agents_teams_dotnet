# PROJECT_MAP (.NET Agent Team v2.2)

## Estructura de Solución
- **Domain:** (Pendiente de escaneo inicial)
- **Application:** (Pendiente de escaneo inicial)
- **Infrastructure:** (Pendiente de escaneo inicial)
- **Host / UI (Blazor):** (Pendiente de escaneo inicial)

## Convenciones Arquitectónicas
- Flujo de dependencias: Domain <- Application <- Infrastructure <- Host.
- Acceso a datos exclusivamente vía Stored Procedures catalogados en SP_CATALOG.md.
- Control de versiones: git push bloqueado para agentes (solo revisión y commit local).