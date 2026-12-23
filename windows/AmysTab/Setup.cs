using System;
using System.Diagnostics;
using System.IO;
using System.Reflection;
using System.Runtime.InteropServices;
using System.Threading;
using System.Windows;
using Microsoft.Win32;

namespace AmysTab
{
    /// <summary>
    /// The downloaded exe installs itself for this user, without admin rights: opening a newer one updates the app.
    /// Windows' own Win+Tab is never changed. The keyboard hook answers first while AmysTab runs, so it is back as soon as AmysTab is gone.
    /// </summary>
    internal static class Setup
    {
        public const string QuitSignal = "AmysTab.Quit", Updated = "--updated";
        private const string UninstallKey = @"Software\Microsoft\Windows\CurrentVersion\Uninstall\AmysTab";
        private static readonly string folder = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "Programs", "AmysTab");
        private static readonly string target = Path.Combine(folder, "AmysTab.exe");
        private static readonly string shortcut = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.Programs), "AmysTab.lnk");
        private static string Self => Assembly.GetExecutingAssembly().Location;
        public static bool IsInstalled => string.Equals(Self, target, StringComparison.OrdinalIgnoreCase);

        /// <summary>False when it could not, and the app should run from where it is.</summary>
        public static bool Install(bool isUpdate)
        {
            try
            {
                var isNew = !File.Exists(target);
                Directory.CreateDirectory(folder);
                StopRunning();
                Retry(() => File.WriteAllBytes(target, File.ReadAllBytes(Self)));
                if (isNew) Settings.SetStartsWithWindows(true, target);
                AddShortcut();
                using (var key = Registry.CurrentUser.CreateSubKey(UninstallKey))
                {
                    key.SetValue("DisplayName", "AmysTab");
                    key.SetValue("DisplayVersion", Assembly.GetExecutingAssembly().GetName().Version.ToString(3));
                    key.SetValue("Publisher", "Amys");
                    key.SetValue("DisplayIcon", target);
                    key.SetValue("InstallLocation", folder);
                    key.SetValue("URLInfoAbout", Program.Page);
                    key.SetValue("UninstallString", $"\"{target}\" --uninstall");
                    key.SetValue("QuietUninstallString", $"\"{target}\" --uninstall --quiet");
                    key.SetValue("EstimatedSize", (int)(new FileInfo(target).Length / 1024), RegistryValueKind.DWord);
                    key.SetValue("NoModify", 1, RegistryValueKind.DWord);
                    key.SetValue("NoRepair", 1, RegistryValueKind.DWord);
                }
                Process.Start(new ProcessStartInfo(target, isUpdate ? "--hidden " + Updated : "") { UseShellExecute = false, WorkingDirectory = folder });
                return true;
            }
            catch (Exception e) when (e is IOException || e is UnauthorizedAccessException || e is System.ComponentModel.Win32Exception || e is System.Security.SecurityException)
            {
                Program.Log(e);
                return false;
            }
        }

        public static void Uninstall(bool isQuiet)
        {
            if (!isQuiet && MessageBox.Show("Gỡ AmysTab khỏi máy này?\nWin + Tab của Windows sẽ trở lại như cũ.", "AmysTab", MessageBoxButton.YesNo, MessageBoxImage.Question) != MessageBoxResult.Yes) return;
            StopRunning();
            Settings.SetStartsWithWindows(false, target);
            Registry.CurrentUser.DeleteSubKeyTree(UninstallKey, false);
            try { File.Delete(shortcut); QuickReminders.Delete(); Settings.Delete(); DeepIndex.Delete(); } catch (Exception e) when (e is IOException || e is UnauthorizedAccessException) { Program.Log(e); }
            // a running exe can't delete itself; rmdir only takes the folder when nothing else is in it
            if (IsInstalled) Process.Start(new ProcessStartInfo("cmd.exe", $"/c ping -n 3 127.0.0.1 >nul & del \"{target}\" & rmdir \"{folder}\"") { CreateNoWindow = true, UseShellExecute = false, WorkingDirectory = Path.GetTempPath() });
        }

        public static void AskToUninstall() => Process.Start(new ProcessStartInfo(target, "--uninstall") { UseShellExecute = false });

        private static void StopRunning()
        {
            if (!EventWaitHandle.TryOpenExisting(QuitSignal, out var signal)) return;
            using (signal) signal.Set();
            for (var i = 0; i < 30 && EventWaitHandle.TryOpenExisting(QuitSignal, out var still); i++) { still.Dispose(); Thread.Sleep(100); }
        }

        /// <summary>The old exe stays locked for a moment after it quit.</summary>
        private static void Retry(System.Action act)
        {
            for (var i = 0; ; i++)
            {
                try { act(); return; }
                catch (IOException) when (i < 20) { Thread.Sleep(100); }
            }
        }

        private static void AddShortcut()
        {
            try
            {
                var type = Type.GetTypeFromProgID("WScript.Shell");
                if (type == null) return;
                var shell = Activator.CreateInstance(type);
                var link = type.InvokeMember("CreateShortcut", BindingFlags.InvokeMethod, null, shell, new object[] { shortcut });
                void Set(string name, string value) => link.GetType().InvokeMember(name, BindingFlags.SetProperty, null, link, new object[] { value });
                Set("TargetPath", target);
                Set("WorkingDirectory", folder);
                link.GetType().InvokeMember("Save", BindingFlags.InvokeMethod, null, link, null);
            }
            catch (Exception e) when (e is COMException || e is TargetInvocationException) { Program.Log(e); }
        }
    }
}
