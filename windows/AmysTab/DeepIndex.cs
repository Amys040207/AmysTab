using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Text;
using System.Threading;
using AmysTab.Core;

namespace AmysTab
{
    /// <summary>The texts found inside files, kept on this computer so a search doesn't have to open them again.</summary>
    internal static class DeepIndex
    {
        private sealed class Record { public string Path = ""; public long Modified, Offset; public int Folded, Plain; }

        private const int MostFiles = 20000, MostFound = 40;
        private static readonly string folder = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "AmysTab", "search");
        private static readonly string texts = Path.Combine(folder, "texts"), list = Path.Combine(folder, "files"), busy = Path.Combine(folder, "reading");
        private static readonly object gate = new object();
        private static Dictionary<string, Record>? records;
        private static byte[] data = new byte[0];
        private static int updating;
        private static DateTime updatedAt = DateTime.MinValue;

        /// <summary>Uninstalling takes the texts along.</summary>
        public static void Delete() { if (Directory.Exists(folder)) Directory.Delete(folder, true); }

        // MARK: searching

        public static List<FoundItem> Find(string query, FoundKind? kind, HashSet<string> except)
        {
            var phrase = DeepText.Squeeze(query);
            var wanted = Encoding.UTF8.GetBytes(DeepText.Fold(phrase));
            var found = new List<FoundItem>();
            if (phrase.Length < 2) return found;
            lock (gate)
            {
                Load();
                ReadTexts();
                foreach (var record in records!.Values.Where(r => r.Folded > 0 && r.Offset + r.Folded + r.Plain <= data.Length && !except.Contains(r.Path) && Contains(r, wanted)).OrderByDescending(r => r.Modified))
                {
                    var name = Path.GetFileName(record.Path);
                    var itsKind = FileQuery.KindOf(name, false);
                    if (kind != null && itsKind != kind) continue;
                    var snippet = DeepText.Find(phrase, Encoding.UTF8.GetString(data, (int)record.Offset + record.Folded, record.Plain), itsKind == FoundKind.Image);
                    var file = new FileInfo(record.Path);
                    if (snippet == null || !file.Exists) continue;
                    found.Add(new FoundItem { Path = record.Path, Name = name, Kind = itsKind, Modified = file.LastWriteTimeUtc, Size = file.Length, Snippet = snippet });
                    if (found.Count == MostFound) break;
                }
            }
            return found;
        }

        /// <summary>The texts leave the memory when the switcher closes.</summary>
        public static void Release() { ThreadPool.QueueUserWorkItem(_ => { lock (gate) data = new byte[0]; }); }

        private static bool Contains(Record record, byte[] wanted)
        {
            int at = (int)record.Offset, end = at + record.Folded - wanted.Length;
            while (at <= end)
            {
                at = Array.IndexOf(data, wanted[0], at, end - at + 1);
                if (at < 0) return false;
                var i = 1;
                while (i < wanted.Length && data[at + i] == wanted[i]) i++;
                if (i == wanted.Length) return true;
                at++;
            }
            return false;
        }

        private static void ReadTexts()
        {
            if (!File.Exists(texts) || new FileInfo(texts).Length == data.Length) return;
            using (var file = new FileStream(texts, FileMode.Open, FileAccess.Read, FileShare.ReadWrite))
            {
                var all = new byte[Math.Min(file.Length, 1_000_000_000)];
                for (int read = 0, now; read < all.Length && (now = file.Read(all, read, all.Length - read)) > 0;) read += now;
                data = all;
            }
        }

        private static void Load()
        {
            if (records != null) return;
            records = new Dictionary<string, Record>(StringComparer.OrdinalIgnoreCase);
            if (!File.Exists(list)) return;
            foreach (var line in File.ReadAllLines(list))
            {
                var parts = line.Split(new[] { '\t' }, 5);
                if (parts.Length == 5 && long.TryParse(parts[0], out var modified) && long.TryParse(parts[1], out var offset) && int.TryParse(parts[2], out var folded) && int.TryParse(parts[3], out var plain))
                    records[parts[4]] = new Record { Path = parts[4], Modified = modified, Offset = offset, Folded = folded, Plain = plain };
            }
        }

        // MARK: reading

