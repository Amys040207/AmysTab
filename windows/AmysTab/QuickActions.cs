using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Net;
using System.Threading.Tasks;
using System.Windows;
using AmysTab.Core;
using Windows.Devices.Radios;

namespace AmysTab
{
    /// <summary>Does what a quick answer offers, and keeps the exchange rates. See FileSearchSpecs.md.</summary>
    internal static class QuickActions
    {
        private static readonly List<QuickAnswer> none = new List<QuickAnswer>();

        /// <summary>What goes before the files, and what goes after the best of them.</summary>
        public static (List<QuickAnswer> first, List<QuickAnswer> later) Find(string query)
        {
            var answers = QuickAnswers.Shared;
            if (answers.ExchangeOf(query) is Exchange exchange) return (Money(exchange) is QuickAnswer money ? new List<QuickAnswer> { money } : none, none);
            if ((answers.Conversion(query) ?? answers.Sum(query)) is QuickAnswer sum) return (new List<QuickAnswer> { sum }, none);
            var (isSure, commands) = answers.Command(query);
            return isSure ? (commands, none) : (none, commands);
        }

        public static async void Perform(QuickAnswer answer)
        {
            var isDone = false;
            try
            {
                if (answer.Command.Length == 0) { Clipboard.SetDataObject(answer.Copy, true); return; }
                // letting go of Enter would wake the screen again
                if (answer.Command == "screenOff" || answer.Command == "sleep" || answer.Command == "lock") await Task.Delay(600);
                isDone = await Run(answer.Command, answer.Values);
            }
            catch (Exception e) { Program.Log(e); }
            if (!isDone) PetNote.Show(QuickAnswers.Shared.Text("failed"), Mood.Sad);
        }

        private const double Step = 0.1;

        private static async Task<bool> Run(string id, string[] values)
        {
            var value = values.FirstOrDefault() ?? "";
            double.TryParse(value, NumberStyles.Float, CultureInfo.InvariantCulture, out var number);
            switch (id)
            {
                case "wifiOn": case "wifiOff": return await QuickSystem.SetRadio(RadioKind.WiFi, id == "wifiOn");
                case "bluetoothOn": case "bluetoothOff": return await QuickSystem.SetRadio(RadioKind.Bluetooth, id == "bluetoothOn");
                case "mute": case "unmute": return QuickSystem.SetMuted(id == "mute");
                case "dark": case "light": return QuickSystem.SetDark(id == "dark");
                case "lock": return QuickSystem.Lock();
                case "sleep": return System.Windows.Forms.Application.SetSuspendState(System.Windows.Forms.PowerState.Suspend, false, false);
                case "screenOff": return QuickSystem.ScreenOff();
                case "volume": return QuickSystem.SetVolume(number / 100);
                case "volumeUp": case "volumeDown": return QuickSystem.SetVolume(id == "volumeUp" ? Step : -Step, true);
                case "brightness": return QuickSystem.SetBrightness(number / 100);
                case "brightnessUp": case "brightnessDown": return QuickSystem.SetBrightness(id == "brightnessUp" ? Step : -Step, true);
                case "play": return QuickSystem.Press(0xB3);
                case "next": return QuickSystem.Press(0xB0);
                case "previous": return QuickSystem.Press(0xB1);
                case "showDesktop": return QuickSystem.ShowDesktop();
                case "screenshot": return Start("ms-screenclip:");
                case "awake": case "awakeAlways": return Say("awake", QuickSystem.StayAwake(id == "awake" ? number : (double?)null));
                case "awakeOff": QuickSystem.SleepAsUsual(); return Say("done", true);
                case "remind": QuickReminders.Add(values.Last(), number); return Say("soon", true);
                case "timersOff": QuickReminders.CancelAll(); return Say("cancelled", true);
                case "openApp": return FileIndex.PathOfApp(value) is string app && Start("explorer.exe", app);
                case "quitApp":
                    var windows = WindowList.Read(new string[0]).Where(w => w.App == value).ToList();
                    windows.ForEach(WindowList.Close);
                    return windows.Count > 0;
                case "url": case "openSite": case "openSiteMaybe": return Start(value);
                case "settings": return Start("ms-settings:" + value);
                case "settingsAll": return Start("ms-settings:");
                case "openDownloads": return Start(Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.UserProfile), "Downloads"));
                case "openDesktop": return Start(Environment.GetFolderPath(Environment.SpecialFolder.DesktopDirectory));
                case "openDocuments": return Start(Environment.GetFolderPath(Environment.SpecialFolder.MyDocuments));
                case "openPictures": return Start(Environment.GetFolderPath(Environment.SpecialFolder.MyPictures));
                case "openTrash": return Start("explorer.exe", "shell:RecycleBinFolder");
                case "emptyTrash": return QuickSystem.EmptyTrash();
                // without /f, so apps with unsaved work still get to ask about it
                case "restart": return Start("shutdown.exe", "/r /t 0");
                case "shutdown": return Start("shutdown.exe", "/s /t 0");
                case "logout": return Start("shutdown.exe", "/l");
                default: return false;
            }
        }

        private static bool Say(string text, bool isDone) { if (isDone) PetNote.Show(QuickAnswers.Shared.Text(text), Mood.Love); return isDone; }

        private static bool Start(string what, string with = "")
        {
            Process.Start(new ProcessStartInfo(what, with) { UseShellExecute = true, WindowStyle = what == "shutdown.exe" ? ProcessWindowStyle.Hidden : ProcessWindowStyle.Normal })?.Dispose();
            return true;
        }

        // MARK: exchange rates

        private static readonly string file = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "AmysTab", "rates.json");
        private static ExchangeRates? table;
        private static DateTime askedAt;
        private static bool isRead;
        /// <summary>New rates came, on the thread that asked.</summary>
        public static event System.Action? Changed;

        private static QuickAnswer? Money(Exchange exchange)
        {
            if (!isRead) { isRead = true; try { if (File.Exists(file)) table = ExchangeRates.Parse(File.ReadAllText(file)); } catch (IOException) { } }
            // new ones come once a day
            var isOld = table == null || DateTime.UtcNow - table.Date > TimeSpan.FromDays(1);
            if (isOld && DateTime.UtcNow - askedAt > (table == null ? TimeSpan.FromMinutes(1) : TimeSpan.FromHours(1))) Refresh();
            return table == null ? null : QuickAnswers.Shared.Answer(exchange, table, table.Date.ToLocalTime().ToString("HH:mm dd/MM/yyyy"));
        }

        /// <summary>The whole table comes at once, so nobody learns what was typed.</summary>
        private static async void Refresh()
        {
            askedAt = DateTime.UtcNow;
            try
            {
                ServicePointManager.SecurityProtocol |= SecurityProtocolType.Tls12;
                using (var client = new WebClient())
                {
                    var json = await client.DownloadStringTaskAsync("https://open.er-api.com/v6/latest/USD");
                    if (!(ExchangeRates.Parse(json) is ExchangeRates fresh)) return;
                    table = fresh;
                    Changed?.Invoke();
                    Directory.CreateDirectory(Path.GetDirectoryName(file)!);
                    File.WriteAllText(file, json);
                }
            }
            catch (Exception e) when (e is WebException || e is IOException || e is UnauthorizedAccessException) { }
        }
    }
}
