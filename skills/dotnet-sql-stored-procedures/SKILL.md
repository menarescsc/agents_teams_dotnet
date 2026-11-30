---
name: dotnet-sql-stored-procedures
description: Integración con Stored Procedures ya existentes en SQL Server (ADO.NET / Dapper / EF FromSqlRaw), con verificación de firmas.
---
# Integración con Stored Procedures Existentes (SQL Server)

- **Prohibido alterar el esquema o inventar firmas:** nunca generes migraciones EF Core, `CREATE/ALTER TABLE` ni parámetros que no estén en `ARCHITECT_SPEC.md` o `SP_CATALOG.md`.
- **Cómo verificar una firma** (el usuario ejecuta y pega el resultado):

```sql
SELECT p.parameter_id, p.name, TYPE_NAME(p.user_type_id) AS tipo,
       p.max_length, p.precision, p.scale, p.is_output
FROM sys.parameters AS p
WHERE p.object_id = OBJECT_ID(N'dbo.NombreDelSp')
ORDER BY p.parameter_id;

EXEC sys.sp_describe_first_result_set @tsql = N'dbo.NombreDelSp';
```

  En `nvarchar/nchar`, `max_length` está en bytes: divide por 2 para el `Size`; `-1` significa `MAX`. Si `sp_describe_first_result_set` falla (tablas temporales o SQL dinámico), usa `EXEC sp_helptext N'dbo.NombreDelSp'`.
- **Parametrización:** `SqlParameter` explícitos con `SqlDbType` y `Size`, o parámetros tipados en Dapper con `CommandType.StoredProcedure`. Prohibido concatenar SQL.
- **Nulos y tipos:** convierte `null` a `DBNull.Value` al enviar y valida `reader.IsDBNull(ordinal)` al leer. Respeta `OUTPUT` y `RETURN_VALUE`.
- **Resiliencia:** propaga `CancellationToken` en todas las llamadas asíncronas y envuelve operaciones multi-SP en `SqlTransaction` con `await using`.
