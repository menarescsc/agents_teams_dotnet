# DECISIONS (Registro de Decisiones Técnicas)

- **[v2.2] Auditoría SecOps Diferencial:** Los CVEs heredados en `SECURITY_BASELINE.json` son informativos (`ADVISORY`); solo bloquean vulnerabilidades nuevas en el `git diff`.
- **[v2.2] Pruebas en Sistemas con SPs:** Los tests xUnit validan contratos, mapeo de parámetros (`SqlParameter`/`DBNull.Value`) y lógica de negocio mediante interfaces de repositorio.