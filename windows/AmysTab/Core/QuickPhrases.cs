using System;
using System.Collections.Generic;
using System.Globalization;
using System.Linq;
using System.Text.RegularExpressions;

namespace AmysTab.Core
{
    /// <summary>A way to say something, like "nhac {text} sau/trong {time}". The same as on the Mac (QuickPhrases.swift).</summary>
    public sealed class QuickPhrase
    {
        private readonly (string slot, string[] ways, bool isOptional)[] parts;
        public IEnumerable<string> Slots => parts.Where(p => p.slot.Length > 0).Select(p => p.slot);

        public QuickPhrase(string text)
        {
            parts = text.Split(new[] { ' ' }, StringSplitOptions.RemoveEmptyEntries).Select(w =>
                w[0] == '{' ? (w.Trim('{', '}'), new string[0], false) : ("", w.TrimEnd('?').Split('/'), w.EndsWith("?", StringComparison.Ordinal))).ToArray();
        }

        /// <summary>Where the words of each slot start and end, when `fits` takes them.</summary>
        public List<(int from, int to)>? Match(string[] words, Func<string, int, int, bool> fits, bool isStart = false) => Match(words, 0, 0, isStart, fits);

        private List<(int, int)>? Match(string[] words, int part, int at, bool isStart, Func<string, int, int, bool> fits)
        {
            if (at == words.Length && isStart) return new List<(int, int)>();
            if (part == parts.Length) return at == words.Length ? new List<(int, int)>() : null;
            var (slot, ways, isOptional) = parts[part];
            if (slot.Length == 0)
            {
                if (at < words.Length && ways.Any(w => w == words[at] || isStart && at == words.Length - 1 && w.StartsWith(words[at], StringComparison.Ordinal)) && Match(words, part + 1, at + 1, isStart, fits) is List<(int, int)> after) return after;
                return isOptional ? Match(words, part + 1, at, isStart, fits) : null;
            }
            if (isStart) return null;
            for (var end = words.Length; end > at; end--)
            {
                if (!(Match(words, part + 1, end, false, fits) is List<(int, int)> rest) || !fits(slot, at, end)) continue;
                rest.Insert(0, (at, end));
                return rest;
            }
            return null;
        }
    }

    /// <summary>Reads "1h30", "nua tieng", "15h30", "3 gio chieu", "14/2". The text is folded already.</summary>
    public static class QuickTimes
    {
        private static double Size(string unit) =>
            Array.IndexOf(new[] { "giay", "s", "sec", "secs", "second", "seconds" }, unit) >= 0 ? 1 : Array.IndexOf(new[] { "phut", "p", "ph", "m", "min", "mins", "minute", "minutes" }, unit) >= 0 ? 60 : 3600;

        /// <summary>Seconds, a day at most.</summary>
        public static double? Duration(string text)
        {
            string rest = text.Replace("nua tieng", "30 phut").Replace("nua gio", "30 phut").Replace("half an hour", "30 phut");
            double total = 0, last = 0;
            while (rest.Length > 0)
            {
                if (rest == "ruoi" && last >= 60) { total += last / 2; break; }
                var found = Regex.Match(rest, @"^([0-9]+(?:[.,][0-9]+)?)\s*(giay|seconds?|secs?|s|phut|ph|p|minutes?|mins?|m|tieng|gio|hours?|h)?(?![a-z])\s*");
                if (!found.Success || !found.Groups[2].Success && last != 3600 && found.Length != text.Length) return null;
                var unit = found.Groups[2].Success ? Size(found.Groups[2].Value) : 60;
                if (last != 0 && unit >= last) return null;
                total += double.Parse(found.Groups[1].Value.Replace(',', '.'), CultureInfo.InvariantCulture) * unit;
                last = unit;
                rest = rest.Substring(found.Length);
            }
            return total >= 1 && total <= 86400 ? total : (double?)null;
        }

        /// <summary>The next time the clock shows this. Without a part of the day, "3h" is whichever 3 o'clock comes first.</summary>
        public static DateTime? Clock(string text, DateTime now)
        {
            var found = Regex.Match(text, @"^([0-9]{1,2})(?:(?:h|:|\s*gio)\s*([0-9]{1,2}|ruoi)?)?\s*(sang|trua|chieu|toi|dem|am|pm)?$");
            if (!found.Success || text.All(char.IsDigit)) return null;
            int hour = int.Parse(found.Groups[1].Value), minute = found.Groups[2].Value == "ruoi" ? 30 : found.Groups[2].Success ? int.Parse(found.Groups[2].Value) : 0;
            if (hour > 24 || minute > 59) return null;
            int[] hours;
            switch (found.Groups[3].Value)
            {
                case "sang": case "am": hours = new[] { hour % 12 }; break;
                case "trua": hours = new[] { hour < 6 ? hour + 12 : hour }; break;
                case "chieu": case "toi": case "pm": hours = new[] { hour < 12 ? hour + 12 : hour }; break;
                case "dem": hours = new[] { hour == 12 ? 0 : hour > 5 && hour < 12 ? hour + 12 : hour }; break;
                default: hours = hour <= 12 && found.Groups[1].Value[0] != '0' ? new[] { hour % 12, hour % 12 + 12 } : new[] { hour }; break;
            }
            return hours.Select(h => now.Date.AddHours(h % 24).AddMinutes(minute)).Select(t => t > now ? t : t.AddDays(1)).Min();
        }

        /// <summary>"14/2" is the next one, "14/2/2028" that one. From today on.</summary>
        public static DateTime? Day(string text, DateTime now)
        {
            var found = Regex.Match(text, @"^(?:ngay )?([0-9]{1,2})[/-]([0-9]{1,2})(?:[/-]([0-9]{4}))?$");
            return found.Success ? Next(int.Parse(found.Groups[2].Value), int.Parse(found.Groups[1].Value), found.Groups[3].Success ? int.Parse(found.Groups[3].Value) : (int?)null, now) : null;
        }

        public static DateTime? Next(int month, int day, int? year, DateTime now)
        {
            if (month < 1 || month > 12 || day < 1 || year < 1) return null;
            foreach (var one in year is int only ? new[] { only } : Enumerable.Range(now.Year, 9))
                if (day <= DateTime.DaysInMonth(one, month) && new DateTime(one, month, day) >= now.Date) return new DateTime(one, month, day);
            return null;
        }
    }
}
