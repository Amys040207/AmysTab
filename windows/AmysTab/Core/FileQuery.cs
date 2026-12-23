using System;
using System.Collections.Generic;
using System.Linq;

namespace AmysTab.Core
{
    public enum FoundKind { App, Document, Image, Video, Folder, Other }

    public sealed class FoundItem
    {
        public string Path = "", Name = "";
        public FoundKind Kind;
        public DateTime? Modified;
        public long Size;
        /// <summary>On the drive of Windows, outside the user's own folder: mostly parts of programs.</summary>
        public bool IsFar;
        /// <summary>The words around the match, when it is inside the file.</summary>
        public Snippet? Snippet;
        /// <summary>Not a file at all, but something the search box did by itself.</summary>
        public QuickAnswer? Answer;
    }

    /// <summary>Which files match, and in which order. The same rules as on the Mac, see FileSearchSpecs.md.</summary>
    public static class FileQuery
    {
        public const int Limit = 80, BestNames = 4;
        private static readonly HashSet<string> noisy = new HashSet<string>(StringComparer.OrdinalIgnoreCase) { "node_modules", "__pycache__", "site-packages", "venv", "Windows", "Windows.old", "Program Files", "Program Files (x86)", "ProgramData", "PerfLogs", "Recovery", "AppData" };
        private static readonly Dictionary<string, FoundKind> kinds = new Dictionary<string, FoundKind>(StringComparer.OrdinalIgnoreCase);

        static FileQuery()
        {
            void Are(FoundKind kind, string types) { foreach (var type in types.Split(' ')) kinds["." + type] = kind; }
            Are(FoundKind.App, "exe lnk url appref-ms");
            Are(FoundKind.Image, "png jpg jpeg gif bmp webp heic tif tiff svg ico psd raw");
            Are(FoundKind.Video, "mp4 mov mkv avi wmv webm m4v flv");
            Are(FoundKind.Document, "pdf doc docx xls xlsx ppt pptx txt md csv rtf odt ods odp html htm");
        }

        public static FoundKind KindOf(string name, bool isFolder)
        {
            if (isFolder) return FoundKind.Folder;
            var dot = name.LastIndexOf('.');
            return dot >= 0 && kinds.TryGetValue(name.Substring(dot), out var kind) ? kind : FoundKind.Other;
        }

        public static bool IsNoisyFolder(string name) => name.Length == 0 || name[0] == '.' || name[0] == '$' || noisy.Contains(name);
        public static string[] Words(string query) => DeepText.Fold(query).Split(new[] { ' ' }, StringSplitOptions.RemoveEmptyEntries);
        public static bool Matches(string folded, string[] words) => words.Length > 0 && words.All(w => folded.IndexOf(w, StringComparison.Ordinal) >= 0);

        /// <summary>Whether each word starts a word of the name, "lab" in "FaceLab.cs" included. From four letters on it may also be
        /// inside one, but never inside a code like "0c9c619aa2eb5ae1686", where anything is found by accident.</summary>
        public static bool IsMeant(string name, string[] words)
        {
            var letters = DeepText.Compose(name);
            var folded = DeepText.Fold(name);
            bool[] starts = Enumerable.Repeat(true, letters.Length).ToArray(), isCode = new bool[letters.Length];
            for (var first = 0; first < letters.Length;)
            {
                if (!char.IsLetterOrDigit(letters[first])) { first++; continue; }
                var end = first + 1;
                while (end < letters.Length && char.IsLetterOrDigit(letters[end])) end++;
                var changes = Enumerable.Range(first + 1, end - first - 1).Count(i => char.IsDigit(letters[i]) != char.IsDigit(letters[i - 1]));
                for (var i = first; i < end; i++)
                {
                    isCode[i] = changes >= 4;
                    if (i == first) continue;
                    starts[i] = changes < 4 && (char.IsDigit(letters[i]) != char.IsDigit(letters[i - 1])
                        || char.IsUpper(letters[i]) && (char.IsLower(letters[i - 1]) || char.IsUpper(letters[i - 1]) && i + 1 < end && char.IsLower(letters[i + 1])));
                }
                first = end;
            }
            return words.All(word =>
            {
                for (var at = folded.IndexOf(word, StringComparison.Ordinal); at >= 0; at = folded.IndexOf(word, at + 1, StringComparison.Ordinal))
                    if (starts[at] || word.Length >= 4 && !isCode[at]) return true;
                return false;
            });
        }

