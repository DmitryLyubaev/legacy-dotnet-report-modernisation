#requires -Version 5.1

$ErrorActionPreference = 'Stop'
$databaseName = 'LegacyDotNetInvoiceLab'
$connectionString = $env:INVOICE_LAB_SQL
if ([string]::IsNullOrWhiteSpace($connectionString)) {
    $connectionString = 'Server=.\SQLEXPRESS;Database=LegacyDotNetInvoiceLab;Integrated Security=True;Encrypt=True;TrustServerCertificate=True'
}

$connectionSettings = [System.Data.SqlClient.SqlConnectionStringBuilder]::new($connectionString)
if ($connectionSettings.InitialCatalog -ne $databaseName -or -not $connectionSettings.IntegratedSecurity) {
    throw "The initializer requires the $databaseName database and Windows authentication."
}
$connectionSettings['Initial Catalog'] = 'master'
$connectionSettings['Pooling'] = $false

$connection = [System.Data.SqlClient.SqlConnection]::new($connectionSettings.ConnectionString)
$command = $connection.CreateCommand()
$command.CommandTimeout = 60
try {
    $connection.Open()
    $command.CommandText = @'
SET NOCOUNT ON;

DECLARE @lockResult int;
EXEC @lockResult = sys.sp_getapplock
    @Resource = N'LegacyDotNetInvoiceLab initializer',
    @LockMode = 'Exclusive',
    @LockOwner = 'Session',
    @LockTimeout = 30000;
IF @lockResult < 0
    THROW 50000, 'Could not lock invoice lab initialization.', 1;

IF DB_ID(N'LegacyDotNetInvoiceLab') IS NULL
    CREATE DATABASE LegacyDotNetInvoiceLab;
'@
    [void]$command.ExecuteNonQuery()

    $connection.ChangeDatabase($databaseName)
    $command.CommandText = [System.IO.File]::ReadAllText((Join-Path $PSScriptRoot '../sql/Seed-Invoices.sql'))
    $invoiceCount = $command.ExecuteScalar()
    Write-Output "Seeded $databaseName ($invoiceCount invoices)."
}
finally {
    $command.Dispose()
    $connection.Dispose()
}