        /// <summary>Reads what is new or changed, documents first, then pictures.</summary>
        public static void Update(List<FileIndex.Entry> files, Func<bool> goesOn, Action<double?> progress)
        {
            if ((DateTime.UtcNow - updatedAt).TotalMinutes < 10 || Interlocked.Exchange(ref updating, 1) == 1) return;
            try
            {
                Directory.CreateDirectory(folder);
                // online only (OneDrive): reading it would download it
                var readable = files.Where(f => (f.Attributes & 0x441000) == 0 && f.Size > (f.Kind == FoundKind.Image ? 8000 : 0) && f.Size <= 60_000_000 && DeepReader.Reads(f.Name))
                    .OrderBy(f => f.Kind == FoundKind.Image).ThenByDescending(f => f.Modified).Take(MostFiles).ToList();
                List<FileIndex.Entry> todo;
                lock (gate)
                {
                    Load();
                    // a file that crashed its reader is not opened a second time
                    if (File.Exists(busy)) { var crashed = File.ReadAllText(busy); if (File.Exists(crashed)) Add(crashed, File.GetLastWriteTimeUtc(crashed).Ticks, ""); File.Delete(busy); }
                    Compact(new HashSet<string>(readable.Select(f => f.Path), StringComparer.OrdinalIgnoreCase));
                    todo = readable.Where(f => !records!.TryGetValue(f.Path, out var known) || known.Modified != f.Modified.Ticks).ToList();
                }
                for (var i = 0; i < todo.Count; i++)
                {
                    if (!goesOn() || Native.SavesBattery) return;
                    if (i % 25 == 0) progress((double)i / todo.Count);
                    File.WriteAllText(busy, todo[i].Path);
                    var text = DeepText.Squeeze(DeepReader.Read(todo[i].Path));
                    lock (gate) Add(todo[i].Path, todo[i].Modified.Ticks, text);
                }
                File.Delete(busy);
                updatedAt = DateTime.UtcNow;
            }
            catch (Exception e) when (e is IOException || e is UnauthorizedAccessException) { Program.Log(e); }
            finally { Interlocked.Exchange(ref updating, 0); progress(null); }
        }

        private static string Line(Record r) => string.Join("\t", r.Modified, r.Offset, r.Folded, r.Plain, r.Path) + "\n";

        private static void Add(string path, long modified, string text)
        {
            byte[] folded = Encoding.UTF8.GetBytes(DeepText.Fold(text)), plain = Encoding.UTF8.GetBytes(text);
            var record = new Record { Path = path, Modified = modified, Folded = folded.Length, Plain = plain.Length };
            using (var file = OpenToAppend()) { record.Offset = file.Position; file.Write(folded, 0, folded.Length); file.Write(plain, 0, plain.Length); }
            File.AppendAllText(list, Line(record));
            records![path] = record;
        }

        /// <summary>A virus scanner may hold the file for a moment.</summary>
        private static FileStream OpenToAppend()
        {
            for (var tries = 0; ; tries++)
            {
                try { return new FileStream(texts, FileMode.Append, FileAccess.Write, FileShare.Read); }
                catch (IOException) when (tries < 20) { Thread.Sleep(100); }
            }
        }

        /// <summary>Starts over once most of it is about files that are gone.</summary>
        private static void Compact(HashSet<string> files)
        {
            var kept = records!.Values.Where(r => files.Contains(r.Path)).OrderBy(r => r.Offset).ToList();
            var size = File.Exists(texts) ? new FileInfo(texts).Length : 0;
            if (size < 20_000_000 || kept.Sum(r => (long)r.Folded + r.Plain) > size / 2) return;
            ReadTexts();
            records = new Dictionary<string, Record>(StringComparer.OrdinalIgnoreCase);
            using (var output = new FileStream(texts + ".new", FileMode.Create))
                foreach (var record in kept.Where(r => r.Offset + r.Folded + r.Plain <= data.Length))
                {
                    var moved = new Record { Path = record.Path, Modified = record.Modified, Offset = output.Position, Folded = record.Folded, Plain = record.Plain };
                    output.Write(data, (int)record.Offset, record.Folded + record.Plain);
                    records[record.Path] = moved;
                }
            File.Delete(list);
            File.Delete(texts);
            File.Move(texts + ".new", texts);
            File.WriteAllText(list, string.Concat(records.Values.Select(Line)));
            data = new byte[0];
        }
    }
}
