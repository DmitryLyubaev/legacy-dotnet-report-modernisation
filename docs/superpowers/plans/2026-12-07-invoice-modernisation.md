# Monthly invoice report implementation plan

**Goal** Reproduce the legacy monthly invoice report in ASP.NET Core MVC and measure the change to its SQL filter.

**Architecture** Share a dedicated SQL Server database, the invoice presentation values and expected results. Keep each framework's hosting and rendering entry point. The comparison script executes the exact SQL files used by the screens.

**Design** [Monthly invoice report modernisation](../specs/2026-12-07-invoice-modernisation-design.md)

1. Add fixture expectations and a parity check over the actual rendered HTTP responses.
2. Seed the synthetic database, implement both query variants, and record actual plans and logical reads.
3. Implement the ASPX page and .NET 10 MVC report. Run the parity check against IIS Express and Kestrel.
4. Verify the walkthrough and record the measured results in the private repo.
