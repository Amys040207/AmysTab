using System;
using System.Collections.Generic;
using System.Linq;
using System.Management;
using System.Reflection;
using System.Runtime.InteropServices;
using System.Threading.Tasks;
using Microsoft.Win32;
using Windows.Devices.Radios;

namespace AmysTab
{
    /// <summary>The switches of this computer that a quick answer can turn. Each says whether it worked.</summary>
    internal static class QuickSystem
    {
        public static async Task<bool> SetRadio(RadioKind kind, bool isOn)
        {
            if (await Radio.RequestAccessAsync() != RadioAccessStatus.Allowed) return false;
            var radio = (await Radio.GetRadiosAsync()).FirstOrDefault(r => r.Kind == kind);
            return radio != null && await radio.SetStateAsync(isOn ? RadioState.On : RadioState.Off) == RadioAccessStatus.Allowed;
        }

        public static bool SetDark(bool isDark)
        {
            using (var key = Registry.CurrentUser.CreateSubKey(@"Software\Microsoft\Windows\CurrentVersion\Themes\Personalize"))
                foreach (var name in new[] { "AppsUseLightTheme", "SystemUsesLightTheme" }) key.SetValue(name, isDark ? 0 : 1, RegistryValueKind.DWord);
            SendMessageTimeout(new IntPtr(0xFFFF), 0x1A, IntPtr.Zero, "ImmersiveColorSet", 2, 500, out _);
            return true;
        }

        public static bool Lock() => LockWorkStation();
        public static bool ScreenOff() => SendNotifyMessage(new IntPtr(0xFFFF), 0x112, new IntPtr(0xF170), new IntPtr(2));

        public static bool ShowDesktop()
        {
            var shell = Activator.CreateInstance(Type.GetTypeFromProgID("Shell.Application")!)!;
            shell.GetType().InvokeMember("ToggleDesktop", BindingFlags.InvokeMethod, null, shell, null);
            return true;
        }

        public static bool Press(int key) { Native.SendKeys((key, true), (key, false)); return true; }

        /// <summary>It was asked for twice already. An empty bin answers with an error, which is fine.</summary>
        public static bool EmptyTrash() { SHEmptyRecycleBin(IntPtr.Zero, null, 7); return true; }

        // MARK: staying awake

        private static readonly System.Windows.Threading.DispatcherTimer awake = new System.Windows.Threading.DispatcherTimer();
        static QuickSystem() { awake.Tick += (s, e) => SleepAsUsual(); }

        public static bool StayAwake(double? seconds)
        {
            SleepAsUsual();
            if (SetThreadExecutionState(0x80000003) == 0) return false;
            if (seconds is double time) { awake.Interval = TimeSpan.FromSeconds(time); awake.Start(); }
            return true;
        }

        public static void SleepAsUsual() { awake.Stop(); SetThreadExecutionState(0x80000000); }

        // MARK: sound and light

        private static IVolume? Speaker()
        {
            var devices = (IDevices)new Devices();
            if (devices.GetDefault(0, 1, out var device) != 0) return null;
            var id = typeof(IVolume).GUID;
            return device.Activate(ref id, 23, IntPtr.Zero, out var volume) == 0 ? (IVolume)volume : null;
        }

        public static bool SetMuted(bool isMuted)
        {
            var context = Guid.Empty;
            return Speaker()?.SetMute(isMuted, ref context) >= 0;
        }

        /// <summary>From 0 to 1, or a step from where it is.</summary>
        public static bool SetVolume(double volume, bool isStep = false)
        {
            if (!(Speaker() is IVolume speaker)) return false;
            var context = Guid.Empty;
            if (isStep) { if (speaker.GetLevel(out var now) != 0) return false; volume += now; }
            if (speaker.SetLevel((float)Math.Max(0, Math.Min(1, volume)), ref context) < 0) return false;
            if (volume > 0) speaker.SetMute(false, ref context);
            return true;
        }

        /// <summary>From 0 to 1, or a step from where it is. Only screens built into the computer can do it.</summary>
        public static bool SetBrightness(double brightness, bool isStep = false)
        {
            IEnumerable<ManagementObject> All(string name) { using (var found = new ManagementObjectSearcher(@"root\wmi", "SELECT * FROM " + name)) return found.Get().Cast<ManagementObject>().ToList(); }
            try
            {
                if (isStep) brightness += Convert.ToDouble(All("WmiMonitorBrightness").First()["CurrentBrightness"]) / 100;
                var screens = All("WmiMonitorBrightnessMethods").ToList();
                foreach (var screen in screens) screen.InvokeMethod("WmiSetBrightness", new object[] { 1u, (byte)Math.Round(Math.Max(0.02, Math.Min(1, brightness)) * 100) });
                return screens.Count > 0;
            }
            catch (Exception e) when (e is ManagementException || e is InvalidOperationException || e is COMException) { return false; }
        }

        [DllImport("user32.dll")] private static extern bool LockWorkStation();
        [DllImport("user32.dll")] private static extern bool SendNotifyMessage(IntPtr window, uint message, IntPtr w, IntPtr l);
        [DllImport("user32.dll", CharSet = CharSet.Unicode)] private static extern IntPtr SendMessageTimeout(IntPtr window, uint message, IntPtr w, string l, uint flags, uint milliseconds, out IntPtr result);
        [DllImport("kernel32.dll")] private static extern uint SetThreadExecutionState(uint state);
        [DllImport("shell32.dll", CharSet = CharSet.Unicode)] private static extern int SHEmptyRecycleBin(IntPtr window, string? root, uint flags);
        [ComImport, Guid("BCDE0395-E52F-467C-8E3D-C4579291692E")] private class Devices { }
        [ComImport, Guid("A95664D2-9614-4F35-A746-DE8DB63617E6"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
        private interface IDevices { [PreserveSig] int EnumEndpoints(int flow, int states, out IntPtr devices); [PreserveSig] int GetDefault(int flow, int role, out IDevice device); }
        [ComImport, Guid("D666063F-1587-4E43-81F1-B948E807363F"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
        private interface IDevice { [PreserveSig] int Activate(ref Guid id, int context, IntPtr parameters, [MarshalAs(UnmanagedType.IUnknown)] out object made); }
        [ComImport, Guid("5CDF2C82-841E-4546-9722-0CF74078229A"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
        private interface IVolume
        {
            // the letters only keep the others at their place
            [PreserveSig] int A(); [PreserveSig] int B(); [PreserveSig] int C(); [PreserveSig] int D();
            [PreserveSig] int SetLevel(float level, ref Guid context);
            [PreserveSig] int F();
            [PreserveSig] int GetLevel(out float level);
            [PreserveSig] int H(); [PreserveSig] int I(); [PreserveSig] int J(); [PreserveSig] int K();
            [PreserveSig] int SetMute([MarshalAs(UnmanagedType.Bool)] bool isMuted, ref Guid context);
        }
    }
}
