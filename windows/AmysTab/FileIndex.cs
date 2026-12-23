using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Reflection;
using System.Runtime.InteropServices;
using System.Threading;
using System.Windows.Threading;
using AmysTab.Core;

namespace AmysTab
{
    /// <summary>The names of the apps, folders and files on this computer, kept in memory. Everything here happens on its own threads.</summary>
    internal static class FileIndex
    {
        internal sealed class Entry
        {
            public string Folder = "", Name = "", Folded = "";
            public FoundKind Kind;
            public DateTime Modified;
            public long Size;
            public int Attributes;
            public bool IsFar;
            /// <summary>For apps, whose name says nothing about where they are.</summary>
            public string AppId = "";
            public string Path => AppId.Length > 0 ? Apps + AppId : System.IO.Path.Combine(Folder, Name);
        }

        public const string Apps = "shell:AppsFolder\\";
        private const int MostEntries = 200000, MostMatches = 2000;
        private static readonly string home = Environment.GetFolderPath(Environment.SpecialFolder.UserProfile);
        /// <summary>The user's own folder is read again before each search, the other drives now and then.</summary>
        private static volatile List<Entry>? own;
        private static volatile List<Entry> others = new List<Entry>(), apps = new List<Entry>();
        private static DateTime ownAt = DateTime.MinValue, othersAt = DateTime.MinValue;
        private static int question, readingOwn, readingOthers;

        /// <summary>Only the latest question gets an answer, on the thread that asked.</summary>
        public static void Ask(string query, FoundKind? kind, bool isDeep, Action<List<FoundItem>> answer)
        {
            var id = Interlocked.Increment(ref question);
            var dispatcher = Dispatcher.CurrentDispatcher;
            ThreadPool.QueueUserWorkItem(_ =>
            {
                Thread.Sleep(70);
                if (id != question) return;
                try
                {
                    var found = Find(query, kind, isDeep);
                    dispatcher.BeginInvoke(new System.Action(() => { if (id == question) answer(found); }));
                }
                catch (Exception e) { Program.Log(e); }
            });
        }

        public static string? AppName(string asked) => QuickAnswers.Best(asked, apps.Select(a => a.Name));
        public static string? PathOfApp(string name) => apps.FirstOrDefault(a => a.Name == name)?.Path;
        public static void Cancel() => Interlocked.Increment(ref question);
        public static void Expire() => ownAt = DateTime.MinValue;

        /// <summary>Looks for new files and, for the deep search, reads those whose text isn't known yet.</summary>
        public static void Prepare(Func<bool> isDeep, Action<double?> progress)
        {
            if ((DateTime.UtcNow - ownAt).TotalSeconds < 3 || Interlocked.Exchange(ref readingOwn, 1) == 1) return;
            var thread = new Thread(() =>
            {
                try
                {
                    var found = new List<Entry>();
                    ReadApps(found);
                    apps = found.ToList();
                    Walk(home, found);
                    own = found;
                    ownAt = DateTime.UtcNow;
                    Interlocked.Exchange(ref readingOwn, 0);
                    progress(null);
                    ReadOthers();
                    if (isDeep()) DeepIndex.Update(own.Concat(others).ToList(), isDeep, progress);
                }
                catch (Exception e) { Program.Log(e); Interlocked.Exchange(ref readingOwn, 0); }
            }) { IsBackground = true, Priority = ThreadPriority.BelowNormal };
            thread.SetApartmentState(ApartmentState.STA);
            thread.Start();
        }

        private static void ReadOthers()
        {
            if ((DateTime.UtcNow - othersAt).TotalMinutes < 10 || Interlocked.Exchange(ref readingOthers, 1) == 1) return;
            try
            {
                var found = new List<Entry>();
                var system = Path.GetPathRoot(Environment.SystemDirectory);
                foreach (var drive in DriveInfo.GetDrives().Where(d => d.DriveType == DriveType.Fixed && d.IsReady)) Walk(drive.Name, found, string.Equals(drive.Name, system, StringComparison.OrdinalIgnoreCase));
                others = found;
                othersAt = DateTime.UtcNow;
            }
            finally { Interlocked.Exchange(ref readingOthers, 0); }
        }

