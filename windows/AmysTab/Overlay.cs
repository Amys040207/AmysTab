using System;
using System.Collections.Generic;
using System.Linq;
using System.Windows;
using System.Windows.Interop;
using AmysTab.Core;

namespace AmysTab
{
    /// <summary>The screen the switcher shows on. All layout is in units of its scale; windows are placed in pixels.</summary>
    internal sealed class Screen
    {
        public readonly double Scale;
        public readonly Box Area, Full, WorkPixels;
        public readonly Native.Rect Pixels;

        private Screen(IntPtr monitor)
        {
            var info = new Native.MonitorInfo { Size = 40 };
            Native.GetMonitorInfo(monitor, ref info);
            Scale = Native.GetDpiForMonitor(monitor, 0, out var dpi, out _) == 0 ? dpi / 96.0 : 1;
            Pixels = info.Monitor;
            WorkPixels = info.Work.Box;
            Full = info.Monitor.Box.Scale(1 / Scale);
            Area = info.Work.Box.Scale(1 / Scale);
        }

        public static Screen UnderMouse() { Native.GetCursorPos(out var point); return new Screen(Native.MonitorFromPoint(point, 2)); }
        public Point Mouse { get { Native.GetCursorPos(out var point); return new Point(point.X / Scale, point.Y / Scale); } }
    }

    /// <summary>A borderless window above everything, which never takes the keyboard from the app in front.</summary>
    internal class Overlay : Window
    {
        private readonly List<(IntPtr id, IntPtr window, Box place)> thumbnails = new List<(IntPtr, IntPtr, Box)>();
        public IntPtr Handle { get; }
        public Box Place { get; private set; }
        protected Screen Screen = null!;

        protected Overlay(bool isTransparent, bool ignoresMouse, Window? above = null)
        {
            WindowStyle = WindowStyle.None;
            ResizeMode = ResizeMode.NoResize;
            ShowInTaskbar = false;
            ShowActivated = false;
            Topmost = true;
            AllowsTransparency = isTransparent;
            Title = "AmysTab";
            WindowStartupLocation = WindowStartupLocation.Manual;
            Left = Top = -20000;
            Width = Height = 100;
            Handle = new WindowInteropHelper(this).EnsureHandle();
            if (above != null) new WindowInteropHelper(this).Owner = new WindowInteropHelper(above).Handle;
            Native.SetExStyle(Handle, Native.GetExStyle(Handle) | Native.ExToolWindow | Native.ExNoActivate | (ignoresMouse ? Native.ExTransparent : 0));
            if (isTransparent) return;
            var round = 2;
            Native.DwmSetWindowAttribute(Handle, 33, ref round, 4);
        }

        public void PlaceAt(Box box, Screen screen)
        {
            // crossing to a screen with another scale makes Windows resize the window: get that over with first
            if (Screen == null || Screen.Scale != screen.Scale)
                Native.SetWindowPos(Handle, IntPtr.Zero, screen.Pixels.Left + 10, screen.Pixels.Top + 10, 0, 0, Native.NoSize | Native.NoActivate | Native.NoZOrder);
            Screen = screen;
            Place = box;
            var pixels = box.Scale(screen.Scale);
            Native.SetWindowPos(Handle, IntPtr.Zero, (int)Math.Round(pixels.X), (int)Math.Round(pixels.Y), (int)Math.Round(pixels.Width), (int)Math.Round(pixels.Height), Native.NoActivate | Native.NoZOrder);
        }

        /// <summary>Windows itself paints the live picture of `window` over this one. False when it can't.</summary>
        protected bool AddThumbnail(AppWindow window, Box inWindow)
        {
            if (Native.DwmRegisterThumbnail(Handle, window.Handle, out var thumbnail) != 0) return false;
            var place = inWindow.Scale(Screen.Scale);
            var properties = new Native.ThumbnailProperties { Flags = 1 | 4 | 8, Opacity = 255, Visible = true, Destination = Pixels(place) };
            if (!window.IsMinimized && Native.GetWindowRect(window.Handle, out var whole))
            {
                // leaves out the invisible borders Windows keeps around windows for resizing
                properties.Flags |= 2;
                properties.Source = Pixels(window.Frame.MoveTo(window.Frame.X - whole.Left, window.Frame.Y - whole.Top));
            }
            if (Native.DwmUpdateThumbnailProperties(thumbnail, ref properties) != 0) { Native.DwmUnregisterThumbnail(thumbnail); return false; }
            thumbnails.Add((thumbnail, window.Handle, inWindow));
            return true;
        }

