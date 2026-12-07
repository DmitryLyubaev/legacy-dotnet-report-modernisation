SET NOCOUNT ON;
SET XACT_ABORT ON;

IF DB_NAME() <> N'LegacyDotNetInvoiceLab'
    THROW 50000, 'Run the seed in the LegacyDotNetInvoiceLab database.', 1;

BEGIN TRANSACTION;

IF OBJECT_ID(N'dbo.Invoices', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.Invoices
    (
        InvoiceNumber nvarchar(32) NOT NULL CONSTRAINT PK_Invoices PRIMARY KEY,
        InvoiceDate datetime2(3) NOT NULL,
        CustomerName nvarchar(80) NOT NULL,
        Amount decimal(19, 2) NOT NULL
    );
END;

WITH Digits AS
(
    SELECT Value FROM (VALUES (0), (1), (2), (3), (4), (5), (6), (7), (8), (9)) AS d(Value)
), Sequence AS
(
    SELECT ones.Value + 10 * tens.Value + 100 * hundreds.Value
        + 1000 * thousands.Value + 10000 * tenThousands.Value AS Number
    FROM Digits AS ones
    CROSS JOIN Digits AS tens
    CROSS JOIN Digits AS hundreds
    CROSS JOIN Digits AS thousands
    CROSS JOIN Digits AS tenThousands
), Fixtures AS
(
    SELECT
        CONCAT(N'INV-HIST-', RIGHT(CONCAT(N'00000', Number), 5)) AS InvoiceNumber,
        DATEADD(MINUTE, Number * 20, CAST('2022-01-01T08:00:00' AS datetime2(3))) AS InvoiceDate,
        CONCAT(N'Sample Customer ', Number % 250 + 1) AS CustomerName,
        CAST((Number % 10000 + 100) / 100.0 AS decimal(19, 2)) AS Amount
    FROM Sequence
    UNION ALL
    SELECT InvoiceNumber, CAST(InvoiceDate AS datetime2(3)), CustomerName, Amount
    FROM (VALUES
        (N'INV-FEB-END',   '2026-02-28T23:59:59.999', N'Juniper Supply',   17.35),
        (N'INV-MAR-START', '2026-03-01T00:00:00.000', N'Lakeglass Office',  12.40),
        (N'INV-MAR-MID',   '2026-03-15T14:30:00.000', N'Gumtree Studio',     0.01),
        (N'INV-MAR-END',   '2026-03-31T23:59:59.999', N'Lakeglass Office', 250.19),
        (N'INV-APR-START', '2026-04-01T00:00:00.000', N'Juniper Supply',   99.50)
    ) AS examples(InvoiceNumber, InvoiceDate, CustomerName, Amount)
)
INSERT dbo.Invoices (InvoiceNumber, InvoiceDate, CustomerName, Amount)
SELECT InvoiceNumber, InvoiceDate, CustomerName, Amount
FROM Fixtures AS fixture
WHERE NOT EXISTS
(
    SELECT 1 FROM dbo.Invoices AS existing WHERE existing.InvoiceNumber = fixture.InvoiceNumber
);

IF NOT EXISTS
(
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID(N'dbo.Invoices') AND name = N'IX_Invoices_InvoiceDate_InvoiceNumber'
)
BEGIN
    CREATE INDEX IX_Invoices_InvoiceDate_InvoiceNumber
    ON dbo.Invoices (InvoiceDate, InvoiceNumber) INCLUDE (CustomerName, Amount);
END;

COMMIT TRANSACTION;

SELECT COUNT_BIG(*) FROM dbo.Invoices;