        private static List<FoundItem> Find(string query, FoundKind? kind, bool isDeep)
        {
            for (var i = 0; own == null && i < 200; i++) Thread.Sleep(50);
            var words = FileQuery.Words(query);
            var matches = (own ?? new List<Entry>()).Concat(others).Where(e => (kind == null || e.Kind == kind) && FileQuery.Matches(e.Folded, words) && FileQuery.IsMeant(e.Name, words)).Take(MostMatches).Select(Item);
            var named = FileQuery.Rank(matches, query, DateTime.UtcNow);
            return isDeep ? FileQuery.Merge(named, DeepIndex.Find(query, kind, new HashSet<string>(named.Select(n => n.Path)))) : named;
        }

        private static FoundItem Item(Entry e) => new FoundItem { Path = e.Path, Name = e.Name, Kind = e.Kind, Size = e.Size, IsFar = e.IsFar, Modified = e.Modified == default ? (DateTime?)null : e.Modified };

        /// <summary>Everything in the Start menu, apps from the Store included.</summary>
        private static void ReadApps(List<Entry> found)
        {
            try
            {
                object Get(object of, string name, BindingFlags how, params object[] with) => of.GetType().InvokeMember(name, how, null, of, with)!;
                var shell = Activator.CreateInstance(Type.GetTypeFromProgID("Shell.Application")!)!;
                var items = Get(Get(shell, "NameSpace", BindingFlags.InvokeMethod, Apps.TrimEnd('\\')), "Items", BindingFlags.InvokeMethod);
                var count = (int)Get(items, "Count", BindingFlags.GetProperty);
                for (var i = 0; i < count; i++)
                {
                    var item = Get(items, "Item", BindingFlags.InvokeMethod, i);
                    string name = (string)Get(item, "Name", BindingFlags.GetProperty), id = (string)Get(item, "Path", BindingFlags.GetProperty);
                    if (id.StartsWith("http", StringComparison.OrdinalIgnoreCase)) continue;
                    found.Add(new Entry { Folder = Apps, Name = name, AppId = id, Folded = DeepText.Fold(name), Kind = FoundKind.App });
                }
            }
            catch (Exception e) when (e is COMException || e is TargetInvocationException || e is InvalidCastException || e is NullReferenceException) { Program.Log(e); }
        }

        private static void Walk(string root, List<Entry> found, bool skipsUsers = false)
        {
            var folders = new Stack<string>();
            folders.Push(root);
            while (folders.Count > 0 && found.Count < MostEntries)
            {
                var folder = folders.Pop();
                var search = Native.FindFirstFileEx(@"\\?\" + Path.Combine(folder, "*"), 1, out var file, 0, IntPtr.Zero, 2);
                if (search == new IntPtr(-1)) continue;
                do
                {
                    var isFolder = (file.Attributes & 0x10) != 0;
                    // hidden or system; a link to another folder (OneDrive's are neither)
                    if ((file.Attributes & 6) != 0 || file.Name == "." || file.Name == ".." || isFolder && (file.Attributes & 0x400) != 0 && (file.Tag == 0xA0000003 || file.Tag == 0xA000000C)) continue;
                    if (isFolder ? FileQuery.IsNoisyFolder(file.Name) || skipsUsers && folder == root && file.Name.Equals("Users", StringComparison.OrdinalIgnoreCase) : file.Name[0] == '.') continue;
                    var modified = ((long)file.WrittenHigh << 32) | file.WrittenLow;
                    found.Add(new Entry { Folder = folder, Name = file.Name, Folded = DeepText.Fold(file.Name), Kind = FileQuery.KindOf(file.Name, isFolder), Size = ((long)file.SizeHigh << 32) | file.SizeLow, Modified = modified > 0 ? DateTime.FromFileTimeUtc(modified) : default, Attributes = file.Attributes, IsFar = skipsUsers });
                    if (isFolder) folders.Push(Path.Combine(folder, file.Name));
                } while (Native.FindNextFile(search, out file));
                Native.FindClose(search);
            }
        }
    }
}
