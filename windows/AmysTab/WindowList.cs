using System;
using System.Collections.Concurrent;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;
using System.Windows;
using System.Windows.Interop;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using AmysTab.Core;

namespace AmysTab
{
    internal sealed class AppWindow
    {
        public IntPtr Handle;
        public string Title = "", App = "", Path = "";
        public uint Pid;
        /// <summary>What the user sees of it, in pixels, without the invisible resize borders.</summary>
        public Box Frame;
        public bool IsMinimized;
    }

    /// <summary>One tile: a window, or several laid out side by side. The one used last comes first.</summary>
    internal sealed class Item
    {
        public readonly List<AppWindow> Windows;
        public Item(params AppWindow[] windows) { Windows = windows.ToList(); }
        public AppWindow Main => Windows[0];
        public bool IsGroup => Windows.Count > 1;
        public Box Frame => Windows.Skip(1).Aggregate(Main.Frame, (b, w) => b.Union(w.Frame));
        public string Title => IsGroup ? Texts.GroupTitle(Windows.Select(w => w.App)) : Main.Title;
        public string Key => string.Join(",", Windows.Select(w => w.Handle.ToInt64()));
    }

    internal static class WindowList
    {
        private static readonly Dictionary<IntPtr, long> usedAt = new Dictionary<IntPtr, long>();
        private static readonly Dictionary<string, string> appNames = new Dictionary<string, string>();
        private static readonly uint ownPid = (uint)Process.GetCurrentProcess().Id;
        private static Native.WinEventProc? onForeground;
        private static long clock;
        private static readonly SplitPins pins = new SplitPins();
        private static readonly Stopwatch time = Stopwatch.StartNew();

        /// <summary>Starts noting which window is used when: the stacking order alone puts always-on-top windows first.</summary>
        public static void Track()
        {
            foreach (var window in Read(new string[0]).AsEnumerable().Reverse()) Used(window.Handle);
            onForeground = (hook, id, window, obj, child, thread, time) => { if (window != IntPtr.Zero && obj == 0) Used(Native.GetAncestor(window, 3)); };
            Native.SetWinEventHook(3, 3, IntPtr.Zero, onForeground, 0, 0, 0);
        }

        public static void Used(IntPtr window) => usedAt[window] = ++clock;
        /// <summary>Changes whenever the window is used.</summary>
        public static long UseMark(IntPtr window) => usedAt.TryGetValue(window, out var at) ? at : 0;

        public static List<AppWindow> Read(ICollection<string> hiddenApps)
        {
            var windows = new List<AppWindow>();
            Native.EnumWindows((handle, l) =>
            {
                if (!IsSwitchable(handle)) return true;
                Native.GetWindowThreadProcessId(handle, out var pid);
                var window = new AppWindow { Handle = handle, Title = Native.Text(handle), Pid = pid, IsMinimized = Native.IsIconic(handle) };
                if (window.Title.Length == 0) return true;
                if (Native.Class(handle) == "ApplicationFrameWindow")
                {
                    Native.EnumChildWindows(handle, (child, m) =>
                    {
                        Native.GetWindowThreadProcessId(child, out var childPid);
                        if (childPid != pid) window.Pid = childPid;
                        return childPid == pid;
                    }, IntPtr.Zero);
                    window.App = window.Title;
                }
                window.Path = PathOf(window.Pid);
                if (window.App.Length == 0) window.App = NameOf(window.Path, window.Title);
                if (hiddenApps.Any(h => window.App.IndexOf(h, StringComparison.CurrentCultureIgnoreCase) >= 0
                    || string.Equals(System.IO.Path.GetFileNameWithoutExtension(window.Path), h, StringComparison.OrdinalIgnoreCase))) return true;
                if (Native.DwmGetWindowAttribute(handle, 9, out Native.Rect frame, 16) != 0) Native.GetWindowRect(handle, out frame);
                window.Frame = frame.Box;
                windows.Add(window);
                return true;
            }, IntPtr.Zero);
            foreach (var gone in usedAt.Keys.Where(h => !Native.IsWindow(h)).ToList()) usedAt.Remove(gone);
            return windows.OrderByDescending(w => usedAt.TryGetValue(w.Handle, out var at) ? at : 0).ToList();
        }

