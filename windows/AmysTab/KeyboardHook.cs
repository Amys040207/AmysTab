using System;
using System.Diagnostics;
using System.Runtime.InteropServices;
using System.Threading;
using AmysTab.Core;

namespace AmysTab
{
    /// <summary>
    /// Watches the keyboard on its own thread: Windows skips a hook that answers late, and the plain Alt+Tab would show.
    /// While the switcher is open it also watches for clicks outside.
    /// </summary>
    internal sealed class KeyboardHook
    {
        private const uint WatchMouse = 0x8001, IgnoreMouse = 0x8002;
        private const int UnusedKey = 0xE8;
        private readonly KeyMachine machine;
        private readonly Action<Command, Hotkey> onCommand;
        private readonly System.Action onClickOutside;
        private readonly Native.HookProc keyProc, mouseProc;
        private readonly int ownPid = Process.GetCurrentProcess().Id;
        private readonly ManualResetEvent ready = new ManualResetEvent(false);
        private uint threadId;
        private IntPtr keyHook, mouseHook;

        public KeyboardHook(KeyMachine machine, Action<Command, Hotkey> onCommand, System.Action onClickOutside)
        {
            this.machine = machine;
            this.onCommand = onCommand;
            this.onClickOutside = onClickOutside;
            keyProc = OnKey;
            mouseProc = OnMouse;
            new Thread(Run) { IsBackground = true, Priority = ThreadPriority.Highest, Name = "Keyboard" }.Start();
            ready.WaitOne();
        }

        public bool Works => keyHook != IntPtr.Zero;
        public void WatchClicks(bool on) => Native.PostThreadMessage(threadId, on ? WatchMouse : IgnoreMouse, IntPtr.Zero, IntPtr.Zero);

        private void Run()
        {
            threadId = Native.GetCurrentThreadId();
            var module = Native.GetModuleHandle(null);
            keyHook = Native.SetWindowsHookEx(13, keyProc, module, 0);
            ready.Set();
            while (Native.GetMessage(out var message, IntPtr.Zero, 0, 0) > 0)
            {
                if (message.Id == WatchMouse && mouseHook == IntPtr.Zero) mouseHook = Native.SetWindowsHookEx(14, mouseProc, module, 0);
                if (message.Id != IgnoreMouse || mouseHook == IntPtr.Zero) continue;
                Native.UnhookWindowsHookEx(mouseHook);
                mouseHook = IntPtr.Zero;
            }
        }

        private IntPtr OnKey(int code, IntPtr w, IntPtr l)
        {
            if (code == 0)
            {
                var key = (Native.KeyInfo)Marshal.PtrToStructure(l, typeof(Native.KeyInfo));
                if (key.Extra != Native.OwnInput && Handle(key.Vk, (key.Flags & 0x80) == 0)) return new IntPtr(1);
            }
            return Native.CallNextHookEx(IntPtr.Zero, code, w, l);
        }

        private bool Handle(int vk, bool isDown)
        {
            var mods = Native.HeldMods();
            var result = machine.Handle(vk, isDown, mods);
            // an Alt or Win press with nothing after it opens the app's menu or the Start menu once let go
            if (result.Swallow && isDown && (mods & (Mods.Alt | Mods.Win)) != 0) Native.SendKeys((UnusedKey, true), (UnusedKey, false));
            // typing must work even while the opening key is still down
            if (result.Command == Command.Search && (mods & Mods.Alt) != 0 && Vk.Modifier(vk) == Mods.None) Native.SendKeys((0x12, false));
            if (result.Command != Command.None) onCommand(result.Command, result.Recorded);
            return result.Swallow;
        }

        private IntPtr OnMouse(int code, IntPtr w, IntPtr l)
        {
            var id = w.ToInt32();
            if (code == 0 && (id == 0x201 || id == 0x204 || id == 0x207))
            {
                var mouse = (Native.MouseInfo)Marshal.PtrToStructure(l, typeof(Native.MouseInfo));
                Native.GetWindowThreadProcessId(Native.WindowFromPoint(mouse.Point), out var pid);
                if (pid != ownPid) onClickOutside();
            }
            return Native.CallNextHookEx(IntPtr.Zero, code, w, l);
        }
    }
}
