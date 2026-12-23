using System;
using System.Runtime.InteropServices;
using System.Text;
using AmysTab.Core;

namespace AmysTab
{
    internal static class Native
    {
        [StructLayout(LayoutKind.Sequential)] public struct Rect { public int Left, Top, Right, Bottom; public Box Box => new Box(Left, Top, Right - Left, Bottom - Top); }
        [StructLayout(LayoutKind.Sequential)] public struct Point { public int X, Y; }
        [StructLayout(LayoutKind.Sequential)] public struct Size { public int Width, Height; }
        [StructLayout(LayoutKind.Sequential)] public struct KeyInfo { public int Vk, Scan, Flags, Time; public IntPtr Extra; }
        [StructLayout(LayoutKind.Sequential)] public struct MouseInfo { public Point Point; public int Data, Flags, Time; public IntPtr Extra; }
        [StructLayout(LayoutKind.Sequential)] public struct Message { public IntPtr Window; public uint Id; public IntPtr W, L; public uint Time; public Point Point; }
        [StructLayout(LayoutKind.Sequential)] public struct MonitorInfo { public int Size; public Rect Monitor, Work; public int Flags; }
        [StructLayout(LayoutKind.Sequential)] public struct ThumbnailProperties
        {
            public int Flags; public Rect Destination, Source; public byte Opacity;
            [MarshalAs(UnmanagedType.Bool)] public bool Visible;
            [MarshalAs(UnmanagedType.Bool)] public bool ClientAreaOnly;
        }
        [StructLayout(LayoutKind.Sequential)] public struct KeyboardInput { public ushort Vk, Scan; public uint Flags, Time; public IntPtr Extra; }
        [StructLayout(LayoutKind.Sequential)] public struct MouseInput { public int X, Y; public uint Data, Flags, Time; public IntPtr Extra; }
        [StructLayout(LayoutKind.Explicit)] public struct InputUnion { [FieldOffset(0)] public MouseInput Mouse; [FieldOffset(0)] public KeyboardInput Keyboard; }
        [StructLayout(LayoutKind.Sequential)] public struct Input { public uint Type; public InputUnion Data; }

        public delegate IntPtr HookProc(int code, IntPtr w, IntPtr l);
        public delegate bool EnumProc(IntPtr window, IntPtr l);
        public delegate void WinEventProc(IntPtr hook, uint id, IntPtr window, int obj, int child, uint thread, uint time);

