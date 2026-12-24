using System;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Threading;
using System.Windows;
using System.Windows.Threading;
using AmysTab.Core;

namespace AmysTab
{
    internal static class Program
    {
        public const string Page = "https://github.com/Amys040207/AmysTab";
        private static System.Drawing.Icon TrayIcon(Settings settings)
        {
            var size = System.Windows.Forms.SystemInformation.SmallIconSize;
            if (settings.TrayPet != 0 && settings.TrayPet != 1) return new System.Drawing.Icon(Theme.Asset(Theme.OfPet("AmysTab.ico")), size);
            var puppy = new PuppyView(settings.TrayPet == 1, false);
            // balloons and guitars would be cut off at the edge
            puppy.Wear(settings.Closet.Outfit(settings.TrayPet, Closet.Today).Where(i => !(Wardrobe.Shared.Find(i)?.Slot is Slot slot && (slot == Slot.Back || slot == Slot.Toy))).ToArray(), new Slot[0]);
            puppy.Show(Mood.Happy);
            var png = new System.Windows.Media.Imaging.PngBitmapEncoder { Frames = { System.Windows.Media.Imaging.BitmapFrame.Create(puppy.Portrait(size.Width)) } };
            using (var stream = new MemoryStream())
            {
                png.Save(stream);
                using (var picture = new System.Drawing.Bitmap(stream))
                {
                    var handle = picture.GetHicon();
                    // the copy owns its handle, so it can be disposed
                    try { using (var borrowed = System.Drawing.Icon.FromHandle(handle)) return (System.Drawing.Icon)borrowed.Clone(); }
                    finally { Native.DestroyIcon(handle); }
                }
            }
        }

        private static string TrayLook(Settings settings) => $"{Wardrobe.Shared.Look} {settings.TrayPet} " + (settings.TrayPet < 0 ? "" : string.Join(",", settings.Closet.Outfit(settings.TrayPet, Closet.Today)));

        private static SettingsWindow? window;

        [STAThread]
        private static void Main(string[] args)
        {
            if (Array.IndexOf(args, "--uninstall") >= 0) { Setup.Uninstall(Array.IndexOf(args, "--quiet") >= 0); return; }
            if (!Setup.IsInstalled && Setup.Install(Array.IndexOf(args, Setup.Updated) >= 0)) return;
            using (var showSettings = new EventWaitHandle(false, EventResetMode.AutoReset, "AmysTab.ShowSettings", out var isFirst))
            {
                // a second start only brings up the settings of the one already running
                if (!isFirst) { showSettings.Set(); return; }
                Run(args, showSettings);
            }
        }

        private static void Run(string[] args, EventWaitHandle showSettings)
        {
            var app = new Application { ShutdownMode = ShutdownMode.OnExplicitShutdown };
            var quit = new EventWaitHandle(false, EventResetMode.AutoReset, Setup.QuitSignal);
            new Thread(() => { quit.WaitOne(); app.Dispatcher.BeginInvoke(new System.Action(app.Shutdown)); }) { IsBackground = true }.Start();
            app.DispatcherUnhandledException += (s, e) => { Log(e.Exception); e.Handled = true; };
            AppDomain.CurrentDomain.UnhandledException += (s, e) => Log(e.ExceptionObject);
            var settings = Settings.Load();
            var machine = new KeyMachine();
            PetNote.Start(settings);
            QuickAnswers.Shared.FindApp = (name, isOpen) => isOpen ? QuickAnswers.Best(name, WindowList.Read(new string[0]).Select(w => w.App)) : FileIndex.AppName(name);
            QuickReminders.Start();
            var updater = new Updater(settings);
            void Apply() { machine.Shortcuts = settings.Shortcuts; machine.AfterRelease = settings.AfterRelease; }
            Apply();
            settings.Changed += Apply;
            WindowList.Track();
            KeyboardHook? hook = null;
            var switcher = new Switcher(settings, machine, on => hook?.WatchClicks(on));
            hook = new KeyboardHook(machine, (command, recorded) => app.Dispatcher.BeginInvoke(DispatcherPriority.Send, new System.Action(() =>
            {
                if (command == Command.Recorded) window?.Recorded(recorded); else switcher.Handle_(command);
            })), () => app.Dispatcher.BeginInvoke(new System.Action(switcher.Cancel)));
            if (!hook.Works) MessageBox.Show("AmysTab không nghe được bàn phím. Mở lại app giúp mình nhé.", "AmysTab");

            void OpenSettings()
            {
                if (window == null)
                {
                    window = new SettingsWindow(settings, machine, updater);
                    window.Closed += (s, e) => { window = null; machine.Record(false); };
                    window.Show();
                }
                WindowList.Activate(new System.Windows.Interop.WindowInteropHelper(window).Handle);
            }
            var menu = new System.Windows.Forms.ContextMenuStrip();
            var update = menu.Items.Add("", null, async (s, e) => await updater.Install());
            update.Visible = false;
            updater.Changed += () => { update.Visible = updater.Available != null; update.Text = "Cập nhật lên " + updater.Available?.Version; update.Enabled = !updater.IsInstalling; };
            menu.Items.Add("Cài đặt", null, (s, e) => OpenSettings());
            menu.Items.Add("Kiểm tra cập nhật", null, (s, e) => { OpenSettings(); window?.CheckUpdates(); });
            menu.Items.Add("Trang tải về", null, (s, e) => Process.Start(Page + "/releases/latest"));
            menu.Items.Add("-");
            menu.Items.Add("Thoát AmysTab", null, (s, e) => app.Shutdown());
            using (var tray = new System.Windows.Forms.NotifyIcon { Text = "AmysTab", ContextMenuStrip = menu, Visible = true, Icon = TrayIcon(settings) })
            {
                var look = TrayLook(settings);
                void Dress() { var now = TrayLook(settings); if (look == now) return; look = now; var old = tray.Icon; tray.Icon = TrayIcon(settings); old.Dispose(); }
                settings.Changed += Dress;
                // holidays come and go on their own
                var daily = new DispatcherTimer { Interval = TimeSpan.FromMinutes(20) };
                daily.Tick += (s, e) => Dress();
                daily.Start();
                updater.Found += release => tray.ShowBalloonTip(20000, $"AmysTab {release.Version} đã ra", "Bấm vào đây để cập nhật.", System.Windows.Forms.ToolTipIcon.None);
                tray.BalloonTipClicked += async (s, e) => { if (updater.Available != null) await updater.Install(); else OpenSettings(); };
                if (Array.IndexOf(args, Setup.Updated) >= 0) tray.ShowBalloonTip(8000, "AmysTab", $"Đã cập nhật lên {Updater.Current.ToString(3)}. Mở bảng bằng {SettingsWindow.KeyText(settings.Shortcuts[KeyAction.Open])}.", System.Windows.Forms.ToolTipIcon.None);
                tray.MouseClick += (s, e) => { if (e.Button == System.Windows.Forms.MouseButtons.Left) OpenSettings(); };
                new Thread(() => { while (showSettings.WaitOne()) app.Dispatcher.BeginInvoke(new System.Action(OpenSettings)); }) { IsBackground = true }.Start();
                if (Array.IndexOf(args, "--hidden") < 0) app.Dispatcher.BeginInvoke(new System.Action(OpenSettings));
                app.Run();
                tray.Visible = false;
            }
        }

        public static void Log(object problem)
        {
            try
            {
                var folder = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "AmysTab");
                Directory.CreateDirectory(folder);
                File.AppendAllText(Path.Combine(folder, "log.txt"), $"{DateTime.Now:s} {problem}\r\n");
            }
            catch (IOException) { }
        }
    }
}