        /// <summary>Paints the pictures of `windows` over all the others.</summary>
        protected void RaiseThumbnails(ICollection<AppWindow> windows)
        {
            var places = thumbnails.Where(t => windows.Any(w => w.Handle == t.window)).ToList();
            foreach (var old in places)
            {
                // the new one covers the old one before that goes, so nothing blinks
                if (!AddThumbnail(windows.First(w => w.Handle == old.window), old.place)) continue;
                Native.DwmUnregisterThumbnail(old.id);
                thumbnails.Remove(old);
            }
        }

        /// <summary>Shows the pictures of `windows` this far from their place.</summary>
        protected void ShiftThumbnails(IEnumerable<AppWindow> windows, double x, double y)
        {
            foreach (var window in windows)
                foreach (var (id, handle, place) in thumbnails)
                {
                    if (handle != window.Handle) continue;
                    var properties = new Native.ThumbnailProperties { Flags = 1, Destination = Pixels(place.MoveTo(place.X + x, place.Y + y).Scale(Screen.Scale)) };
                    Native.DwmUpdateThumbnailProperties(id, ref properties);
                }
        }

        private static Native.Rect Pixels(Box box) => new Native.Rect { Left = (int)Math.Round(box.X), Top = (int)Math.Round(box.Y), Right = (int)Math.Round(box.Right), Bottom = (int)Math.Round(box.Bottom) };

        protected void ClearThumbnails()
        {
            foreach (var thumbnail in thumbnails) Native.DwmUnregisterThumbnail(thumbnail.id);
            thumbnails.Clear();
        }
    }

    /// <summary>
    /// A big live picture of the selected window, right where that window is.
    /// The next one comes up over the one before, which only then goes: otherwise the window in front would flash in between.
    /// </summary>
    internal sealed class Preview
    {
        private readonly System.Windows.Threading.DispatcherTimer covered = new System.Windows.Threading.DispatcherTimer { Interval = TimeSpan.FromMilliseconds(60) };
        private PreviewWindow shown = new PreviewWindow(), other = new PreviewWindow();
        public bool IsShown => shown.IsVisible;

        public Preview() { covered.Tick += (s, e) => { covered.Stop(); other.Dismiss(); }; }

        public void Show(Item item, Screen screen, IntPtr below)
        {
            covered.Stop();
            if (item.Main.IsMinimized) { Dismiss(); return; }
            (shown, other) = (other, shown);
            shown.Show(item, screen, below);
            covered.Start();
        }

        public void Dismiss() { covered.Stop(); shown.Dismiss(); other.Dismiss(); }
    }

    internal sealed class PreviewWindow : Overlay
    {
        public PreviewWindow() : base(false, true) { Background = System.Windows.Media.Brushes.Transparent; }

        public void Show(Item item, Screen screen, IntPtr below)
        {
            ClearThumbnails();
            PlaceAt(item.Frame.Scale(1 / screen.Scale), screen);
            foreach (var window in item.Windows)
                AddThumbnail(window, new Box(window.Frame.X - item.Frame.X, window.Frame.Y - item.Frame.Y, window.Frame.Width, window.Frame.Height).Scale(1 / screen.Scale));
            Show();
            PlaceAt(Place, screen);
            Native.SetWindowPos(Handle, below, 0, 0, 0, 0, Native.NoMove | Native.NoSize | Native.NoActivate);
        }

        public void Dismiss() { ClearThumbnails(); if (IsVisible) Hide(); }
    }
}