        [DllImport("user32.dll", SetLastError = true)] public static extern IntPtr SetWindowsHookEx(int id, HookProc proc, IntPtr module, uint thread);
        [DllImport("user32.dll")] public static extern bool UnhookWindowsHookEx(IntPtr hook);
        [DllImport("user32.dll")] public static extern IntPtr CallNextHookEx(IntPtr hook, int code, IntPtr w, IntPtr l);
        [DllImport("user32.dll")] public static extern int GetMessage(out Message message, IntPtr window, uint min, uint max);
        [DllImport("user32.dll")] public static extern bool PostThreadMessage(uint thread, uint id, IntPtr w, IntPtr l);
        [DllImport("user32.dll")] public static extern bool PostMessage(IntPtr window, uint id, IntPtr w, IntPtr l);
        [DllImport("user32.dll")] public static extern IntPtr SendMessageTimeout(IntPtr window, uint id, IntPtr w, IntPtr l, uint flags, uint timeout, out IntPtr result);
        [DllImport("kernel32.dll")] public static extern uint GetCurrentThreadId();
        [DllImport("kernel32.dll", CharSet = CharSet.Unicode)] public static extern IntPtr GetModuleHandle(string? name);
        [DllImport("user32.dll")] public static extern short GetAsyncKeyState(int vk);
        [DllImport("user32.dll")] public static extern uint SendInput(uint count, Input[] inputs, int size);
        [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc proc, IntPtr l);
        [DllImport("user32.dll")] public static extern bool EnumChildWindows(IntPtr parent, EnumProc proc, IntPtr l);
        [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr window);
        [DllImport("user32.dll")] public static extern bool IsWindow(IntPtr window);
        [DllImport("user32.dll")] public static extern bool IsIconic(IntPtr window);
        [DllImport("user32.dll")] public static extern bool IsZoomed(IntPtr window);
        [DllImport("user32.dll")] public static extern bool IsHungAppWindow(IntPtr window);
        [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
        [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr window);
        [DllImport("user32.dll")] public static extern bool BringWindowToTop(IntPtr window);
        [DllImport("user32.dll")] public static extern bool ShowWindowAsync(IntPtr window, int command);
        [DllImport("user32.dll")] public static extern IntPtr GetAncestor(IntPtr window, uint flags);
        [DllImport("user32.dll")] public static extern IntPtr GetLastActivePopup(IntPtr window);
        [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr window, out uint pid);
        [DllImport("user32.dll")] public static extern bool AttachThreadInput(uint from, uint to, bool attach);
        [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern int GetWindowText(IntPtr window, StringBuilder text, int max);
        [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern int GetClassName(IntPtr window, StringBuilder text, int max);
        [DllImport("user32.dll", EntryPoint = "GetWindowLongPtrW")] private static extern IntPtr GetWindowLong64(IntPtr window, int index);
        [DllImport("user32.dll", EntryPoint = "GetWindowLongW")] private static extern int GetWindowLong32(IntPtr window, int index);
        [DllImport("user32.dll", EntryPoint = "SetWindowLongPtrW")] private static extern IntPtr SetWindowLong64(IntPtr window, int index, IntPtr value);
        [DllImport("user32.dll", EntryPoint = "SetWindowLongW")] private static extern int SetWindowLong32(IntPtr window, int index, int value);
        [DllImport("user32.dll", EntryPoint = "GetClassLongPtrW")] private static extern IntPtr GetClassLong64(IntPtr window, int index);
        [DllImport("user32.dll", EntryPoint = "GetClassLongW")] private static extern uint GetClassLong32(IntPtr window, int index);
        [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr window, out Rect rect);
        [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr window, IntPtr after, int x, int y, int width, int height, uint flags);
        [DllImport("user32.dll")] public static extern bool GetCursorPos(out Point point);
        [DllImport("user32.dll")] public static extern IntPtr WindowFromPoint(Point point);
        [DllImport("user32.dll")] public static extern IntPtr MonitorFromPoint(Point point, uint flags);
        [DllImport("user32.dll")] public static extern IntPtr MonitorFromWindow(IntPtr window, uint flags);
        [DllImport("user32.dll")] public static extern bool GetMonitorInfo(IntPtr monitor, ref MonitorInfo info);
        [DllImport("shcore.dll")] public static extern int GetDpiForMonitor(IntPtr monitor, int type, out uint x, out uint y);
        [DllImport("user32.dll")] public static extern IntPtr SetWinEventHook(uint min, uint max, IntPtr module, WinEventProc proc, uint pid, uint thread, uint flags);
        [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern int GetKeyNameText(int l, StringBuilder text, int size);
        [DllImport("user32.dll")] public static extern uint MapVirtualKey(uint code, uint type);
        [DllImport("user32.dll")] public static extern bool DestroyIcon(IntPtr icon);
        [DllImport("gdi32.dll")] public static extern bool DeleteObject(IntPtr obj);
        [DllImport("kernel32.dll")] public static extern IntPtr OpenProcess(uint access, bool inherit, uint pid);
        [DllImport("kernel32.dll")] public static extern bool CloseHandle(IntPtr handle);
        [DllImport("kernel32.dll", CharSet = CharSet.Unicode)] public static extern bool QueryFullProcessImageName(IntPtr process, uint flags, StringBuilder text, ref uint size);

        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode, Pack = 4)] public struct FileData
        {
            public int Attributes; public long Created, Accessed; public uint WrittenLow, WrittenHigh, SizeHigh, SizeLow, Tag, Reserved;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 260)] public string Name;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 14)] public string ShortName;
        }
        [DllImport("kernel32.dll", CharSet = CharSet.Unicode)] public static extern IntPtr FindFirstFileEx(string path, int level, out FileData data, int search, IntPtr filter, int flags);
        [DllImport("kernel32.dll", CharSet = CharSet.Unicode)] public static extern bool FindNextFile(IntPtr search, out FileData data);
        [DllImport("kernel32.dll")] public static extern bool FindClose(IntPtr search);
        [StructLayout(LayoutKind.Sequential)] private struct Power { public byte Plugged, Battery, Percent, IsSaving; public int Left, Full; }
        [DllImport("kernel32.dll")] private static extern bool GetSystemPowerStatus(out Power power);
        private static Guid displayState = new Guid("6FE69556-704A-47A0-8F24-C28D936FDA47");
        [DllImport("user32.dll")] private static extern IntPtr RegisterPowerSettingNotification(IntPtr window, ref Guid setting, int flags);
        public static void WatchDisplay(IntPtr window) => RegisterPowerSettingNotification(window, ref displayState, 0);
        /// <summary>Null when the message is about something else. The setting's name comes first, then its size, then 0 for off, 1 for on, 2 for dimmed.</summary>
        public static bool? DisplayIsOn(int message, IntPtr w, IntPtr l) =>
            message == 0x218 && w.ToInt64() == 0x8013 && (Guid)Marshal.PtrToStructure(l, typeof(Guid)) == displayState ? Marshal.ReadInt32(l, 20) != 0 : (bool?)null;
        /// <summary>Null without a battery.</summary>
        public static (int percent, bool isCharging)? Battery => GetSystemPowerStatus(out var power) && (power.Battery & 128) == 0 && power.Percent <= 100 ? (power.Percent, power.Plugged == 1) : ((int, bool)?)null;
        public static bool SavesBattery => GetSystemPowerStatus(out var power) && power.IsSaving == 1;

        [DllImport("dwmapi.dll")] public static extern int DwmGetWindowAttribute(IntPtr window, int attribute, out Rect value, int size);
        [DllImport("dwmapi.dll")] public static extern int DwmGetWindowAttribute(IntPtr window, int attribute, out int value, int size);
        [DllImport("dwmapi.dll")] public static extern int DwmSetWindowAttribute(IntPtr window, int attribute, ref int value, int size);
        [DllImport("dwmapi.dll")] public static extern int DwmRegisterThumbnail(IntPtr destination, IntPtr source, out IntPtr thumbnail);
        [DllImport("dwmapi.dll")] public static extern int DwmUnregisterThumbnail(IntPtr thumbnail);
        [DllImport("dwmapi.dll")] public static extern int DwmUpdateThumbnailProperties(IntPtr thumbnail, ref ThumbnailProperties properties);

        [ComImport, Guid("bcc18b79-ba16-442f-80c4-8a59c30c463b"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
        public interface IShellItemImageFactory { [PreserveSig] int GetImage(Size size, int flags, out IntPtr bitmap); }
        [ComImport, Guid("886D8EEB-8CF2-4446-8D02-CDBA1DBDCF99"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
        public interface IPropertyStore
        {
            [PreserveSig] int GetCount(out uint count);
            [PreserveSig] int GetAt(uint index, out PropertyKey key);
            [PreserveSig] int GetValue(ref PropertyKey key, out PropVariant value);
        }
        [StructLayout(LayoutKind.Sequential, Pack = 4)] public struct PropertyKey { public Guid Format; public int Id; }
        [StructLayout(LayoutKind.Sequential)] public struct PropVariant { public ushort Type; private readonly ushort a, b, c; public IntPtr Value; private readonly IntPtr d; }
        [DllImport("ole32.dll")] public static extern int PropVariantClear(ref PropVariant value);
        [DllImport("shell32.dll")] public static extern int SHGetPropertyStoreForWindow(IntPtr window, ref Guid id, out IPropertyStore store);
        [DllImport("shell32.dll", CharSet = CharSet.Unicode, PreserveSig = false)]
        public static extern void SHCreateItemFromParsingName(string path, IntPtr context, ref Guid id, out IShellItemImageFactory item);

        public const int ExStyle = -20;
        public const long ExTransparent = 0x20, ExToolWindow = 0x80, ExAppWindow = 0x40000, ExNoActivate = 0x08000000;
        public static readonly IntPtr Topmost = new IntPtr(-1);
        public const uint NoSize = 1, NoMove = 2, NoZOrder = 4, NoActivate = 0x10, AsyncPos = 0x4000;

        public static long GetExStyle(IntPtr window) => IntPtr.Size == 8 ? GetWindowLong64(window, ExStyle).ToInt64() : GetWindowLong32(window, ExStyle);
        public static void SetExStyle(IntPtr window, long value)
        {
            if (IntPtr.Size == 8) SetWindowLong64(window, ExStyle, new IntPtr(value)); else SetWindowLong32(window, ExStyle, (int)value);
        }
        public static IntPtr ClassIcon(IntPtr window) => IntPtr.Size == 8 ? GetClassLong64(window, -14) : new IntPtr((int)GetClassLong32(window, -14));

        public static string Text(IntPtr window) { var text = new StringBuilder(512); GetWindowText(window, text, text.Capacity); return text.ToString(); }
        public static string Class(IntPtr window) { var text = new StringBuilder(256); GetClassName(window, text, text.Capacity); return text.ToString(); }

        public static Mods HeldMods()
        {
            bool Down(int vk) => (GetAsyncKeyState(vk) & 0x8000) != 0;
            return (Down(0x10) ? Mods.Shift : 0) | (Down(0x11) ? Mods.Ctrl : 0) | (Down(0x12) ? Mods.Alt : 0) | (Down(0x5B) || Down(0x5C) ? Mods.Win : 0);
        }

        public static void LetGo(params int[] keys) { foreach (var vk in keys) if ((GetAsyncKeyState(vk) & 0x8000) != 0) SendKeys((vk, false)); }

        /// <summary>Marks the keys we send ourselves, so our own hook lets them through.</summary>
        public static readonly IntPtr OwnInput = new IntPtr(0x414D5953);

        public static void SendKeys(params (int vk, bool down)[] keys)
        {
            var inputs = new Input[keys.Length];
            for (var i = 0; i < keys.Length; i++)
            {
                inputs[i].Type = 1;
                inputs[i].Data.Keyboard = new KeyboardInput { Vk = (ushort)keys[i].vk, Scan = (ushort)MapVirtualKey((uint)keys[i].vk, 0), Flags = keys[i].down ? 0u : 2u, Extra = OwnInput };
            }
            SendInput((uint)inputs.Length, inputs, Marshal.SizeOf(typeof(Input)));
        }

        /// <summary>Windows only lets the app that got the last input take the foreground; an empty mouse event counts.</summary>
        public static void ClaimLastInput()
        {
            var input = new Input();
            input.Data.Mouse.Extra = OwnInput;
            SendInput(1, new[] { input }, Marshal.SizeOf(typeof(Input)));
        }
    }
}
