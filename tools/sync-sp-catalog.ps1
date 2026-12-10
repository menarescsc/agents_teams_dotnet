#Requires -Version 5.1
<#
.SYNOPSIS
    Sincroniza .local-memory-net/SP_CATALOG.md con las firmas reales de los Stored Procedures (.NET Agent Team 2.3.0).
.DESCRIPTION
    Solo lectura: consulta sys.procedures, sys.schemas, sys.parameters, sys.types y
    sys.dm_exec_describe_first_result_set_for_object. No ejecuta ningun Stored Procedure
    ni modifica la base de datos (la conexion se abre con ApplicationIntent=ReadOnly).

    Zero-Secrets: este script NO acepta cadenas de conexion ni passwords por parametro y
    nunca las escribe en disco ni en pantalla. Origen de la conexion, en este orden:
      1. -Server y -Database  -> Windows Authentication (Integrated Security=True;TrustServerCertificate=True)
      2. Variable de entorno  -> $env:DOTNET_AGENT_SQL_CONN
      3. dotnet user-secrets  -> del proyecto de inicio (-StartupProject o autodetectado por <UserSecretsId>)

    La seccion generada se escribe entre marcadores; el contenido manual fuera de ellos se conserva.
.EXAMPLE
    .\sync-sp-catalog.ps1 -Server localhost -Database MiBase -Filter 'dbo.usp_%'
.EXAMPLE
    $env:DOTNET_AGENT_SQL_CONN = '...'; .\sync-sp-catalog.ps1 -Filter 'ventas.%'
.EXAMPLE
    .\sync-sp-catalog.ps1 -StartupProject .\src\MiApi\MiApi.csproj -SecretKey 'ConnectionStrings:Default'
#>
[CmdletBinding()]
param(
    [string]$ProjectPath = (Get-Location).Path,
    [string]$Server,
    [string]$Database,
    [string]$StartupProject,
    [string]$SecretKey,
    # Patron LIKE de SQL Server sobre 'esquema.nombre' o sobre el nombre del SP (ej. 'dbo.usp_%', 'usp_Ventas%').
    [string]$Filter,
    [string]$OutputPath,
    [int]$CommandTimeout = 120
)

$ErrorActionPreference = 'Stop'
$BeginMark = '<!-- BEGIN SYNC-SP-CATALOG (generado por sync-sp-catalog.ps1; no editar entre marcadores) -->'
$EndMark   = '<!-- END SYNC-SP-CATALOG -->'

