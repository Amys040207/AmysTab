using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Text.RegularExpressions;

namespace AmysTab.Core
{
    /// <summary>Something the search box can answer or do by itself, shown among the files. `Command` is empty when there is something to copy.</summary>
    public sealed class QuickAnswer
    {
        public string Icon = "", Title = "", Subtitle = "", Copy = "", Command = "";
        public (string label, string value)[] Facts = new (string, string)[0];
    }

    public sealed class Exchange
    {
        public double Amount;
        public string From = "", To = "";
        public override string ToString() => FormattableString.Invariant($"{Amount} {From} {To}");
    }

    /// <summary>How much of each currency one US dollar buys.</summary>
    public sealed class ExchangeRates
    {
        public readonly Dictionary<string, double> Rates = new Dictionary<string, double>();
        public DateTime Date;

        public static ExchangeRates? Parse(string json)
        {
            var time = Regex.Match(json, "\"time_last_update_unix\"\\s*:\\s*(\\d+)");
            var rates = Regex.Match(json, "\"rates\"\\s*:\\s*\\{([^}]*)\\}");
            if (!Regex.IsMatch(json, "\"result\"\\s*:\\s*\"success\"") || !time.Success || !rates.Success) return null;
            var table = new ExchangeRates { Date = DateTimeOffset.FromUnixTimeSeconds(long.Parse(time.Groups[1].Value)).UtcDateTime };
            foreach (Match rate in Regex.Matches(rates.Groups[1].Value, "\"([A-Z]{3})\"\\s*:\\s*([0-9.eE+-]+)"))
                if (double.TryParse(rate.Groups[2].Value, NumberStyles.Float, CultureInfo.InvariantCulture, out var value)) table.Rates[rate.Groups[1].Value] = value;
            return table.Rates.TryGetValue("USD", out var one) && one == 1 ? table : null;
        }
    }

    /// <summary>Reads a typed question. The same rules as on the Mac (QuickAnswers.swift), see FileSearchSpecs.md.</summary>
    public sealed class QuickAnswers
    {
        private const int Longest = 80, ShortestStart = 3;
        private const string Home = "VND";
        private readonly List<(string id, string icon, string name, string[] ways)> commands = new List<(string, string, string, string[])>();
        private readonly Dictionary<string, string> ways = new Dictionary<string, string>(), names = new Dictionary<string, string>(), texts = new Dictionary<string, string>();
        private readonly Dictionary<string, int> decimals = new Dictionary<string, int>();
        private HashSet<string> connectors = new HashSet<string>();
        private readonly CultureInfo culture;

        private static readonly Lazy<QuickAnswers> shared = new Lazy<QuickAnswers>(() =>
        {
            using (var reader = new StreamReader(typeof(QuickAnswers).Assembly.GetManifestResourceStream("quick-answers.txt")!)) return new QuickAnswers(reader.ReadToEnd(), CultureInfo.CurrentCulture);
        });
        public static QuickAnswers Shared => shared.Value;

        public QuickAnswers(string file, CultureInfo culture)
        {
            this.culture = culture;
            foreach (var line in file.Split('\n').Select(l => l.Trim()).Where(l => l.Length > 0 && l[0] != '#'))
            {
                var parts = line.Split('|').Select(p => p.Trim()).ToArray();
                var words = parts[0].Split(' ');
                if (words[0] == "to") { connectors = new HashSet<string>(words.Skip(1)); continue; }
                var others = parts.Length > 3 ? parts[3].Split(',') : new string[0];
                switch (words[0])
                {
                    case "command": commands.Add((words[1], words[2], parts[1], others)); break;
                    case "money":
                        names[words[1]] = parts[1];
                        decimals[words[1]] = int.Parse(words[2]);
                        foreach (var way in others) ways[way] = words[1];
                        break;
                    default: texts[words[1]] = parts[1]; break;
                }
            }
        }

        public string Text(string key) => texts[key];
        private static string Clean(string query) => string.Join(" ", FileQuery.Words(query));

        // MARK: commands

        /// <summary>`isSure`: typed in full, so it may come before the files. What only starts like a command comes after the best of them.</summary>
        public (bool isSure, List<QuickAnswer> answers) Command(string query)
        {
            query = Clean(query).Replace("-", "");
            var same = commands.Where(c => c.ways.Contains(query)).Take(1).Select(Answer).ToList();
            if (same.Count > 0) return (true, same);
            return (false, query.Length < ShortestStart ? new List<QuickAnswer>() : commands.Where(c => c.ways.Any(w => w.StartsWith(query, StringComparison.Ordinal))).Select(Answer).ToList());
        }

        private QuickAnswer Answer((string id, string icon, string name, string[] ways) command) => new QuickAnswer { Icon = command.icon, Title = command.name, Subtitle = Text("command"), Command = command.id };

