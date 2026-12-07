SELECT InvoiceNumber, InvoiceDate, CustomerName, Amount
FROM dbo.Invoices
WHERE YEAR(InvoiceDate) = @Year
  AND MONTH(InvoiceDate) = @Month
ORDER BY InvoiceDate, InvoiceNumber;
