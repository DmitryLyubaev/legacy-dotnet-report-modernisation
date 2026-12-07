# Legacy .NET report modernisation

One monthly invoice report, implemented as an ASP.NET Web Forms page targeting .NET Framework 4.8 and an ASP.NET Core MVC view targeting .NET 10. Both read the same synthetic SQL Server database. The report lists the invoice number, issue timestamp, customer and amount in AUD, then displays the count and exact total.

## Run it locally

Use Windows with IIS Express 10, .NET Framework 4.8 or its 4.8.1 in-place update, the .NET 10 SDK, PowerShell 7 and SQL Server Express. The default connection uses Windows authentication with `.\SQLEXPRESS` and the dedicated `LegacyDotNetInvoiceLab` database. Use a local account that can create the lab database and inspect its execution plans.

From the checkout root, seed the database. The initializer inserts missing synthetic invoices by invoice number and can be rerun.

```powershell
./scripts/Initialize-Lab.ps1
```

Start Web Forms in one terminal. IIS Express uses the CLR v4.0 setting to host this .NET Framework 4.8 page.

```powershell
$legacyPath = (Resolve-Path ./legacy).Path
& "$env:ProgramFiles\IIS Express\iisexpress.exe" "/path:$legacyPath" /port:5087 /clr:v4.0 /systray:false
```

Start MVC in a second terminal.

```powershell
dotnet run --project ./modern/InvoiceLab.Mvc.csproj -c Release --no-launch-profile -- --urls http://127.0.0.1:5088
```

Open the [Web Forms report](http://localhost:5087/Default.aspx) and the [MVC report](http://127.0.0.1:5088/). To use a different local SQL Server instance, set `INVOICE_LAB_SQL` in the terminal running each app or script. Use the dedicated lab database in the connection string.

## Prove the reports match

Both pages default to March 2026. Run each report for that month and check the first invoice at midnight on March 1, the last one at `23:59:59.999` on March 31, and the total of **AUD 262.60**. Switch to May to see the empty report.

With both servers running, run the same fixture checks against the two HTTP endpoints.

```powershell
./scripts/Test-Reports.ps1
```

The script compares each rendered table row in order against [the expected results](tests/expected-reports.json). It also checks the displayed count and total and verifies HTTP 400 for invalid or empty month parameters.

| Month | Expected rows | Total (AUD) | Boundary covered |
| --- | ---: | ---: | --- |
| February 2026 | 1 | 17.35 | The instant before March starts |
| March 2026 | 3 | 262.60 | The inclusive first instant and the last millisecond of March |
| April 2026 | 1 | 99.50 | The start of April belongs to April |
| May 2026 | 0 | 0.00 | Empty month |

## Compare the SQL

```powershell
./scripts/Measure-Sql.ps1
```

The script runs the same SQL files used by the apps and verifies the same ordered March results. With 100,005 invoices and the same covering index, `YEAR` and `MONTH` produced an index scan with **1,165 logical reads**. The parameterised half-open range produced an index seek with **4 logical reads**. See the [SQL comparison and actual plans](docs/sql-comparison.md) for the measurement and plan refresh command.

The verified local run used IIS Express 10 with .NET Framework 4.8.1, ASP.NET Core 10 and SQL Server 2022 Express. Both reports passed all four month checks and the invalid-parameter checks.

## Licence

MIT. See [LICENSE](LICENSE).