        // MARK: sums

        public QuickAnswer? Sum(string query)
        {
            var text = Clean(query);
            // the names of files are full of dates
            if (text.Length > Longest || Regex.IsMatch(text, @"^([0-9]{1,4}([-/.])[0-9]{1,2}\2[0-9]{1,4}|[0-9]{4}-[0-9]{1,2})$")) return null;
            return Calculator.Value(text, DecimalMark, true) is double value ? new QuickAnswer { Icon = "🧮", Title = "= " + Number(value, 10), Subtitle = query.Trim(), Copy = Number(value, 10, 0, false) } : null;
        }

        private char DecimalMark => culture.NumberFormat.NumberDecimalSeparator[0];
        private string Number(double value, int most, int least = 0, bool isGrouped = true) =>
            Exact(value, most).ToString((isGrouped ? "#,##0." : "0.") + new string('0', least) + new string('#', most - least), culture);

        /// <summary>A double itself is only written with 15 digits, and so is what it becomes as a decimal.</summary>
        private static IFormattable Exact(double value, int digits) =>
            value == Math.Round(value) && Math.Abs(value) < 9e15 ? (long)value : Math.Abs(value) < 1e27 ? Math.Round((decimal)value, digits) : (IFormattable)value;

        // MARK: money

        public Exchange? ExchangeOf(string query)
        {
            var text = Clean(query);
            if (text.Length > Longest || !text.Any(IsDigit)) return null;
            var first = new string(text.TakeWhile(c => !IsDigit(c) && c != '(').ToArray());
            ways.TryGetValue(first.Trim(), out var leading);
            if (leading != null) text = text.Substring(first.Length);
            for (var end = text.Length; end > 0; end--)
            {
                var tail = text.Substring(end).Split(new[] { ' ' }, StringSplitOptions.RemoveEmptyEntries);
                if (!(Currencies(tail, leading) is (string from, var to)) || !(Calculator.Value(text.Substring(0, end), DecimalMark, false) is double amount) || amount <= 0) continue;
                to = to ?? (from == Home ? "USD" : Home);
                return from == to ? null : new Exchange { Amount = amount, From = from, To = to };
            }
            return null;
        }

        private static bool IsDigit(char c) => c >= '0' && c <= '9';
        private string? Way(IEnumerable<string> words) => ways.TryGetValue(string.Join(" ", words), out var code) ? code : null;

        /// <summary>What stands after the amount: "usd", "usd sang vnd", "sang usd", or nothing after a leading "$".</summary>
        private (string from, string? to)? Currencies(string[] words, string? leading)
        {
            if (words.Length == 0) return leading == null ? ((string, string?)?)null : (leading, null);
            if (leading != null) return Second(words) is string other ? (leading, other) : ((string, string?)?)null;
            for (var count = words.Length; count > 0; count--)
            {
                if (!(Way(words.Take(count)) is string from)) continue;
                if (count == words.Length) return (from, null);
                if (Second(words.Skip(count).ToArray()) is string to) return (from, to);
            }
            return connectors.Contains(words[0]) && Second(words) is string only ? (Home, only) : ((string, string?)?)null;
        }

        private string? Second(string[] words) => Way(words) ?? (connectors.Contains(words[0]) ? Way(words.Skip(1)) : null);

        public QuickAnswer? Answer(Exchange exchange, ExchangeRates table, string date)
        {
            if (!table.Rates.TryGetValue(exchange.From, out var from) || !table.Rates.TryGetValue(exchange.To, out var to) || from <= 0 || to <= 0) return null;
            var value = exchange.Amount / from * to;
            // "1 VND = 0.00004 USD" tells nobody anything
            var (one, other, rate) = to / from < 0.01 ? (exchange.To, exchange.From, from / to) : (exchange.From, exchange.To, to / from);
            return new QuickAnswer
            {
                Icon = "💵", Title = Money(value, exchange.To), Subtitle = Money(exchange.Amount, exchange.From) + " · " + names[exchange.From], Copy = Number(value, Digits(value, exchange.To), 0, false),
                Facts = new[] { (Text("rate"), $"1 {one} = " + Money(rate, other)), (Text("updated"), date), (Text("source"), "exchangerate-api.com") }
            };
        }

        private string Money(double value, string code)
        {
            var digits = Digits(value, code);
            return Number(value, digits, value == Math.Round(value) ? 0 : Math.Min(digits, 2)) + " " + code;
        }

        /// <summary>A small amount of a strong currency would be rounded to nothing.</summary>
        private int Digits(double value, string code) => value >= 1 ? decimals[code] : value >= 0.01 ? 4 : 8;
    }

