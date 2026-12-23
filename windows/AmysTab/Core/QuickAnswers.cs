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
        /// <summary>What the command needs to know: how loud, which app.</summary>
        public string[] Values = new string[0];
        /// <summary>What can't be undone waits for a second Enter.</summary>
        public bool AsksTwice;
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
        private sealed class Order { public string Id = "", Icon = "", How = "", Link = "", Name = ""; public QuickPhrase[] Phrases = new QuickPhrase[0]; }
        private sealed class Place { public string Name = ""; public string[] At = new string[0], Ways = new string[0]; }
        private sealed class Unit { public string Group = "", Short = "", Name = ""; public double Size; }
        private const int Longest = 120, ShortestStart = 3;
        private const string Home = "VND";
        private readonly List<Order> commands = new List<Order>();
        private readonly List<Place> sites = new List<Place>(), pages = new List<Place>(), days = new List<Place>();
        private readonly Dictionary<string, List<Unit>> units = new Dictionary<string, List<Unit>>();
        private readonly Dictionary<string, string[]> nicknames = new Dictionary<string, string[]>();
        private string[][] polite = new string[0][];
        /// <summary>The name of the app that is meant, among all of them or only the open ones.</summary>
        public Func<string, bool, string?> FindApp = (name, isOpen) => null;
        public Func<DateTime> Now = () => DateTime.Now;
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
                if (words[0] == "polite") { polite = parts[0].Substring(7).Split(',').Select(p => p.Split(' ')).OrderByDescending(p => p.Length).ToArray(); continue; }
                if (words[0] == "to") { connectors = new HashSet<string>(words.Skip(1)); continue; }
                var others = parts.Length > 3 ? parts[3].Split(',') : new string[0];
                switch (words[0])
                {
                    case "do": commands.Add(new Order { Id = words[1], Icon = words[2], How = words[3], Name = parts[1], Phrases = others.Select(o => new QuickPhrase(o)).ToArray() }); break;
                    case "web": commands.Add(new Order { Id = "url", Icon = words[1], How = words[2], Link = words[3], Name = parts[1], Phrases = others.Select(o => new QuickPhrase(o)).ToArray() }); break;
                    case "site": sites.Add(new Place { Name = parts[1], At = new[] { words[1] }, Ways = parts[2].Split(',') }); break;
                    case "page": pages.Add(new Place { Name = parts[1], At = new[] { words[1], words[2] }, Ways = others }); break;
                    case "day": days.Add(new Place { Name = parts[1], At = words[1].Split(','), Ways = others }); break;
                    case "nickname": foreach (var way in parts[1].Split(',')) nicknames[way] = parts[2].Split(','); break;
                    case "unit":
                        var unit = new Unit { Group = words[1], Size = double.Parse(words[2], CultureInfo.InvariantCulture), Short = words[3], Name = parts[1] };
                        foreach (var way in others) { if (!units.TryGetValue(way, out var same)) units[way] = same = new List<Unit>(); same.Add(unit); }
                        break;
                    case "money":
                        names[words[1]] = parts[1];
                        decimals[words[1]] = int.Parse(words[2]);
                        foreach (var way in others) ways[way] = words[1];
                        break;
                    default: texts[words[1]] = parts[1]; break;
                }
            }
        }

        public string Text(string key, params string[] values) => Fill(texts[key], values);
        private static string Fill(string text, IEnumerable<string> values) { var i = 0; foreach (var value in values) text = text.Replace("{" + i++ + "}", value); return text; }
        private static string Capital(string text) => text.Length == 0 ? text : char.ToUpper(text[0]) + text.Substring(1);
        private static string Clean(string query) => string.Join(" ", FileQuery.Words(query));

        /// <summary>"25*4 bằng bao nhiêu", "25*4=", "đổi 5km sang mile"</summary>
        private static string Question(string query)
        {
            var text = Regex.Replace(Clean(query), @"\s*(\b(la|bang|duoc)|=)?\s*\bbao nhieu\b", " sang");
            return Regex.Replace(Regex.Replace(text, @"(\s+sang|\s*=|\s*\?)+$", ""), "^(doi|tinh) ", "");
        }

        // MARK: commands

        /// <summary>`isSure`: nothing else can be meant, so it may come before the files. The others come after the best of them.</summary>
        public (bool isSure, List<QuickAnswer> answers) Command(string query)
        {
            var none = new List<QuickAnswer>();
            var typed = query.Split(new[] { ' ', '\t' }, StringSplitOptions.RemoveEmptyEntries);
            if (query.Length > Longest || typed.Length == 0) return (false, none);
            var words = typed.Select(DeepText.Fold).Select(w => w.Any(IsDigit) || w == "-" ? w : w.Replace("-", "")).ToArray();
            if (typed.Length == 1 && LinkOf(typed[0]) is string link) return (true, new List<QuickAnswer> { new QuickAnswer { Icon = "🌐", Title = typed[0], Subtitle = Text("online"), Command = "url", Values = new[] { link } } });
            var meant = WithoutPoliteness(words);
            foreach (var (from, to) in meant == (0, words.Length) ? new[] { meant } : new[] { meant, (0, words.Length) })
            {
                string[] said = typed.Skip(from).Take(to - from).ToArray(), folded = words.Skip(from).Take(to - from).ToArray();
                foreach (var command in commands)
                    foreach (var phrase in command.Phrases)
                        if (Answer(command, phrase, said, folded) is QuickAnswer answer) return (command.How != "files", new List<QuickAnswer> { answer });
            }
            if (string.Join(" ", words).Length < ShortestStart) return (false, none);
            return (false, commands.Where(c => c.Link.Length == 0 && !c.Name.Contains("{0}") && c.Phrases.Any(p => !p.Slots.Any() && p.Match(words, (kind, from, to) => false, true) != null)).Select(c => Answer(c)).ToList());
        }

        /// <summary>Searching the web is always possible: the last thing offered.</summary>
        public QuickAnswer? WebSearch(string query)
        {
            query = query.Trim();
            return query.Length < 2 ? null : Answer(commands.First(c => c.Link.Contains("google.com/search?q={0}")), (query, query));
        }

        /// <summary>"mở báo cáo giúp t": what to look for when no file has the whole of it in its name.</summary>
        public string? WithoutVerb(string query)
        {
            var typed = query.Split(new[] { ' ', '\t' }, StringSplitOptions.RemoveEmptyEntries);
            var words = typed.Select(DeepText.Fold).ToArray();
            var (from, to) = WithoutPoliteness(words);
            if (to - from < 2 || Array.IndexOf(new[] { "mo", "tim", "kiem", "xem", "open", "find" }, words[from]) < 0) return null;
            var verb = words[from + 1] == "kiem" && to - from > 2 ? 2 : 1;
            return string.Join(" ", typed.Skip(from + verb).Take(to - from - verb));
        }

        /// <summary>The whole name, else one that starts with it, else one with a word that does. The shortest wins.</summary>
        public static string? Best(string asked, IEnumerable<string> names)
        {
            if (asked.Length < 2) return null;
            var all = names.Select(n => (name: n, folded: DeepText.Fold(n))).OrderBy(n => n.folded.Length).ToList();
            foreach (var fits in new Func<string, bool>[] { n => n == asked, n => asked.Length > 2 && n.StartsWith(asked, StringComparison.Ordinal), n => asked.Length > 2 && n.Contains(" " + asked) })
                if (all.FirstOrDefault(n => fits(n.folded)).name is string best) return best;
            return null;
        }

        private (int from, int to) WithoutPoliteness(string[] words)
        {
            int from = 0, to = words.Length;
            for (var isDone = false; !isDone;)
            {
                isDone = true;
                foreach (var some in polite.Where(p => p.Length < to - from))
                {
                    if (words.Skip(from).Take(some.Length).SequenceEqual(some)) from += some.Length;
                    else if (words.Skip(to - some.Length).Take(some.Length).SequenceEqual(some)) to -= some.Length;
                    else continue;
                    isDone = false;
                    break;
                }
            }
            return (from, to);
        }

        private static string? LinkOf(string word) =>
            !Regex.IsMatch(word, @"^(https?://\S+|([a-z0-9-]+\.)+(com|vn|net|org|edu|gov|io|dev|me|site|co|tv|info)(/\S*)?)$", RegexOptions.IgnoreCase) ? null : word.StartsWith("http", StringComparison.OrdinalIgnoreCase) ? word : "https://" + word;

        /// <summary>`values`: how each slot is shown, and what the action gets.</summary>
        private QuickAnswer Answer(Order command, params (string shown, string value)[] values)
        {
            var isWeb = command.Link.Length > 0;
            return new QuickAnswer
            {
                Icon = command.Icon, Title = Capital(Fill(command.Name, values.Select(v => v.shown))), Subtitle = Text(isWeb ? "online" : "command"), Command = command.Id, AsksTwice = command.How == "twice",
                Values = isWeb ? new[] { Fill(command.Link, values.Select(v => Uri.EscapeDataString(v.value))) } : values.Select(v => v.value).ToArray()
            };
        }

        private QuickAnswer? Answer(Order command, QuickPhrase phrase, string[] typed, string[] words)
        {
            var found = new Dictionary<int, (string shown, string value)>();
            string Joined(string[] all, int from, int to) => string.Join(" ", all.Skip(from).Take(to - from));
            var slots = phrase.Match(words, (kind, from, to) =>
            {
                if (!(Value(kind, Joined(typed, from, to), Joined(words, from, to)) is (string, string) value)) return false;
                found[from] = value;
                return true;
            });
            if (slots == null) return null;
            var values = slots.Select(s => found[s.from]).ToArray();
            var answer = Answer(command, values);
            switch (command.Id)
            {
                case "askDay": return Copying(answer, Now().ToString("D", culture));
                case "askTime": return Copying(answer, Now().ToString("t", culture));
                case "countdown": return Countdown(answer, values[0]);
                case "remind": case "remindAt": case "timer": case "alarm": return Timed(command, answer, phrase, values);
                default: return answer;
            }
        }

        private (string shown, string value)? Value(string kind, string typed, string folded)
        {
            (string, string)? Same(string? text) => text == null ? ((string, string)?)null : (text, text);
            switch (kind)
            {
                case "n": return int.TryParse(folded.TrimEnd('%', ' '), NumberStyles.None, CultureInfo.InvariantCulture, out var number) && number <= 100 ? Same(number.ToString(CultureInfo.InvariantCulture)) : null;
                case "time": return QuickTimes.Duration(folded) is double seconds ? (Lasting(seconds), Exact(seconds)) : ((string, string)?)null;
                case "clock": return QuickTimes.Clock(folded, Now()) is DateTime at ? (at.ToString("t", culture), Exact((at - Now()).TotalSeconds)) : ((string, string)?)null;
                case "app": case "running": return Same(new[] { folded }.Concat(nicknames.TryGetValue(folded, out var real) ? real : new string[0]).Select(n => FindApp(n, kind == "running")).FirstOrDefault(n => n != null));
                case "site": return sites.FirstOrDefault(s => s.Ways.Contains(folded)) is Place site ? (site.Name, site.At[0]) : ((string, string)?)null;
                case "page": return pages.FirstOrDefault(p => p.Ways.Contains(folded)) is Place page ? (page.Name, page.At[1]) : ((string, string)?)null;
                case "day": return DayOf(folded);
                default: return Same(typed);
            }
        }

        private static string Exact(double value) => value.ToString("R", CultureInfo.InvariantCulture);

        private string Lasting(double seconds)
        {
            var all = (int)seconds;
            return string.Join(" ", new[] { ("hour", all / 3600), ("minute", all / 60 % 60), ("second", all % 60) }.Where(p => p.Item2 > 0).Select(p => Text(p.Item1, p.Item2.ToString(CultureInfo.InvariantCulture))));
        }

        private (string shown, string value)? DayOf(string folded)
        {
            (string, string) Made(string name, DateTime date) => (name, date.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture));
            if (QuickTimes.Day(folded, Now()) is DateTime typed) return Made(typed.ToString("dd/MM/yyyy", CultureInfo.InvariantCulture), typed);
            if (!(days.FirstOrDefault(d => d.Ways.Contains(folded)) is Place day)) return null;
            var dates = day.At.Select(a => a.Split('-').Select(int.Parse).ToArray()).Select(p => QuickTimes.Next(p[p.Length - 2], p[p.Length - 1], p.Length == 3 ? p[0] : (int?)null, Now())).Where(d => d != null).ToList();
            return dates.Count == 0 ? ((string, string)?)null : Made(day.Name, dates.Min()!.Value);
        }

        private QuickAnswer Copying(QuickAnswer answer, string title, string? subtitle = null) => new QuickAnswer { Icon = answer.Icon, Title = Capital(title), Subtitle = subtitle ?? Text("result"), Copy = Capital(title) };

        private QuickAnswer Countdown(QuickAnswer answer, (string shown, string value) day)
        {
            var date = DateTime.ParseExact(day.value, "yyyy-MM-dd", CultureInfo.InvariantCulture);
            var left = (date - Now().Date).Days;
            return Copying(answer, left == 0 ? Text("dayToday", day.shown) : left == 1 ? Text("dayTomorrow", day.shown) : Text("daysLeft", left.ToString(CultureInfo.InvariantCulture), day.shown), date.ToString("D", culture));
        }

        /// <summary>The action gets the seconds, then what to say.</summary>
        private QuickAnswer Timed(Order command, QuickAnswer answer, QuickPhrase phrase, (string shown, string value)[] values)
        {
            var kinds = phrase.Slots.ToList();
            var said = kinds.IndexOf("text");
            var seconds = values[said == 0 ? 1 : 0].value;
            if (said >= 0) answer.Title = Capital(Fill(command.Name, new[] { values[said].shown }));
            answer.Subtitle = Text("at", Now().AddSeconds(double.Parse(seconds, CultureInfo.InvariantCulture)).ToString("t", culture));
            answer.Command = "remind";
            answer.Values = new[] { seconds, said >= 0 ? values[said].value : "" };
            return answer;
        }

        // MARK: units

        /// <summary>"5 km sang mile", "37.5 c to f". Both units are needed: "5 m" alone may be anything.</summary>
        public QuickAnswer? Conversion(string query)
        {
            var text = Question(query);
            if (text.Length > Longest || !text.Any(IsDigit)) return null;
            // the shortest number first: "5 k" would be 5000, and "m" the unit
            for (var end = 1; end <= text.Length; end++)
            {
                var words = text.Substring(end).Split(new[] { ' ' }, StringSplitOptions.RemoveEmptyEntries);
                if (!(BothUnits(words) is (Unit from, Unit to)) || !(Calculator.Value(text.Substring(0, end), DecimalMark, false) is double amount)) continue;
                var value = from.Group != "heat" ? amount * from.Size / to.Size : from.Short == "°C" ? amount * 1.8 + 32 : (amount - 32) / 1.8;
                var digits = Math.Abs(value) >= 1 ? 4 : 8;
                return new QuickAnswer { Icon = "📏", Title = Number(value, digits) + " " + to.Short, Subtitle = Number(amount, 8) + " " + from.Short + " · " + from.Name, Copy = Number(value, digits, 0, false) };
            }
            return null;
        }

        private (Unit from, Unit to)? BothUnits(string[] words)
        {
            for (var count = 1; count < words.Length; count++)
            {
                var rest = words.Skip(count).ToArray();
                if (rest.Length > 1 && connectors.Contains(rest[0])) rest = rest.Skip(1).ToArray();
                if (!units.TryGetValue(string.Join(" ", words.Take(count)), out var starts) || !units.TryGetValue(string.Join(" ", rest), out var ends)) continue;
                foreach (var from in starts) if (ends.FirstOrDefault(e => e.Group == from.Group && e.Short != from.Short) is Unit to) return (from, to);
            }
            return null;
        }

        // MARK: sums

        public QuickAnswer? Sum(string query)
        {
            var text = Question(query);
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
            var text = Question(query);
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
