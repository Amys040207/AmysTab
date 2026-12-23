using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using Microsoft.Win32;
using AmysTab.Core;

namespace AmysTab
{
    internal enum TileStyle { Thumbnails, Icons, Titles }
    internal enum TileSize { Small, Medium, Large, Auto }
    internal enum Appearance { Light, Dark, System }
    internal enum Colors { Standard, Puppy, Pastel, Midnight, Flowing }

    internal sealed class Settings
    {
        private static readonly string file = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "AmysTab", "settings.txt");
        private const string RunKey = @"Software\Microsoft\Windows\CurrentVersion\Run";
        public readonly Shortcuts Shortcuts = new Shortcuts();
        public TileStyle Style = TileStyle.Thumbnails;
        public TileSize Size = TileSize.Auto;
        public Appearance Appearance = Appearance.System;
        public Colors Colors = Colors.Flowing;
        public AfterRelease AfterRelease = AfterRelease.Focus;
        public bool Puppies = true, Preview = true, Groups = true, ChecksUpdates = true, SearchFilesFirst, SearchDeep;
        public string HiddenApps = "";
        public bool IsFirstRun { get; private set; }
        public event System.Action? Changed;

        public string[] HiddenAppList => HiddenApps.Split(new[] { ',', ';', '\n' }).Select(a => a.Trim()).Where(a => a.Length > 0).ToArray();

        public static Settings Load()
        {
            var settings = new Settings { IsFirstRun = !File.Exists(file) };
            if (settings.IsFirstRun) return settings;
            var values = new Dictionary<string, string>();
            foreach (var line in File.ReadAllLines(file))
            {
                var at = line.IndexOf('=');
                if (at > 0) values[line.Substring(0, at)] = line.Substring(at + 1);
            }
            T Read<T>(string name, T fallback) where T : struct => values.TryGetValue(name, out var text) && Enum.TryParse<T>(text, out var value) && Enum.IsDefined(typeof(T), value) ? value : fallback;
            bool Flag(string name, bool fallback) => values.TryGetValue(name, out var text) ? text == "1" : fallback;
            settings.Style = Read("style", settings.Style);
            settings.Size = Read("size", settings.Size);
            settings.Appearance = Read("appearance", settings.Appearance);
            settings.Colors = Read("colors", settings.Colors);
            settings.AfterRelease = Read("afterRelease", settings.AfterRelease);
            settings.Puppies = Flag("puppies", true);
            settings.Preview = Flag("preview", true);
            settings.Groups = Flag("groups", true);
            settings.ChecksUpdates = Flag("checksUpdates", true);
            settings.SearchFilesFirst = Flag("searchFilesFirst", false);
            settings.SearchDeep = Flag("searchDeep", false);
            if (values.TryGetValue("hiddenApps", out var hidden)) settings.HiddenApps = hidden;
            foreach (KeyAction action in Enum.GetValues(typeof(KeyAction)))
                if (values.TryGetValue("key." + action, out var text) && Hotkey.Load(text) is Hotkey hotkey) settings.Shortcuts[action] = hotkey;
            if (!values.ContainsKey("keys")) settings.Shortcuts.LeaveOldDefaults();
            return settings;
        }

        public void Save()
        {
            string Flag(bool on) => on ? "1" : "0";
            var lines = new List<string>
            {
                "style=" + Style, "size=" + Size, "appearance=" + Appearance, "colors=" + Colors, "afterRelease=" + AfterRelease,
                "puppies=" + Flag(Puppies), "preview=" + Flag(Preview), "groups=" + Flag(Groups), "checksUpdates=" + Flag(ChecksUpdates), "searchFilesFirst=" + Flag(SearchFilesFirst), "searchDeep=" + Flag(SearchDeep), "hiddenApps=" + string.Join(", ", HiddenAppList), "keys=2"
            };
            foreach (KeyAction action in Enum.GetValues(typeof(KeyAction))) lines.Add($"key.{action}={Shortcuts[action].Save()}");
            Directory.CreateDirectory(Path.GetDirectoryName(file)!);
            File.WriteAllLines(file, lines);
            Changed?.Invoke();
        }

        public static void Delete()
        {
            File.Delete(file);
            var folder = Path.GetDirectoryName(file)!;
            if (Directory.Exists(folder) && !Directory.EnumerateFileSystemEntries(folder).Any()) Directory.Delete(folder);
        }

        public static bool StartsWithWindows
        {
            get { using (var key = Registry.CurrentUser.OpenSubKey(RunKey)) return key?.GetValue("AmysTab") != null; }
            set => SetStartsWithWindows(value, System.Reflection.Assembly.GetExecutingAssembly().Location);
        }

        public static void SetStartsWithWindows(bool on, string exe)
        {
            using (var key = Registry.CurrentUser.CreateSubKey(RunKey))
            {
                if (on) key.SetValue("AmysTab", $"\"{exe}\" --hidden");
                else key.DeleteValue("AmysTab", false);
            }
        }
    }
}