        /// <summary>The windows Windows itself lists in Alt+Tab, on the current desktop.</summary>
        private static bool IsSwitchable(IntPtr window)
        {
            if (!Native.IsWindowVisible(window)) return false;
            var style = Native.GetExStyle(window);
            if ((style & Native.ExAppWindow) == 0)
            {
                if ((style & (Native.ExToolWindow | Native.ExNoActivate)) != 0) return false;
                var walk = Native.GetAncestor(window, 3);
                for (var last = IntPtr.Zero; walk != last;)
                {
                    last = walk;
                    var popup = Native.GetLastActivePopup(walk);
                    // a tooltip or menu of the window doesn't stand for it
                    if (Native.IsWindowVisible(popup) && (popup == walk || (Native.GetExStyle(popup) & (Native.ExToolWindow | Native.ExNoActivate)) == 0)) { walk = popup; break; }
                    if (Native.IsWindowVisible(walk)) break;
                    walk = popup;
                }
                if (walk != window) return false;
            }
            return Native.DwmGetWindowAttribute(window, 14, out int cloaked, 4) != 0 || cloaked == 0;
        }

        private static string PathOf(uint pid)
        {
            var process = Native.OpenProcess(0x1000, false, pid);
            if (process == IntPtr.Zero) return "";
            var text = new StringBuilder(1024);
            var size = (uint)text.Capacity;
            var found = Native.QueryFullProcessImageName(process, 0, text, ref size);
            Native.CloseHandle(process);
            return found ? text.ToString() : "";
        }

        private static string NameOf(string path, string fallback)
        {
            if (path.Length == 0) return fallback;
            if (appNames.TryGetValue(path, out var known)) return known;
            var name = "";
            try { name = FileVersionInfo.GetVersionInfo(path).FileDescription?.Trim() ?? ""; } catch (IOException) { }
            return appNames[path] = name.Length > 0 ? name : System.IO.Path.GetFileNameWithoutExtension(path);
        }

        /// <summary>Windows laid out side by side become one item, at the place of the one used last.</summary>
        public static List<Item> Group(List<AppWindow> windows)
        {
            var areas = System.Windows.Forms.Screen.AllScreens.Select(s => new Box(s.WorkingArea.X, s.WorkingArea.Y, s.WorkingArea.Width, s.WorkingArea.Height));
            var tiles = windows.Where(w => !w.IsMinimized).Select(w => new SplitTile(w.Handle.ToInt64(), w.Frame)).ToList();
            var groups = SplitGroups.Find(tiles, areas, pins.Current(tiles, time.Elapsed.TotalSeconds));
            var items = new List<Item>();
            foreach (var window in windows)
            {
                var group = groups.FirstOrDefault(g => g.Contains(window.Handle.ToInt64()));
                if (group == null) items.Add(new Item(window));
                else if (!items.Any(i => i.Windows.Contains(window))) items.Add(new Item(windows.Where(w => group.Contains(w.Handle.ToInt64())).ToArray()));
            }
            return items;
        }

        // MARK: acting on windows

        public static void Focus(AppWindow window, IEnumerable<AppWindow> companions)
        {
            Activate(window.Handle);
            var others = companions.Where(c => c != window).Select(c => c.Handle).ToList();
            if (others.Count == 0) return;
            void Raise()
            {
                var above = window.Handle;
                foreach (var other in others)
                {
                    Native.SetWindowPos(other, above, 0, 0, 0, 0, Native.NoMove | Native.NoSize | Native.NoActivate | Native.AsyncPos);
                    above = other;
                }
            }
            Raise();
            // the front window may still be on its way up
            var timer = new System.Windows.Threading.DispatcherTimer { Interval = TimeSpan.FromMilliseconds(80) };
            timer.Tick += (s, e) => { timer.Stop(); if (Native.GetForegroundWindow() == window.Handle) Raise(); };
            timer.Start();
        }

        public static void Activate(IntPtr window)
        {
            if (Native.IsIconic(window)) Native.ShowWindowAsync(window, 9);
            Native.ClaimLastInput();
            if (Native.SetForegroundWindow(window) && Native.GetForegroundWindow() == window) return;
            var front = Native.GetWindowThreadProcessId(Native.GetForegroundWindow(), out _);
            var own = Native.GetCurrentThreadId();
            if (front == 0 || front == own || Native.IsHungAppWindow(Native.GetForegroundWindow())) return;
            Native.AttachThreadInput(own, front, true);
            Native.BringWindowToTop(window);
            Native.SetForegroundWindow(window);
            Native.AttachThreadInput(own, front, false);
        }