        public static List<FoundItem> Rank(IEnumerable<FoundItem> found, string query, DateTime now)
        {
            var words = Words(query);
            return found.Select(item => (item, score: Score(item, words, now))).OrderByDescending(f => f.score).ThenByDescending(f => f.item.Modified ?? DateTime.MinValue).Take(Limit).Select(f => f.item).ToList();
        }

        private static int Score(FoundItem item, string[] words, DateTime now)
        {
            string name = DeepText.Fold(item.Name), query = string.Join(" ", words);
            var dot = name.LastIndexOf('.');
            var score = 10;
            if (name == query || dot > 0 && name.Substring(0, dot) == query) score = 40;
            else if (name.StartsWith(query, StringComparison.Ordinal)) score = 30;
            else if (words.All(w => StartsAWord(name, w))) score = 20;
            if (item.Kind == FoundKind.App) return score + 15;
            var days = item.Modified is DateTime date ? (now - date).TotalDays : double.MaxValue;
            return score + (days < 7 ? 8 : days < 30 ? 4 : 0) - (item.IsFar ? 15 : 0);
        }

        private static bool StartsAWord(string name, string word)
        {
            for (var at = name.IndexOf(word, StringComparison.Ordinal); at >= 0; at = name.IndexOf(word, at + 1, StringComparison.Ordinal))
                if (at == 0 || !char.IsLetterOrDigit(name[at - 1])) return true;
            return false;
        }

        /// <summary>Deep search: the best names, then the texts, then the other names.</summary>
        public static List<FoundItem> Merge(List<FoundItem> named, List<FoundItem> inside) => named.Take(BestNames).Concat(inside).Concat(named.Skip(BestNames)).ToList();

        /// <summary>What was typed in full comes first. A command that may only look like it comes after the best names.</summary>
        public static List<FoundItem> Merge(List<FoundItem> files, List<QuickAnswer> first, List<QuickAnswer> later)
        {
            IEnumerable<FoundItem> Items(List<QuickAnswer> answers) => answers.Select(a => new FoundItem { Name = a.Title, Kind = FoundKind.Other, Answer = a });
            return Items(first).Concat(files.Take(BestNames)).Concat(Items(later)).Concat(files.Skip(BestNames)).ToList();
        }

        public static string ShortFolder(string path, string home)
        {
            var at = path.LastIndexOf('\\');
            var folder = at > 0 ? path.Substring(0, at) : path;
            if (string.Equals(folder, home, StringComparison.OrdinalIgnoreCase)) return "~";
            return folder.StartsWith(home + "\\", StringComparison.OrdinalIgnoreCase) ? "~" + folder.Substring(home.Length) : folder;
        }
    }

    /// <summary>Which of the two groups owns the selection, and where the arrows lead.</summary>
    public sealed class SearchGroups
    {
        public bool FilesFirst, HasWindows;
        public int FileCount;
        public bool IsInFiles { get; private set; }
        public int Selected { get; private set; }
        private bool userChose;

        public void QueryChanged() { userChose = false; Selected = 0; Settle(); }

        /// <summary>The first group owns the selection, unless it is empty or the user already moved.</summary>
        public void Settle()
        {
            Selected = Math.Max(0, Math.Min(Selected, FileCount - 1));
            if (FileCount == 0) IsInFiles = false;
            else if (!HasWindows) IsInFiles = true;
            else if (!userChose) IsInFiles = FilesFirst;
        }

        public void Choose(int? file) { userChose = true; IsInFiles = file != null; if (file is int index) Selected = index; }

        /// <summary>False when the key is for the windows. `leavesWindows`: no row of tiles that way.</summary>
        public bool Move(bool down, bool leavesWindows, int pageEnd)
        {
            if (!IsInFiles)
            {
                if (FileCount == 0 || HasWindows && !leavesWindows || down == FilesFirst) return false;
                Choose(down ? 0 : Math.Min(pageEnd, FileCount - 1));
                return true;
            }
            var next = Selected + (down ? 1 : -1);
            if (next >= 0 && next < FileCount) Choose(next);
            else if (HasWindows && down == FilesFirst) Choose(null);
            return true;
        }
    }
}
