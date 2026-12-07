# Invoice query comparison

The March 2026 test ran on SQL Server 2022 Express (16.0.1220.3) with 100,005 synthetic invoices. The seed puts 100,000 invoices in 2022 through 2025 and five fixtures around the requested month. Both queries use `IX_Invoices_InvoiceDate_InvoiceNumber`, keyed by `(InvoiceDate, InvoiceNumber)` and including `CustomerName` and `Amount`.

| Filter | Actual plan | Index rows read | Rows returned | Logical reads |
| --- | --- | ---: | ---: | ---: |
| [`YEAR` and `MONTH`](../legacy/App_Data/InvoiceBaseline.sql) | [Index Scan](plans/invoice-baseline.sqlplan) | 100,005 | 3 | 1,165 |
| [Half-open date range](../legacy/App_Data/InvoiceRange.sql) | [Index Seek](plans/invoice-range.sqlplan) | 3 | 3 | 4 |

The scan reads the covering index and applies `YEAR(InvoiceDate)` and `MONTH(InvoiceDate)` as a filter. The seek uses `InvoiceDate >= @Start AND InvoiceDate < @End` with `datetime2(3)` parameters for midnight on March 1 and April 1. It includes both the first and last March fixtures and excludes the April 1 fixture. The two queries return the same invoice numbers, timestamps, customer names and amounts in the same order.

From the repository root, run these commands with a Windows account that can initialize the lab database and view its execution plans.

```powershell
./scripts/Initialize-Lab.ps1
./scripts/Measure-Sql.ps1
```

The measurement runs the application SQL files with `SET STATISTICS IO` and `SET STATISTICS XML` and checks both results against the March fixtures. To refresh the checked-in plans, run `./scripts/Measure-Sql.ps1 -PlanDirectory ./docs/plans`. The logical reads reflect the seeded data and SQL Server's chosen plans for this run.
