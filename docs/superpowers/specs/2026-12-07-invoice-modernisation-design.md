# Monthly invoice report modernisation

One read-only monthly invoice report runs as a .NET Framework 4.8 Web Forms page under IIS Express and as an ASP.NET Core MVC view on .NET 10. Both read the same synthetic SQL Server database with Windows authentication. The report displays invoice numbers, dates, customers, amounts, count and total.

The baseline filters the invoice date with YEAR and MONTH. The migration binds an inclusive month start and an exclusive next-month start. The projected columns, ordering, data and date index are shared so the capture isolates the predicate change.

An HTTP test checks both rendered reports against a single expected fixture. The fixture covers previous and next month cutoffs, the first and last instants in the selected month, exact decimal totals and an empty month. Capture actual SQL Server XML plans and logical reads for both variants.
