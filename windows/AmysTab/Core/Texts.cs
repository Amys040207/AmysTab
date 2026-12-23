using System;
using System.Collections.Generic;
using System.Globalization;
using System.Linq;
using System.Text;

namespace AmysTab.Core
{
    public static class Texts
    {
        /// <summary>Every typed word must appear, whatever the case and the accents ("tin nhan" finds "Tin nhắn").</summary>
        public static bool Matches(string query, string text)
        {
            var plain = Plain(text);
            return Plain(query).Split(new[] { ' ' }, StringSplitOptions.RemoveEmptyEntries).All(plain.Contains);
        }

        private static string Plain(string text)
        {
            var result = new StringBuilder(text.Length);
            foreach (var c in text.Normalize(NormalizationForm.FormD))
                if (CharUnicodeInfo.GetUnicodeCategory(c) != UnicodeCategory.NonSpacingMark) result.Append(c == 'đ' || c == 'Đ' ? 'd' : char.ToLowerInvariant(c));
            return result.ToString();
        }

        /// <summary>"Chrome + Word", with each app named once.</summary>
        public static string GroupTitle(IEnumerable<string> apps)
        {
            var names = apps.ToList();
            var distinct = names.Distinct().ToList();
            return distinct.Count == 1 ? $"{distinct[0]} × {names.Count}" : string.Join(" + ", distinct);
        }
    }
}