$root = (Resolve-Path -LiteralPath $ProjectPath).Path.TrimEnd('\')
if (-not $OutputPath) { $OutputPath = Join-Path $root '.local-memory-net\SP_CATALOG.md' }

# ------------------------------------------------------------------ conexion (sin secretos en disco)
function Get-UserSecretConnection {
    $csproj = $StartupProject
    if (-not $csproj) {
        $candidates = @(Get-ChildItem -LiteralPath $root -Recurse -Filter '*.csproj' -File -ErrorAction SilentlyContinue |
            Where-Object { $_.FullName -notmatch '\\(bin|obj|node_modules)\\' } |
            Where-Object { Select-String -LiteralPath $_.FullName -Pattern '<UserSecretsId>' -Quiet })
        if ($candidates.Count -eq 1) { $csproj = $candidates[0].FullName }
        elseif ($candidates.Count -gt 1) {
            throw ('Hay varios proyectos con UserSecretsId; indica -StartupProject. Candidatos: ' + (($candidates | ForEach-Object { $_.Name }) -join ', '))
        }
    }
    if (-not $csproj) { return $null }
    if (-not (Get-Command dotnet -ErrorAction SilentlyContinue)) { throw "No se encontro 'dotnet' en el PATH para leer user-secrets." }

    $lines = & dotnet user-secrets list --project $csproj 2>$null
    if ($LASTEXITCODE -ne 0) { throw "No se pudieron leer los user-secrets de $csproj." }
    $secrets = @{}
    foreach ($l in @($lines)) {
        $i = ([string]$l).IndexOf(' = ')
        if ($i -gt 0) { $secrets[([string]$l).Substring(0, $i).Trim()] = ([string]$l).Substring($i + 3) }
    }
    $key = $SecretKey
    if (-not $key) { $key = @($secrets.Keys | Where-Object { $_ -like 'ConnectionStrings:*' } | Sort-Object)[0] }
    if (-not $key -or -not $secrets.ContainsKey($key)) {
        throw "No se encontro la clave de conexion en user-secrets de $(Split-Path -Leaf $csproj). Usa -SecretKey 'ConnectionStrings:<Nombre>'."
    }
    Write-Host "[..] Conexion: user-secrets de $(Split-Path -Leaf $csproj) ($key)" -ForegroundColor Gray
    return $secrets[$key]
}

function Get-ConnectionString {
    if ($Server -or $Database) {
        if (-not ($Server -and $Database)) { throw 'Para Windows Authentication indica -Server y -Database.' }
        Write-Host "[..] Conexion: Windows Authentication ($Server / $Database)" -ForegroundColor Gray
        return "Server=$Server;Database=$Database;Integrated Security=True;TrustServerCertificate=True"
    }
    if ($env:DOTNET_AGENT_SQL_CONN) {
        Write-Host '[..] Conexion: variable de entorno DOTNET_AGENT_SQL_CONN' -ForegroundColor Gray
        return $env:DOTNET_AGENT_SQL_CONN
    }
    $cs = Get-UserSecretConnection
    if ($cs) { return $cs }
    throw 'Sin conexion: usa -Server/-Database (Windows Auth), define $env:DOTNET_AGENT_SQL_CONN o configura dotnet user-secrets en el proyecto de inicio.'
}

Add-Type -AssemblyName System.Data
$builder = New-Object System.Data.SqlClient.SqlConnectionStringBuilder (Get-ConnectionString)
$builder['ApplicationIntent'] = 'ReadOnly'
$builder['Application Name']  = 'dotnet-agent-team-sync-sp-catalog'
$serverName = $builder.DataSource
$dbName     = $builder.InitialCatalog

# ------------------------------------------------------------------ consultas (solo SELECT sobre vistas de catalogo)
$procFilter = @'
p.is_ms_shipped = 0
AND (@filter IS NULL OR (s.name + N'.' + p.name) LIKE @filter OR p.name LIKE @filter)
'@

$sqlProcs = @"
SELECT p.object_id, s.name AS schema_name, p.name AS proc_name, p.modify_date
FROM sys.procedures AS p
JOIN sys.schemas AS s ON s.schema_id = p.schema_id
WHERE $procFilter
ORDER BY s.name, p.name;
"@

$sqlParams = @"
SELECT pa.object_id, pa.parameter_id, pa.name AS param_name, t.name AS type_name,
       pa.max_length, pa.precision, pa.scale, pa.is_output, pa.has_default_value,
       CAST(t.is_table_type AS bit) AS is_table_type, SCHEMA_NAME(t.schema_id) AS type_schema
FROM sys.parameters AS pa
JOIN sys.types AS t ON t.user_type_id = pa.user_type_id
JOIN sys.procedures AS p ON p.object_id = pa.object_id
JOIN sys.schemas AS s ON s.schema_id = p.schema_id
WHERE pa.parameter_id > 0 AND $procFilter
ORDER BY pa.object_id, pa.parameter_id;
"@

$sqlResult = @"
SELECT p.object_id, r.column_ordinal, r.name AS column_name, r.system_type_name,
       r.is_nullable, r.error_message
FROM sys.procedures AS p
JOIN sys.schemas AS s ON s.schema_id = p.schema_id
CROSS APPLY sys.dm_exec_describe_first_result_set_for_object(p.object_id, 0) AS r
WHERE $procFilter
ORDER BY p.object_id, r.column_ordinal;
"@

function Invoke-ReadQuery($Connection, [string]$Sql) {
    $cmd = $Connection.CreateCommand()
    $cmd.CommandText    = $Sql
    $cmd.CommandType    = [System.Data.CommandType]::Text
    $cmd.CommandTimeout = $CommandTimeout
    $p = $cmd.Parameters.Add('@filter', [System.Data.SqlDbType]::NVarChar, 256)
    $p.Value = if ($Filter) { $Filter } else { [DBNull]::Value }
    $table = New-Object System.Data.DataTable
    $reader = $cmd.ExecuteReader()
    try { $table.Load($reader) } finally { $reader.Dispose(); $cmd.Dispose() }
    return , $table
}

$conn = New-Object System.Data.SqlClient.SqlConnection $builder.ConnectionString
$builder.Clear()
try {
    $conn.Open()
    Write-Host "[..] Conectado a $serverName / $dbName (solo lectura)" -ForegroundColor Gray
    $procs   = Invoke-ReadQuery $conn $sqlProcs
    $params  = Invoke-ReadQuery $conn $sqlParams
    $results = Invoke-ReadQuery $conn $sqlResult
} finally {
    $conn.Dispose()
}

# ------------------------------------------------------------------ formato
$SqlDbTypeMap = @{
    bigint = 'BigInt'; binary = 'Binary'; bit = 'Bit'; char = 'Char'; date = 'Date'; datetime = 'DateTime'
    datetime2 = 'DateTime2'; datetimeoffset = 'DateTimeOffset'; decimal = 'Decimal'; numeric = 'Decimal'
    float = 'Float'; image = 'Image'; int = 'Int'; money = 'Money'; nchar = 'NChar'; ntext = 'NText'
    nvarchar = 'NVarChar'; real = 'Real'; smalldatetime = 'SmallDateTime'; smallint = 'SmallInt'
    smallmoney = 'SmallMoney'; sql_variant = 'Variant'; text = 'Text'; time = 'Time'; tinyint = 'TinyInt'
    uniqueidentifier = 'UniqueIdentifier'; varbinary = 'VarBinary'; varchar = 'VarChar'; xml = 'Xml'
}

function Format-Param($r) {
    $type = [string]$r.type_name
    $len  = [int]$r.max_length
    $size = ''
    if ($type -in 'nvarchar', 'nchar') {
        $size = if ($len -eq -1) { 'MAX' } else { [string]($len / 2) }
    } elseif ($type -in 'varchar', 'char', 'varbinary', 'binary') {
        $size = if ($len -eq -1) { 'MAX' } else { [string]$len }
    }
    $sqlType = if ($size) { "$type($size)" }
               elseif ($type -in 'decimal', 'numeric') { "$type($($r.precision),$($r.scale))" }
               elseif ($type -in 'datetime2', 'time', 'datetimeoffset') { "$type($($r.scale))" }
               else { $type }
    $dbType = if ([bool]$r.is_table_type) { "Structured ($($r.type_schema).$type)" }
              elseif ($SqlDbTypeMap.ContainsKey($type)) { $SqlDbTypeMap[$type] } else { "? ($type)" }
    if ($size -eq 'MAX') { $size = '-1 (MAX)' }
    $prec = if ($type -in 'decimal', 'numeric') { "$($r.precision),$($r.scale)" } else { '' }
    $dir  = if ([bool]$r.is_output) { 'OUTPUT' } else { 'INPUT' }
    $def  = if ([bool]$r.has_default_value) { 'si' } else { '' }
    return "| $($r.parameter_id) | ``$($r.param_name)`` | ``$sqlType`` | ``$dbType`` | $size | $prec | $dir | $def |"
}

$paramsByProc = @{}
foreach ($r in $params.Rows) {
    $k = [int]$r.object_id
    if (-not $paramsByProc.ContainsKey($k)) { $paramsByProc[$k] = New-Object System.Collections.ArrayList }
    [void]$paramsByProc[$k].Add($r)
}
$resultsByProc = @{}
foreach ($r in $results.Rows) {
    $k = [int]$r.object_id
    if (-not $resultsByProc.ContainsKey($k)) { $resultsByProc[$k] = New-Object System.Collections.ArrayList }
    [void]$resultsByProc[$k].Add($r)
}

$stamp = Get-Date -Format 'yyyy-MM-dd HH:mm:ss'
$out = New-Object System.Collections.Generic.List[string]
$out.Add($BeginMark)
$out.Add('## Catalogo sincronizado desde SQL Server')
$out.Add('')
$out.Add("- **Sincronizado:** $stamp")
$out.Add("- **Origen:** ``$serverName`` / ``$dbName`` (solo lectura)")
$out.Add("- **Filtro:** " + $(if ($Filter) { "``$Filter``" } else { '(todos los SPs de usuario)' }))
$out.Add("- **Total SPs:** $($procs.Rows.Count)")
$out.Add('- **Estado:** VERIFICADO (firmas extraidas de sys.parameters y sys.dm_exec_describe_first_result_set_for_object)')
$out.Add('')

foreach ($p in $procs.Rows) {
    $id = [int]$p.object_id
    $out.Add("### ``$($p.schema_name).$($p.proc_name)``")
    $out.Add('')
    $out.Add("_Ultima modificacion en BD: $(([datetime]$p.modify_date).ToString('yyyy-MM-dd HH:mm'))_")
    $out.Add('')
    if ($paramsByProc.ContainsKey($id)) {
        $out.Add('| # | Parametro | Tipo SQL | SqlDbType | Size | Prec,Escala | Direccion | Default |')
        $out.Add('| :-- | :-- | :-- | :-- | :-- | :-- | :-- | :-- |')
        foreach ($r in $paramsByProc[$id]) { $out.Add((Format-Param $r)) }
    } else {
        $out.Add('Sin parametros.')
    }
    $out.Add('')
    $rs = if ($resultsByProc.ContainsKey($id)) { $resultsByProc[$id] } else { @() }
    $err = @($rs | Where-Object { $_.error_message -isnot [DBNull] -and $_.error_message })
    if ($err.Count -gt 0) {
        $msg = ([string]$err[0].error_message) -replace '\s+', ' '
        $out.Add("**ResultSet:** NO DETERMINABLE automaticamente ($msg). Verificar con ``EXEC sp_helptext N'$($p.schema_name).$($p.proc_name)'``.")
    } elseif (@($rs).Count -eq 0) {
        $out.Add('**ResultSet:** sin result set (o solo OUTPUT / RETURN_VALUE).')
    } else {
        $out.Add('**ResultSet:**')
        $out.Add('')
        $out.Add('| # | Columna | Tipo | NULL |')
        $out.Add('| :-- | :-- | :-- | :-- |')
        foreach ($c in $rs) {
            $name = if ($c.column_name -is [DBNull] -or -not $c.column_name) { '(sin nombre)' } else { [string]$c.column_name }
            $null_ = if ([bool]$c.is_nullable) { 'si' } else { 'no' }
            $out.Add("| $($c.column_ordinal) | ``$name`` | ``$($c.system_type_name)`` | $null_ |")
        }
    }
    $out.Add('')
}
$out.Add($EndMark)
$block = ($out -join "`r`n")

# ------------------------------------------------------------------ escritura (conserva lo manual fuera de los marcadores)
$dir = Split-Path -Parent $OutputPath
if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
$existing = if (Test-Path -LiteralPath $OutputPath) { [IO.File]::ReadAllText($OutputPath) } else { "# SP_CATALOG`r`n" }
$pattern  = '(?s)' + [regex]::Escape($BeginMark) + '.*?' + [regex]::Escape($EndMark)
$new = if ([regex]::IsMatch($existing, $pattern)) {
    [regex]::Replace($existing, $pattern, $block.Replace('$', '$$'))
} else {
    $existing.TrimEnd() + "`r`n`r`n" + $block
}
[IO.File]::WriteAllText($OutputPath, ($new.TrimEnd() + "`r`n"), (New-Object System.Text.UTF8Encoding($false)))

Write-Host "[OK] $($procs.Rows.Count) Stored Procedures sincronizados en $OutputPath" -ForegroundColor Green
