using InvoiceLab;
using Microsoft.AspNetCore.Mvc;

namespace InvoiceLab.Mvc.Controllers;

public sealed class ReportsController : Controller
{
    public IActionResult Index()
    {
        var selected = Request.Query.TryGetValue("month", out var monthValues) ? monthValues.ToString() : InvoiceReport.DefaultMonth;
        if (!InvoiceReport.TryReadMonth(selected, out var month))
        {
            Response.StatusCode = StatusCodes.Status400BadRequest;
            return View(new ReportView("", null));
        }

        var queryPath = Path.Combine(AppContext.BaseDirectory, "Sql", "InvoiceRange.sql");
        return View(new ReportView(InvoiceReport.FormatMonth(month), InvoiceReport.ReadRange(queryPath, month)));
    }
}

public sealed record ReportView(string SelectedMonth, InvoiceReport? Report);
