using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Windows.Threading;
using AmysTab.Core;
using Microsoft.Win32;

namespace AmysTab
{
    /// <summary>"Nhắc t uống nước sau 20 phút": kept when the app quits, told by the right pet.</summary>
    internal static class QuickReminders
    {
        private const double SnoozeMinutes = 5, MissedAfterMinutes = 2;
        private static readonly string file = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "AmysTab", "reminders.txt");
        private static readonly DispatcherTimer timer = new DispatcherTimer();
        private static List<(DateTime at, string text)> waiting = new List<(DateTime, string)>();

        public static void Start()
        {
            timer.Tick += (s, e) => Tell();
            try { if (File.Exists(file)) waiting = File.ReadAllLines(file).Select(l => l.Split(new[] { '\t' }, 2)).Where(p => p.Length == 2 && long.TryParse(p[0], out _)).Select(p => (new DateTime(long.Parse(p[0], CultureInfo.InvariantCulture), DateTimeKind.Utc), p[1])).ToList(); }
            catch (Exception e) when (e is IOException || e is ArgumentException) { Program.Log(e); }
            // the timer stands still while the computer sleeps
            SystemEvents.PowerModeChanged += (s, e) => { if (e.Mode == PowerModes.Resume) timer.Dispatcher.BeginInvoke(new System.Action(Schedule)); };
            SystemEvents.TimeChanged += (s, e) => timer.Dispatcher.BeginInvoke(new System.Action(Schedule));
            Schedule();
        }

        public static void Add(string text, double seconds) { waiting.Add((DateTime.UtcNow.AddSeconds(seconds), text)); Keep(); }
        public static void CancelAll() { waiting.Clear(); Keep(); }
        public static void Delete() => File.Delete(file);

        private static void Keep()
        {
            try { Directory.CreateDirectory(Path.GetDirectoryName(file)!); File.WriteAllLines(file, waiting.Select(w => w.at.Ticks.ToString(CultureInfo.InvariantCulture) + "\t" + w.text)); }
            catch (Exception e) when (e is IOException || e is UnauthorizedAccessException) { Program.Log(e); }
            Schedule();
        }

        private static void Schedule()
        {
            timer.Stop();
            if (waiting.Count == 0) return;
            timer.Interval = TimeSpan.FromMilliseconds(Math.Max(1, (waiting.Min(w => w.at) - DateTime.UtcNow).TotalMilliseconds));
            timer.Start();
        }

        private static void Tell()
        {
            var now = DateTime.UtcNow;
            var due = waiting.Where(w => w.at <= now).ToList();
            waiting.RemoveAll(w => w.at <= now);
            if (due.Count == 0) { Schedule(); return; }
            Keep();
            var texts = QuickAnswers.Shared;
            System.Media.SystemSounds.Asterisk.Play();
            PetNote.Show(string.Join("\n", due.Select(d => d.text.Length == 0 ? texts.Text("timesUp") : texts.Text((now - d.at).TotalMinutes > MissedAfterMinutes ? "missed" : "reminded", d.text))), Mood.Excited,
                (texts.Text("okay"), () => { }), (texts.Text("snooze"), () => { foreach (var one in due) Add(one.text, SnoozeMinutes * 60); }));
        }
    }
}
