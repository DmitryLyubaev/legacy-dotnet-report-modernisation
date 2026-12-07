#requires -Version 7
[CmdletBinding()]
param(
    [string]$LegacyUrl = 'http://localhost:5087/Default.aspx',
    [string]$ModernUrl = 'http://127.0.0.1:5088/'
)

$ErrorActionPreference = 'Stop'
$cases = Get-Content -LiteralPath (Join-Path $PSScriptRoot '../tests/expected-reports.json') -Raw | ConvertFrom-Json

function Assert-Equal($Actual, $Expected, [string]$Label) {
    if ($Actual -cne $Expected) {
        throw "$Label expected '$Expected', received '$Actual'."
    }
}

function Read-Fragment([string]$Html, [string]$Tag, [string]$Id) {
    $pattern = '(?s)<' + $Tag + '\b[^>]*\bid="' + $Id + '"[^>]*>.*?</' + $Tag + '>'
    $match = [regex]::Match($Html, $pattern)
    if (-not $match.Success) { throw "Report is missing the $Id element." }
    return [xml]$match.Value
}

foreach ($site in @(@{ Name = 'Web Forms'; Url = $LegacyUrl }, @{ Name = 'MVC'; Url = $ModernUrl })) {
    foreach ($case in $cases) {
        $context = "$($site.Name) $($case.month)"
        $response = Invoke-WebRequest -Uri "$($site.Url)?month=$($case.month)" -TimeoutSec 30
        Assert-Equal $response.StatusCode 200 "$context HTTP status"
        $table = Read-Fragment $response.Content 'table' 'invoice-rows'
        $records = @($table.SelectNodes('/table/tbody/tr'))
        Assert-Equal $records.Count $case.rows.Count "$context row count"
        $count = Read-Fragment $response.Content 'output' 'invoice-count'
        Assert-Equal $count.DocumentElement.InnerText $case.rows.Count "$context displayed count"
        $total = Read-Fragment $response.Content 'output' 'invoice-total'
        Assert-Equal $total.DocumentElement.InnerText $case.total "$context displayed total"

        for ($row = 0; $row -lt $records.Count; $row++) {
            $cells = @($records[$row].SelectNodes('./td'))
            Assert-Equal $cells.Count $case.rows[$row].Count "$context row $row column count"
            for ($col = 0; $col -lt $cells.Count; $col++) {
                Assert-Equal $cells[$col].InnerText.Trim() $case.rows[$row][$col] "$context row $row column $col"
            }
        }
        Write-Host "$context passed ($($records.Count) rows, $($case.total) AUD)"
    }

    foreach ($query in @('month=2026-13', 'month=', 'month')) {
        $invalid = Invoke-WebRequest -Uri "$($site.Url)?$query" -TimeoutSec 30 -SkipHttpErrorCheck
        Assert-Equal $invalid.StatusCode 400 "$($site.Name) invalid month status for '$query'"
        if ($invalid.Content -notmatch 'Choose a month in YYYY-MM format\.') {
            throw "$($site.Name) omitted the validation message."
        }
    }
    Write-Host "$($site.Name) invalid and empty month parameters passed"
}
