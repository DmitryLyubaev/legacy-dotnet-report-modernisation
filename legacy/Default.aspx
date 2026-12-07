<%@ Page Language="C#" EnableViewState="false" %>
<%@ Import Namespace="InvoiceLab" %>
<script runat="server">
    protected InvoiceReport Report;
    protected string SelectedMonth = "";

    protected override void OnLoad(EventArgs e)
    {
        base.OnLoad(e);
        var selected = Request.QueryString["month"];
        var bareKeys = Request.QueryString.GetValues(null);
        if (bareKeys != null && Array.Exists(bareKeys, key => string.Equals(key, "month", StringComparison.OrdinalIgnoreCase)))
            selected = "";

        DateTime month;
        if (!InvoiceReport.TryReadMonth(selected ?? InvoiceReport.DefaultMonth, out month))
        {
            Response.StatusCode = 400;
            Response.TrySkipIisCustomErrors = true;
            return;
        }

        SelectedMonth = InvoiceReport.FormatMonth(month);
        Report = InvoiceReport.ReadBaseline(Server.MapPath("~/App_Data/InvoiceBaseline.sql"), month);
    }
</script>
<!doctype html>
<html lang="en">
<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title>Monthly invoice report | Web Forms</title>
    <link rel="stylesheet" href="report.css">
</head>
<body>
<main>
    <header>
        <p class="platform">ASP.NET Web Forms <span>.NET Framework 4.8</span></p>
        <h1>Monthly invoice report</h1>
    </header>
    <form method="get" action="Default.aspx">
        <label for="month">Invoice month</label>
        <input type="month" id="month" name="month" value="<%: SelectedMonth %>" required>
        <button type="submit">Run report</button>
    </form>
    <% if (Report == null) { %>
        <p role="alert" class="message">Choose a month in YYYY-MM format.</p>
    <% } else { %>
    <section aria-label="Report results">
        <dl class="summary">
            <div><dt>Invoices</dt><dd><output id="invoice-count"><%: Report.Lines.Count %></output></dd></div>
            <div><dt>Total (AUD)</dt><dd><output id="invoice-total"><%: Report.TotalText %></output></dd></div>
        </dl>
        <div class="table-wrap">
            <table id="invoice-rows">
                <thead>
                    <tr><th scope="col">Invoice</th><th scope="col">Issued at</th><th scope="col">Customer</th><th scope="col">Amount (AUD)</th></tr>
                </thead>
                <tbody>
                <% foreach (var line in Report.Lines) { %>
                    <tr><td><%: line.Number %></td><td><%: line.DateText %></td><td><%: line.Customer %></td><td><%: line.AmountText %></td></tr>
                <% } %>
                </tbody>
            </table>
        </div>
        <% if (Report.Lines.Count == 0) { %>
            <p class="message">No invoices for this month.</p>
        <% } %>
    </section>
    <% } %>
</main>
</body>
</html>
