SELECT InvoiceNumber, InvoiceDate, CustomerName, Amount
FROM dbo.Invoices
WHERE InvoiceDate >= @Start
  AND InvoiceDate < @End
ORDER BY InvoiceDate, InvoiceNumber;
