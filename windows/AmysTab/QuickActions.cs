using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Net;
using System.Runtime.InteropServices;
using System.Threading.Tasks;
using System.Windows;
using AmysTab.Core;
using Microsoft.Win32;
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
            if (answers.Sum(query) is QuickAnswer sum) return (new List<QuickAnswer> { sum }, none);
            var (isSure, commands) = answers.Command(query);
            return isSure ? (commands, none) : (none, commands);
        }

        public static async void Perform(QuickAnswer answer)
        {
            try
            {
                if (answer.Command.Length == 0) { Clipboard.SetDataObject(answer.Copy, true); return; }
                // letting go of Enter would wake the screen again
                if (answer.Command == "screenOff" || answer.Command == "sleep" || answer.Command == "lock") await Task.Delay(600);
                if (!await Run(answer.Command)) System.Media.SystemSounds.Beep.Play();
            }
            catch (Exception e) { Program.Log(e); System.Media.SystemSounds.Beep.Play(); }
        }

        private static async Task<bool> Run(string id)
        {
            switch (id)
            {
                case "wifiOn": case "wifiOff": return await SetWifi(id == "wifiOn");
                case "mute": case "unmute": return SetMuted(id == "mute");
                case "dark": case "light": SetDark(id == "dark"); return true;
                case "lock": return LockWorkStation();
                case "sleep": return System.Windows.Forms.Application.SetSuspendState(System.Windows.Forms.PowerState.Suspend, false, false);
                case "screenOff": return SendNotifyMessage(new IntPtr(0xFFFF), 0x112, new IntPtr(0xF170), new IntPtr(2));
                default: return false;
            }
        }

        private static async Task<bool> SetWifi(bool isOn)
        {
            if (await Radio.RequestAccessAsync() != RadioAccessStatus.Allowed) return false;
            var radio = (await Radio.GetRadiosAsync()).FirstOrDefault(r => r.Kind == RadioKind.WiFi);
            return radio != null && await radio.SetStateAsync(isOn ? RadioState.On : RadioState.Off) == RadioAccessStatus.Allowed;
        }

        private static void SetDark(bool isDark)
        {
            using (var key = Registry.CurrentUser.CreateSubKey(@"Software\Microsoft\Windows\CurrentVersion\Themes\Personalize"))
                foreach (var name in new[] { "AppsUseLightTheme", "SystemUsesLightTheme" }) key.SetValue(name, isDark ? 0 : 1, RegistryValueKind.DWord);
            SendMessageTimeout(new IntPtr(0xFFFF), 0x1A, IntPtr.Zero, "ImmersiveColorSet", 2, 500, out _);
        }

        private static bool SetMuted(bool isMuted)
        {
            var devices = (IDevices)new Devices();
            if (devices.GetDefault(0, 1, out var device) != 0) return false;
            var id = typeof(IVolume).GUID;
            if (device.Activate(ref id, 23, IntPtr.Zero, out var volume) != 0) return false;
            var context = Guid.Empty;
            return ((IVolume)volume).SetMute(isMuted, ref context) >= 0;
        }

        [DllImport("user32.dll")] private static extern bool LockWorkStation();
        [DllImport("user32.dll")] private static extern bool SendNotifyMessage(IntPtr window, uint message, IntPtr w, IntPtr l);
        [DllImport("user32.dll", CharSet = CharSet.Unicode)] private static extern IntPtr SendMessageTimeout(IntPtr window, uint message, IntPtr w, string l, uint flags, uint milliseconds, out IntPtr result);
        [ComImport, Guid("BCDE0395-E52F-467C-8E3D-C4579291692E")] private class Devices { }
        [ComImport, Guid("A95664D2-9614-4F35-A746-DE8DB63617E6"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
        private interface IDevices { [PreserveSig] int EnumEndpoints(int flow, int states, out IntPtr devices); [PreserveSig] int GetDefault(int flow, int role, out IDevice device); }
        [ComImport, Guid("D666063F-1587-4E43-81F1-B948E807363F"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
        private interface IDevice { [PreserveSig] int Activate(ref Guid id, int context, IntPtr parameters, [MarshalAs(UnmanagedType.IUnknown)] out object made); }
        [ComImport, Guid("5CDF2C82-841E-4546-9722-0CF74078229A"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
        private interface IVolume
        {
            // only here to keep the last one at its place
            [PreserveSig] int A(); [PreserveSig] int B(); [PreserveSig] int C(); [PreserveSig] int D(); [PreserveSig] int E(); [PreserveSig] int F();
            [PreserveSig] int G(); [PreserveSig] int H(); [PreserveSig] int I(); [PreserveSig] int J(); [PreserveSig] int K();
            [PreserveSig] int SetMute([MarshalAs(UnmanagedType.Bool)] bool isMuted, ref Guid context);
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
