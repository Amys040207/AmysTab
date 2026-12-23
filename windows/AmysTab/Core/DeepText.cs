using System;
using System.Globalization;
using System.Linq;
using System.Text;

namespace AmysTab.Core
{
    public sealed class Snippet
    {
        public readonly string Before, Match, After;
        public Snippet(string before, string match, string after) { Before = before; Match = match; After = after; }
    }

    /// <summary>Finds a phrase inside long texts. Characters are folded one for one, so a place in the folded text is the same place in the original.</summary>
    public static class DeepText
    {
        public const int Longest = 60000;
        private static readonly char[] plain = new char[0x2000], lower = new char[0x2000];

        static DeepText()
        {
            for (var i = 0; i < plain.Length; i++)
            {
                var c = (char)i;
                lower[i] = char.ToLowerInvariant(c);
                var bare = c.ToString().Normalize(NormalizationForm.FormD).Where(x => CharUnicodeInfo.GetUnicodeCategory(x) != UnicodeCategory.NonSpacingMark).ToArray();
                plain[i] = bare.Length != 1 ? c : char.ToLowerInvariant(bare[0]) is var x && x == 'đ' ? 'd' : x;
            }
        }

        private static string Map(string text, char[] table)
        {
            var result = text.ToCharArray();
            for (var i = 0; i < result.Length; i++) if (result[i] < table.Length) result[i] = table[result[i]];
            return new string(result);
        }

        internal static string Compose(string text)
        {
            // a lone half of an emoji can't be normalized
            try { return text.Normalize(NormalizationForm.FormC); } catch (ArgumentException) { return text; }
        }

        public static string Fold(string text) => Map(Compose(text), plain);

        /// <summary>The first lines of a file, when they are plain text.</summary>
        public static string? Glance(byte[] data, int count)
        {
            if (Array.IndexOf(data, (byte)0, 0, count) >= 0 || Encoding.ASCII.GetString(data, 0, Math.Min(4, count)) == "%PDF") return null;
            var start = count > 2 && data[0] == 0xEF && data[1] == 0xBB && data[2] == 0xBF ? 3 : 0;
            // the last character may be cut in half
            for (var cut = 0; cut <= 3 && count - cut > start; cut++)
            {
                try
                {
                    var lines = new UTF8Encoding(false, true).GetString(data, start, count - cut - start).Replace("\r\n", "\n").Trim('\n').Split('\n').Take(40);
                    var shown = string.Join("\n", lines.Select(l => (l.Length > 200 ? l.Substring(0, 200) : l).Replace("\t", "    ")));
                    return shown.Any(c => !char.IsWhiteSpace(c)) ? shown : null;
                }
                catch (DecoderFallbackException) { }
            }
            return null;
        }

        public static string Squeeze(string text)
        {
            var result = new StringBuilder();
            foreach (var c in Compose(text.Length > Longest * 2 ? text.Substring(0, Longest * 2) : text))
            {
                if (result.Length >= Longest) break;
                if (!char.IsWhiteSpace(c) && c != '\0') result.Append(c);
                else if (result.Length > 0 && result[result.Length - 1] != ' ') result.Append(' ');
            }
            return result.ToString().TrimEnd();
        }

        /// <summary>Matches start at the start of a word. Accents count once the query has some, unless `isLoose`: what was read on a picture has none to trust.</summary>
        public static Snippet? Find(string phrase, string text, bool isLoose = false)
        {
            phrase = Compose(phrase);
            string folded = Map(phrase, plain), exact = Map(phrase, lower);
            var isExact = !isLoose && folded != exact;
            string wanted = isExact ? exact : folded, all = Map(text, isExact ? lower : plain);
            if (wanted.Length == 0) return null;
            for (var at = all.IndexOf(wanted, StringComparison.Ordinal); at >= 0; at = all.IndexOf(wanted, at + 1, StringComparison.Ordinal))
                if (at == 0 || !char.IsLetterOrDigit(all[at - 1])) return Around(text, at, wanted.Length);
            return null;
        }

        private static Snippet Around(string text, int at, int length)
        {
            var from = 0;
            if (at > 24) { var space = text.IndexOf(' ', at - 25, 24); from = space < 0 ? at : space + 1; }
            int end = at + length, to = Math.Min(text.Length, end + 140);
            return new Snippet((from > 0 ? "…" : "") + text.Substring(from, at - from), text.Substring(at, length), text.Substring(end, to - end));
        }

        /// <summary>The text of a Word, Excel or PowerPoint part.</summary>
        public static string OfXml(string xml)
        {
            StringBuilder text = new StringBuilder(), tag = new StringBuilder();
            var isTag = false;
            foreach (var c in xml)
            {
                if (c == '<') { isTag = true; tag.Clear(); continue; }
                if (!isTag) { text.Append(c); continue; }
                if (c != '>') { tag.Append(c); continue; }
                isTag = false;
                switch (tag.ToString()) { case "/w:p": case "/a:p": case "/si": case "/w:tc": case "w:tab/": case "w:br/": case "a:br/": text.Append(' '); break; }
            }
            return text.Replace("&lt;", "<").Replace("&gt;", ">").Replace("&quot;", "\"").Replace("&apos;", "'").Replace("&amp;", "&").ToString();
        }
    }
}