    /// <summary>+ - × ÷ ^ %, brackets, and Vietnamese short ways: 500k, 2tr, 1tr5, 3 tỷ. The text is folded already.</summary>
    internal sealed class Calculator
    {
        private readonly string text;
        private readonly char mark;
        private int at, steps;

        private Calculator(string text, char mark) { this.text = text; this.mark = mark; }

        public static double? Value(string text, char mark, bool needsStep)
        {
            var calculator = new Calculator(text.Replace(" cua ", "*").Replace(" of ", "*"), mark);
            if (!(calculator.Sum() is double value) || calculator.Peek() != '\0' || double.IsNaN(value) || double.IsInfinity(value) || needsStep && calculator.steps == 0) return null;
            // 0.1 + 0.2. Whole numbers are exact up to 2^53
            return value == Math.Round(value) && Math.Abs(value) < 9e15 ? value : double.Parse(value.ToString("G12", CultureInfo.InvariantCulture), CultureInfo.InvariantCulture);
        }

        private char Peek() { while (at < text.Length && text[at] == ' ') at++; return at < text.Length ? text[at] : '\0'; }
        private char Take(string marks) { var next = Peek(); if (next == '\0' || marks.IndexOf(next) < 0) return '\0'; at++; return next; }

        private double? Sum()
        {
            if (!(Product() is (double total, _))) return null;
            for (char sign; (sign = Take("+-−")) != '\0';)
            {
                if (!(Product() is (double right, bool isPercent))) return null;
                steps++;
                // 200 + 10% adds a tenth of the 200
                var value = isPercent ? total * right : right;
                total += sign == '+' ? value : -value;
            }
            return total;
        }

        private (double value, bool isPercent)? Product()
        {
            if (!(Power() is (double total, bool isPercent))) return null;
            for (char sign; (sign = Take("*x×/÷:")) != '\0';)
            {
                if (!(Power() is (double right, _))) return null;
                steps++;
                isPercent = false;
                total = "/÷:".IndexOf(sign) >= 0 ? total / right : total * right;
            }
            return (total, isPercent);
        }

        private (double value, bool isPercent)? Power()
        {
            if (Take("-−") != '\0') return Power() is (double turned, bool share) ? (-turned, share) : ((double, bool)?)null;
            if (!(Atom() is double start)) return null;
            if (Take("%") != '\0') { steps++; return (start / 100, true); }
            if (Take("^") == '\0') return (start, false);
            steps++;
            return Power() is (double times, _) ? (Math.Pow(start, times), false) : ((double, bool)?)null;
        }

        private double? Atom()
        {
            if (Take("(") != '\0') return Sum() is double inside && Take(")") != '\0' ? inside : (double?)null;
            Peek();
            var start = at;
            while (at < text.Length && (IsDigit(text[at]) || text[at] == '.' || text[at] == ',')) at++;
            return Number(text.Substring(start, at - start)) is double value ? Shortened(value) : (double?)null;
        }

        private static bool IsDigit(char c) => c >= '0' && c <= '9';
        private static double Read(string digits) => double.Parse(digits, CultureInfo.InvariantCulture);

        /// <summary>Both marks may stand between thousands. A lone one before three digits is read the way this computer writes numbers.</summary>
        private double? Number(string digits)
        {
            if (digits.Length == 0 || !IsDigit(digits[0]) || !IsDigit(digits[digits.Length - 1])) return null;
            var marks = digits.Where(c => !IsDigit(c)).ToArray();
            if (marks.Length == 0) return Read(digits);
            var last = marks[marks.Length - 1];
            var parts = digits.Split(last);
            var isGrouping = marks.Length > 1 ? marks.Distinct().Count() == 1 : last != mark && parts[1].Length == 3 && parts[0].Length <= 3 && parts[0] != "0";
            if (!isGrouping && marks.Count(m => m == last) != 1) return null;
            var groups = isGrouping ? parts : parts[0].Split('.', ',');
            if (groups.Skip(1).Any(g => g.Length != 3) || groups.Length > 1 && groups[0].Length > 3) return null;
            return Read(string.Concat(groups) + (isGrouping ? "" : "." + parts[1]));
        }

        private double Shortened(double value)
        {
            var before = at;
            Peek();
            var start = at;
            while (at < text.Length && char.IsLetter(text[at])) at++;
            double size;
            switch (text.Substring(start, at - start))
            {
                case "k": case "ngan": case "nghin": size = 1e3; break;
                case "tr": case "trieu": size = 1e6; break;
                case "ty": case "ti": size = 1e9; break;
                default: at = before; return value;
            }
            // 1tr5 is a million and a half
            if (size == 1e3 || at >= text.Length || !IsDigit(text[at]) || at + 1 < text.Length && IsDigit(text[at + 1])) return value * size;
            return value * size + (text[at++] - '0') * size / 10;
        }
    }
}
