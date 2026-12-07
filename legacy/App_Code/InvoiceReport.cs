using System;
using System.Collections.Generic;
using System.Data;
using System.Globalization;
using System.IO;
#if NET10_0
using Microsoft.Data.SqlClient;
#else
using System.Data.SqlClient;
#endif

namespace InvoiceLab
{
    public sealed class InvoiceLine
    {
        public InvoiceLine(string number, DateTime date, string customer, decimal amount)
        {
            Number = number;
            Date = date;
            Customer = customer;
            Amount = amount;
        }

        public string Number { get; private set; }
        public DateTime Date { get; private set; }
        public string Customer { get; private set; }
        public decimal Amount { get; private set; }
        public string DateText { get { return Date.ToString("yyyy-MM-dd HH:mm:ss.fff", CultureInfo.InvariantCulture); } }
        public string AmountText { get { return Amount.ToString("0.00", CultureInfo.InvariantCulture); } }
    }

    public sealed class InvoiceReport
    {
        public const string DefaultMonth = "2026-03";
        private const string DefaultConnection =
            @"Server=.\SQLEXPRESS;Database=LegacyDotNetInvoiceLab;Integrated Security=True;Encrypt=True;TrustServerCertificate=True";

        private InvoiceReport(IReadOnlyList<InvoiceLine> lines, decimal total)
        {
            Lines = lines;
            Total = total;
        }

        public IReadOnlyList<InvoiceLine> Lines { get; private set; }
        public decimal Total { get; private set; }
        public string TotalText { get { return Total.ToString("0.00", CultureInfo.InvariantCulture); } }

        public static bool TryReadMonth(string value, out DateTime month)
        {
            return DateTime.TryParseExact(value, "yyyy-MM", CultureInfo.InvariantCulture, DateTimeStyles.None, out month)
                && month < new DateTime(9999, 12, 1);
        }

        public static string FormatMonth(DateTime month)
        {
            return month.ToString("yyyy-MM", CultureInfo.InvariantCulture);
        }

        public static InvoiceReport ReadBaseline(string queryPath, DateTime month)
        {
            return Read(queryPath, command =>
            {
                command.Parameters.Add("@Year", SqlDbType.Int).Value = month.Year;
                command.Parameters.Add("@Month", SqlDbType.Int).Value = month.Month;
            });
        }

        public static InvoiceReport ReadRange(string queryPath, DateTime month)
        {
            return Read(queryPath, command =>
            {
                var start = command.Parameters.Add("@Start", SqlDbType.DateTime2);
                start.Scale = 3;
                start.Value = month;
                var end = command.Parameters.Add("@End", SqlDbType.DateTime2);
                end.Scale = 3;
                end.Value = month.AddMonths(1);
            });
        }

        private static InvoiceReport Read(string queryPath, Action<SqlCommand> bind)
        {
            var connectionString = Environment.GetEnvironmentVariable("INVOICE_LAB_SQL");
            var lines = new List<InvoiceLine>();
            decimal total = 0m;
            using (var connection = new SqlConnection(string.IsNullOrWhiteSpace(connectionString) ? DefaultConnection : connectionString))
            using (var command = new SqlCommand(File.ReadAllText(queryPath), connection))
            {
                bind(command);
                connection.Open();
                using (var reader = command.ExecuteReader())
                {
                    while (reader.Read())
                    {
                        var amount = reader.GetDecimal(3);
                        lines.Add(new InvoiceLine(reader.GetString(0), reader.GetDateTime(1), reader.GetString(2), amount));
                        total += amount;
                    }
                }
            }
            return new InvoiceReport(lines.AsReadOnly(), total);
        }
    }
}