        /// <summary>Puts each window at its place on screen, then brings them all to the front, the first one on top.</summary>
        public static void Arrange(List<AppWindow> windows, List<Box> frames)
        {
            pins.Add(Enumerable.Range(0, windows.Count).ToDictionary(i => windows[i].Handle.ToInt64(), i => frames[i]), time.Elapsed.TotalSeconds);
            Focus(windows[0], windows);
            var wait = false;
            foreach (var window in windows.Where(w => Native.IsIconic(w.Handle) || Native.IsZoomed(w.Handle)))
            {
                Native.ShowWindowAsync(window.Handle, 9);
                wait = true;
            }
            var passes = 0;
            var timer = new System.Windows.Threading.DispatcherTimer { Interval = TimeSpan.FromMilliseconds(wait ? 260 : 20) };
            timer.Tick += (s, e) =>
            {
                timer.Interval = TimeSpan.FromMilliseconds(180);
                // twice: a screen with another scale makes an app resize itself once it got there
                for (var i = 0; i < windows.Count; i++) Move(windows[i].Handle, frames[i]);
                if (++passes < 2) return;
                timer.Stop();
                Focus(windows[0], windows);
            };
            timer.Start();
        }

        private static void Move(IntPtr window, Box frame)
        {
            // a minimized window that was maximized comes back maximized
            if (Native.IsIconic(window) || Native.IsZoomed(window)) Native.ShowWindowAsync(window, 9);
            if (!Native.GetWindowRect(window, out var whole)) return;
            if (Native.DwmGetWindowAttribute(window, 9, out Native.Rect seen, 16) != 0) seen = whole;
            int left = seen.Left - whole.Left, top = seen.Top - whole.Top, right = whole.Right - seen.Right, bottom = whole.Bottom - seen.Bottom;
            Native.SetWindowPos(window, IntPtr.Zero, (int)frame.X - left, (int)frame.Y - top, (int)frame.Width + left + right, (int)frame.Height + top + bottom, Native.NoZOrder | Native.NoActivate | Native.AsyncPos);
        }

        public static void Close(AppWindow window) => Native.PostMessage(window.Handle, 0x10, IntPtr.Zero, IntPtr.Zero);
        public static void ToggleMinimized(AppWindow window) => Native.ShowWindowAsync(window.Handle, Native.IsIconic(window.Handle) ? 4 : 7);
        public static void ToggleMaximized(AppWindow window) => Native.ShowWindowAsync(window.Handle, Native.IsZoomed(window.Handle) ? 9 : 3);
        public static bool IsOwn(AppWindow window) => window.Pid == ownPid;
    }

    /// <summary>App icons, read on a worker thread since a busy app can take its time to answer.</summary>
    internal static class Icons
    {
        private static readonly ConcurrentDictionary<string, ImageSource> cache = new ConcurrentDictionary<string, ImageSource>();
        private static readonly BlockingCollection<System.Action> work = new BlockingCollection<System.Action>();

        static Icons()
        {
            var thread = new Thread(() => { foreach (var job in work.GetConsumingEnumerable()) try { job(); } catch (Exception e) { Program.Log(e); } }) { IsBackground = true };
            thread.SetApartmentState(ApartmentState.STA);
            thread.Start();
        }

        /// <summary>Calls back right away when the icon is known.</summary>
        public static void Load(AppWindow window, Action<ImageSource> show)
        {
            var key = window.Handle + "|" + window.Path;
            if (cache.TryGetValue(key, out var known)) { show(known); return; }
            var dispatcher = System.Windows.Threading.Dispatcher.CurrentDispatcher;
            work.Add(() =>
            {
                var icon = Read(window);
                if (icon == null) return;
                icon.Freeze();
                cache[key] = icon;
                dispatcher.BeginInvoke(new System.Action(() => show(icon)));
            });
        }

