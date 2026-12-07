#requires -Version 5.1

param([string]$PlanDirectory)

$ErrorActionPreference = 'Stop'

function Measure-InvoiceQuery {
    param($Connection, [string]$QueryName, [string]$FileName, [hashtable]$Parameters)

    $queryPath = Join-Path $PSScriptRoot "../legacy/App_Data/$FileName"
    if (-not (Test-Path -LiteralPath $queryPath -PathType Leaf)) {
        throw "Expected an application query in $FileName."
    }

    $messages = [System.Collections.Generic.List[string]]::new()
    $handler = [System.Data.SqlClient.SqlInfoMessageEventHandler]{
        param($sender, $eventArgs)
        foreach ($entry in $eventArgs.Errors) {
            $messages.Add($entry.Message)
        }
    }
    $rows = [System.Collections.Generic.List[string]]::new()
    $culture = [System.Globalization.CultureInfo]::InvariantCulture
    $command = $Connection.CreateCommand()
    $Connection.add_InfoMessage($handler)
    try {
        $command.CommandText = [System.IO.File]::ReadAllText($queryPath)
        foreach ($name in $Parameters.Keys) {
            $value = $Parameters[$name]
            if ($value -is [datetime]) {
                $parameter = $command.Parameters.Add($name, [System.Data.SqlDbType]::DateTime2)
                $parameter.Scale = 3
            }
            else {
                $parameter = $command.Parameters.Add($name, [System.Data.SqlDbType]::Int)
            }
            $parameter.Value = $value
        }

        $reader = $command.ExecuteReader()
        try {
            while ($reader.Read()) {
                $date = $reader.GetDateTime(1).ToString('yyyy-MM-ddTHH:mm:ss.fff', $culture)
                $amount = $reader.GetDecimal(3).ToString('F2', $culture)
                $rows.Add(('{0}|{1}|{2}|{3}' -f $reader.GetString(0), $date, $reader.GetString(2), $amount))
            }
            if (-not $reader.NextResult() -or -not $reader.Read()) {
                throw "SQL Server did not return actual plan XML for $QueryName."
            }
            [xml]$plan = $reader.GetString(0)
        }
        finally {
            $reader.Dispose()
        }
    }
    finally {
        $Connection.remove_InfoMessage($handler)
        $command.Dispose()
    }

    $io = [regex]::Match(($messages -join "`n"), "(?m)^Table 'Invoices'\. .*?\blogical reads (?<reads>\d+)")
    if (-not $io.Success) {
        throw "SQL Server did not report invoice logical reads for $QueryName."
    }

    $namespaces = [System.Xml.XmlNamespaceManager]::new($plan.NameTable)
    $namespaces.AddNamespace('p', 'http://schemas.microsoft.com/sqlserver/2004/07/showplan')
    $access = $plan.SelectSingleNode("//p:RelOp[p:IndexScan/p:Object[@Table='[Invoices]']]", $namespaces)
    if ($null -eq $access -or $null -eq $access.SelectSingleNode('p:RunTimeInformation', $namespaces)) {
        throw "SQL Server did not report an invoice operator with runtime metrics for $QueryName."
    }

    [pscustomobject]@{
        Query = $QueryName
        Rows = $rows.ToArray()
        PhysicalOperator = $access.GetAttribute('PhysicalOp')
        Index = $access.SelectSingleNode('p:IndexScan/p:Object', $namespaces).GetAttribute('Index')
        LogicalReads = [int]$io.Groups['reads'].Value
        Plan = $plan
    }
}

$connectionString = $env:INVOICE_LAB_SQL
if ([string]::IsNullOrWhiteSpace($connectionString)) {
    $connectionString = 'Server=.\SQLEXPRESS;Database=LegacyDotNetInvoiceLab;Integrated Security=True;Encrypt=True;TrustServerCertificate=True'
}
$connectionSettings = [System.Data.SqlClient.SqlConnectionStringBuilder]::new($connectionString)
if ($connectionSettings.InitialCatalog -ne 'LegacyDotNetInvoiceLab' -or -not $connectionSettings.IntegratedSecurity) {
    throw 'The measurement requires the LegacyDotNetInvoiceLab database and Windows authentication.'
}
$connectionSettings['Pooling'] = $false

$connection = [System.Data.SqlClient.SqlConnection]::new($connectionSettings.ConnectionString)
$setup = $connection.CreateCommand()
try {
    $connection.Open()
    $setup.CommandText = 'SET LANGUAGE us_english; SET STATISTICS IO ON; SET STATISTICS XML ON;'
    [void]$setup.ExecuteNonQuery()
    $baseline = Measure-InvoiceQuery $connection 'Function filter' 'InvoiceBaseline.sql' @{ '@Year' = 2026; '@Month' = 3 }
    $range = Measure-InvoiceQuery $connection 'Half-open range' 'InvoiceRange.sql' @{
        '@Start' = [datetime]::new(2026, 3, 1)
        '@End' = [datetime]::new(2026, 4, 1)
    }
}
finally {
    $setup.Dispose()
    $connection.Dispose()
}

$expected = @(
    'INV-MAR-START|2026-03-01T00:00:00.000|Lakeglass Office|12.40'
    'INV-MAR-MID|2026-03-15T14:30:00.000|Gumtree Studio|0.01'
    'INV-MAR-END|2026-03-31T23:59:59.999|Lakeglass Office|250.19'
) -join "`n"
foreach ($measurement in @($baseline, $range)) {
    if (($measurement.Rows -join "`n") -cne $expected) {
        throw "$($measurement.Query) returned unexpected rows or order for March 2026."
    }
}

if ($PlanDirectory) {
    $outputPath = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($PlanDirectory)
    [void][System.IO.Directory]::CreateDirectory($outputPath)
    $xmlSettings = [System.Xml.XmlWriterSettings]::new()
    $xmlSettings.Encoding = [System.Text.UTF8Encoding]::new($false)
    $xmlSettings.Indent = $true
    $xmlSettings.NewLineChars = "`n"

    $plans = @{ 'invoice-baseline.sqlplan' = $baseline.Plan; 'invoice-range.sqlplan' = $range.Plan }
    foreach ($fileName in $plans.Keys) {
        $plan = $plans[$fileName]
        foreach ($attribute in $plan.SelectNodes('//@Server|//@MachineName|//@ComputerName|//@HostName|//@InstanceName|//@UserName|//@LoginName')) {
            [void]$attribute.OwnerElement.RemoveAttributeNode($attribute)
        }

        $writer = [System.Xml.XmlWriter]::Create((Join-Path $outputPath $fileName), $xmlSettings)
        try {
            $plan.Save($writer)
        }
        finally {
            $writer.Dispose()
        }
    }
}

$baseline, $range | Select-Object Query, PhysicalOperator, Index, @{ Name = 'RowCount'; Expression = { $_.Rows.Count } }, LogicalReads