        private static ImageSource? Read(AppWindow window)
        {
            var isStoreApp = Native.Class(window.Handle) == "ApplicationFrameWindow";
            if (isStoreApp && AppId(window.Handle) is string id && Shell("shell:AppsFolder\\" + id) is ImageSource store) return store;
            Native.SendMessageTimeout(window.Handle, 0x7F, new IntPtr(1), IntPtr.Zero, 2, 80, out var icon);
            if (icon != IntPtr.Zero) return FromIcon(icon);
            var ofClass = Native.ClassIcon(window.Handle);
            if (ofClass != IntPtr.Zero) return FromIcon(ofClass);
            return window.Path.Length > 0 ? Shell(window.Path) : null;
        }

        private static ImageSource FromIcon(IntPtr icon) => Imaging.CreateBitmapSourceFromHIcon(icon, Int32Rect.Empty, BitmapSizeOptions.FromEmptyOptions());

        /// <summary>null until it is known; `later` is then called on this thread.</summary>
        public static ImageSource? OfFile(string path, int size, System.Action later)
        {
            var key = size + "|" + path;
            if (cache.TryGetValue(key, out var known)) return known == nothing ? null : known;
            cache[key] = nothing;
            // whoever asked for hundreds of pictures has looked at them by now
            if (size > 64 && large.Count > 40) { cache.TryRemove(large.Dequeue(), out _); }
            if (size > 64) large.Enqueue(key);
            var dispatcher = System.Windows.Threading.Dispatcher.CurrentDispatcher;
            work.Add(() =>
            {
                var image = (size > 64 && FileQuery.KindOf(path, false) == FoundKind.Image ? Decode(path, size) : null) ?? Shell(path, size, size > 64 ? 0 : 4);
                if (image == null) return;
                image.Freeze();
                cache[key] = image;
                dispatcher.BeginInvoke(later);
            });
            return null;
        }

        /// <summary>The picture itself, even where Windows is told to show icons only.</summary>
        private static ImageSource? Decode(string path, int size)
        {
            try
            {
                var image = new BitmapImage();
                image.BeginInit();
                image.CacheOption = BitmapCacheOption.OnLoad;
                image.DecodePixelWidth = size;
                image.UriSource = new Uri(path);
                image.EndInit();
                return image;
            }
            catch (Exception e) when (e is NotSupportedException || e is IOException || e is UnauthorizedAccessException || e is ArgumentException || e is COMException || e is FileFormatException || e is OverflowException) { return null; }
        }

        private static readonly ImageSource nothing = new DrawingImage();
        private static readonly Queue<string> large = new Queue<string>();

        private static ImageSource? Shell(string path, int size = 64, int flags = 4)
        {
            try
            {
                var id = typeof(Native.IShellItemImageFactory).GUID;
                Native.SHCreateItemFromParsingName(path, IntPtr.Zero, ref id, out var item);
                if (item.GetImage(new Native.Size { Width = size, Height = size }, flags, out var bitmap) != 0) return null;
                try { return FromBitmap(bitmap); } finally { Native.DeleteObject(bitmap); }
            }
            catch (Exception e) when (e is COMException || e is IOException || e is UnauthorizedAccessException || e is ArgumentException) { return null; }
        }

        /// <summary>WPF drops the transparency of a plain bitmap handle, so the pixels are copied as they are.</summary>
        private static ImageSource FromBitmap(IntPtr handle)
        {
            var source = Imaging.CreateBitmapSourceFromHBitmap(handle, IntPtr.Zero, Int32Rect.Empty, BitmapSizeOptions.FromEmptyOptions());
            if (source.Format != PixelFormats.Bgr32) return source;
            var stride = source.PixelWidth * 4;
            var pixels = new byte[stride * source.PixelHeight];
            source.CopyPixels(pixels, stride, 0);
            return BitmapSource.Create(source.PixelWidth, source.PixelHeight, 96, 96, PixelFormats.Pbgra32, null, pixels, stride);
        }

        private static string? AppId(IntPtr window)
        {
            var id = typeof(Native.IPropertyStore).GUID;
            if (Native.SHGetPropertyStoreForWindow(window, ref id, out var store) != 0) return null;
            var key = new Native.PropertyKey { Format = new Guid("9F4C2855-9F79-4B39-A8D0-E1D42DE1D5F3"), Id = 5 };
            if (store.GetValue(ref key, out var value) != 0) return null;
            try { return value.Type == 31 ? Marshal.PtrToStringUni(value.Value) : null; } finally { Native.PropVariantClear(ref value); }
        }
    }
}
