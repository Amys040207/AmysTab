using System;
using System.Collections.Generic;
using System.Linq;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Controls.Primitives;
using System.Windows.Input;
using System.Windows.Interop;
using System.Windows.Media;
using System.Windows.Media.Animation;
using System.Windows.Threading;
using AmysTab.Core;

namespace AmysTab
{
    /// <summary>The panel with one tile per window. The keyboard hook tells it what to do.</summary>
    internal sealed class Switcher : Overlay
    {
        private const double Edge = 22, SearchHeight = 46, SearchWidth = 500, SearchGap = 14, KeepHeight = 30, KeepGap = 10;
        private readonly Settings settings;
        private readonly KeyMachine machine;
        private readonly Action<bool> watchClicks;
        private readonly Canvas stage = new Canvas();
        private readonly Border search = Ui.Round(SearchHeight / 2);
        private readonly TextBox query = new TextBox { BorderThickness = new Thickness(0), Background = Brushes.Transparent, FontSize = 17, VerticalContentAlignment = VerticalAlignment.Center };
        private readonly TextBlock hint = Ui.Text("Tìm cửa sổ, app, file, ảnh…", 17, Brushes.Gray);
        /// <summary>Says that a click on an empty spot keeps the panel open. The click may land anywhere between the tiles.</summary>
        private readonly Grid keep = new Grid { HorizontalAlignment = HorizontalAlignment.Center, Height = KeepHeight };
        private readonly System.Windows.Shapes.Rectangle keepFrame = new System.Windows.Shapes.Rectangle { RadiusX = 10, RadiusY = 10, StrokeThickness = 1.5 };
        private readonly TextBlock keepText = Ui.Text("", 13.5, Brushes.Gray, FontWeights.Medium);
        private readonly FileResults files;
        private readonly Border windowsFirst = Ui.Round(13);
        private readonly TextBlock windowsTitle = Ui.Text("", 14, Brushes.Gray, FontWeights.Bold);
        private IntPtr? putAway;
        private readonly Image searchIcon;
        private bool iconIsCat = Wardrobe.Shared.IsCat;
        private readonly Picker picker;
        private readonly Preview preview = new Preview();
        private readonly Puppies puppies;
        private readonly DropOutTag dropOut;
        /// <summary>A tile is held far enough outside the panel: letting go closes its window.</summary>
        private bool isLeaving;
        private readonly DispatcherTimer watch = new DispatcherTimer { Interval = TimeSpan.FromMilliseconds(100) }, later = new DispatcherTimer(), previewLater = new DispatcherTimer();
        private readonly List<Tile> tiles = new List<Tile>();
        private List<Item> items = new List<Item>();
        private List<AppWindow> windows = new List<AppWindow>();
        private GridLayout grid = new GridLayout();
        private Theme theme = null!;
        private Screen screen = null!;
        private Box searchHome;
        private IntPtr before;
        private Point mouseAtStart;
        private int selected, ticks;
        private string? onlyApp;
        private bool isSearching, isOpen, tookFocus;
        private readonly GroupBar groupBar = new GroupBar();
        private readonly TextBlock ask = Ui.Text("", 14.5, Brushes.Gray, FontWeights.Medium);
        private readonly List<IntPtr> picked = new List<IntPtr>();
        private SplitLayout layout = SplitLayout.All[0];
        private bool isGrouping;
        private readonly TileDrag drag = new TileDrag();
        private TilePins pins = new TilePins();
        private Size room;
        private double tilesTop;
        private bool glides;
        private DateTime glidedAt;

        private Box Slot(int index) => grid.Tiles[index].MoveTo(grid.Tiles[index].X + (Place.Width - grid.Width) / 2, grid.Tiles[index].Y + tilesTop);

        public Switcher(Settings settings, KeyMachine machine, Action<bool> watchClicks) : base(false, false)
        {
            this.settings = settings;
            this.machine = machine;
            this.watchClicks = watchClicks;
            Content = stage;
            files = new FileResults(settings);
            files.Moved += () => { if (isOpen) Highlight(false); };
            files.OrderChanged += () => { if (isOpen) { selected = 0; Rebuild(); } };
            files.Chosen += (item, reveal) => { machine.Close(); Finish(); FileResults.Start(item, reveal); };
            files.Asked += machine.KeepSearching;
            windowsFirst.MouseLeftButtonDown += (s, e) => e.Handled = true;
            windowsFirst.MouseLeftButtonUp += (s, e) => { e.Handled = true; files.PutFirst(false); };
            picker = new Picker(this);
            puppies = new Puppies(this, settings);
            dropOut = new DropOutTag(this);
            var row = new DockPanel { Margin = new Thickness(9, 0, 7, 0) };
            var icon = searchIcon = new Image { Source = Theme.Image(Theme.OfPet("search.png")), Width = 32, Height = 32, Margin = new Thickness(0, 0, 8, 0) };
            RenderOptions.SetBitmapScalingMode(icon, BitmapScalingMode.HighQuality);
            DockPanel.SetDock(icon, Dock.Left);
            row.Children.Add(icon);
            DockPanel.SetDock(groupBar, Dock.Right);
            row.Children.Add(groupBar);
            row.Children.Add(new Grid { Children = { hint, query, ask } });
            groupBar.Started += BeginGroup;
            groupBar.Ended += EndGroup;
            groupBar.Chosen += Choose;
            hint.IsHitTestVisible = false;
            hint.Margin = new Thickness(3, 0, 0, 0);
            search.Child = row;
            keep.Children.Add(keepFrame);
            keep.Children.Add(keepText);
            keepText.Margin = new Thickness(18, 0, 18, 0);
            keepText.VerticalAlignment = VerticalAlignment.Center;
            search.Cursor = Cursors.IBeam;
            search.PreviewMouseLeftButtonDown += (s, e) => { if (!isSearching && !isGrouping && !groupBar.IsMouseOver) { e.Handled = true; machine.BeginSearch(); Search(); } };
            query.TextChanged += (s, e) => { hint.Visibility = query.Text.Length == 0 ? Visibility.Visible : Visibility.Hidden; if (isOpen) { selected = 0; files.QueryChanged(query.Text, Filter().Count > 0); Rebuild(); } };
            watch.Tick += (s, e) => Watch();
            later.Tick += (s, e) => { later.Stop(); ShowPicker(); };
            previewLater.Tick += (s, e) => { previewLater.Stop(); if (isOpen && Current != null && !files.OwnsSelection) preview.Show(Current, screen, Handle); };
            MouseMove += (s, e) => { if (drag.Item != null && e.LeftButton == MouseButtonState.Pressed) Drag(e.GetPosition(stage)); else OnMouse(e.GetPosition(stage)); };
            MouseLeftButtonDown += (s, e) => { var at = e.GetPosition(stage); if (TileAt(at) is int index) { if (CanDrag) drag.Press(items[index], index, at, tiles[index].Box); } else if (isOpen && !search.IsMouseOver && machine.Stay()) { StyleKeep(); if (settings.Puppies) puppies.Cheer(); } };
            LostMouseCapture += (s, e) => EndDrag();
            MouseLeftButtonUp += (s, e) => { if (drag.IsOn) { var leaves = isLeaving ? drag.Item : null; ReleaseMouseCapture(); if (leaves != null) WindowList.Close(leaves.Main); return; } drag.Reset(); if (TileAt(e.GetPosition(stage)) is int index) { selected = index; if (!isGrouping) machine.Close(); Commit(); } };
            MouseDown += (s, e) => { if (e.ChangedButton == MouseButton.Middle && TileAt(e.GetPosition(stage)) is int index) { Select(index, true); Act(Command.Close); } };
            picker.Chosen += window => { machine.Close(); Finish(); WindowList.Focus(window, new AppWindow[0]); };
            HwndSource.FromHwnd(Handle)!.AddHook(NoKeyMenu);
        }

        /// <summary>Letting Alt go while searching would open the window menu and stop the typing.</summary>
        private static IntPtr NoKeyMenu(IntPtr window, int message, IntPtr w, IntPtr l, ref bool handled)
        {
            if (message == 0x112 && (w.ToInt64() & 0xFFF0) == 0xF100) handled = true;
            return IntPtr.Zero;
        }

        private Item? Current => selected >= 0 && selected < items.Count ? items[selected] : null;

        /// <summary>Both groups show from the first letter on.</summary>
        private bool ShowsFiles => isOpen && !isGrouping && query.Text.Trim().Length > 0;

        /// <summary>The keys that walk through both groups, and those of the files.</summary>
        private bool HandleFiles(Command command)
        {
            switch (command)
            {
                case Command.Up: case Command.Down:
                    var next = tiles.Count == 0 ? 0 : grid.Vertical(selected, command == Command.Down ? 1 : -1);
                    var leaves = tiles.Count == 0 || (command == Command.Down ? tiles[next].Box.Y <= tiles[selected].Box.Y : tiles[next].Box.Y >= tiles[selected].Box.Y);
                    return files.Move(command == Command.Down, leaves);
                case Command.Next: case Command.Previous: files.ChangeGroup(); return true;
                case Command.Deep: files.ToggleDeep(); return true;
                case Command.Commit: case Command.Reveal:
                    if (!files.OwnsSelection) return false;
                    files.Open(command == Command.Reveal);
                    return true;
                default: return false;
            }
        }

        public void Handle_(Command command)
        {
            if (ShowsFiles && HandleFiles(command)) return;
            switch (command)
            {
                case Command.Open: Open(null); break;
                case Command.OpenSameApp: Open(""); break;
                case Command.Next: Select(selected + 1, false); StyleKeep(); break;
                case Command.Previous: Select(selected - 1, false); StyleKeep(); break;
                case Command.Left: Select(selected - 1, false); break;
                case Command.Right: Select(selected + 1, false); break;
                case Command.Up: Select(grid.Vertical(selected, -1), false); break;
                case Command.Down: Select(grid.Vertical(selected, 1), false); break;
                case Command.Search: Search(); break;
                case Command.Group: BeginGroup(); break;
                case Command.EndGroup: EndGroup(); break;
                case Command.Commit: case Command.Reveal: Commit(); break;
                case Command.Deep: break;
                case Command.Cancel: Cancel(); break;
                default: Act(command); break;
            }
        }

        // MARK: opening and closing

        private void Open(string? sameApp)
        {
            if (isOpen) return;
            before = Native.GetForegroundWindow();
            windows = WindowList.Read(settings.HiddenAppList);
            onlyApp = sameApp == null ? null : (windows.FirstOrDefault(w => w.Handle == before) ?? windows.FirstOrDefault())?.Path;
            screen = Screen.UnderMouse();
            theme = new Theme(settings.Colors, settings.Appearance);
            mouseAtStart = screen.Mouse;
            query.Text = "";
            isSearching = isGrouping = tookFocus = false;
            putAway = null;
            picked.Clear();
            isOpen = true;
            ticks = 0;
            Background = theme.Background();
            query.Foreground = theme.Text;
            query.CaretBrush = theme.Text;
            hint.Foreground = theme.SecondaryText;
            if (iconIsCat != settings.IsCat) { iconIsCat = settings.IsCat; searchIcon.Source = Theme.Image(Theme.OfPet("search.png")); }
            search.Background = theme.Field;
            files.Reset(theme);
            pins.Forget(id => Native.GetWindowThreadProcessId(new IntPtr(id), out _) == 0);
            // the window used before this one, wherever the user keeps it
            var recent = Filter(false);
            items = Filter();
            var first = recent.Count > 1 && recent[0].Windows.Any(w => w.Handle == before) ? recent[1] : recent.FirstOrDefault();
            selected = first == null ? 0 : items.FindIndex(i => i.Main == first.Main);
            Rebuild(false);
            Show();
            Rebuild(false);
            if (settings.Puppies) puppies.Greet(Place, screen, windows, theme);
            watch.Start();
            watchClicks(true);
        }

        private void Finish()
        {
            if (!isOpen) return;
            isOpen = false;
            StopGliding();
            files.Reset(theme);
            drag.Reset();
            ReleaseMouseCapture();
            watch.Stop();
            later.Stop();
            previewLater.Stop();
            watchClicks(false);
            picker.Dismiss();
            preview.Dismiss();
            puppies.Dismiss();
            ClearThumbnails();
            Hide();
            stage.Children.Clear();
            tiles.Clear();
            Native.SetExStyle(Handle, Native.GetExStyle(Handle) | Native.ExNoActivate);
        }

        private void Commit()
        {
            if (!isOpen) return;
            if (isGrouping) { Pick(); return; }
            var item = Current;
            // opening what was just minimized would undo it
            if (putAway != null && putAway == item?.Main.Handle && machine.WasReleased) item = null;
            if (item != null) WindowList.Focus(item.Main, item.Windows);
            else if (tookFocus) WindowList.Activate(before);
            Finish();
        }

        public void Cancel()
        {
            if (!isOpen) return;
            machine.Close();
            if (tookFocus) WindowList.Activate(before);
            Finish();
        }

        private void Search()
        {
            if (!isOpen || isSearching) return;
            isSearching = tookFocus = true;
            files.Prepare();
            Native.SetExStyle(Handle, Native.GetExStyle(Handle) & ~Native.ExNoActivate);
            WindowList.Activate(Handle);
            Activate();
            query.Focus();
            Keyboard.Focus(query);
            StyleSearch();
            StyleKeep();
        }

        private void Watch()
        {
            var missed = machine.MissedRelease(Native.HeldMods());
            if (missed != Command.None) { Handle_(missed); return; }
            if (++ticks % 4 != 0) return;
            var now = WindowList.Read(settings.HiddenAppList);
            if (now.Select(w => (w.Handle, w.IsMinimized)).ToHashSet().SetEquals(windows.Select(w => (w.Handle, w.IsMinimized)))) return;
            // keeps the order on screen: only what closed goes and only what is new comes
            var known = windows.Select(w => w.Handle).ToList();
            windows = now.OrderBy(w => known.IndexOf(w.Handle) is int i && i >= 0 ? i : int.MaxValue).ToList();
            if (windows.Count == 0) { Cancel(); return; }
            Rebuild();
        }

        private void Act(Command command)
        {
            if (Current is not Item item) return;
            switch (command)
            {
                case Command.Close: WindowList.Close(item.Main); break;
                case Command.Minimize: putAway = item.Main.IsMinimized ? (IntPtr?)null : item.Main.Handle; WindowList.ToggleMinimized(item.Main); break;
                case Command.Maximize: WindowList.ToggleMaximized(item.Main); break;
                case Command.Quit: foreach (var window in windows.Where(w => w.Pid == item.Main.Pid)) WindowList.Close(window); break;
            }
        }

        // MARK: tiles

        private List<Item> Filter(bool usePins = true)
        {
            var shown = onlyApp == null ? windows : windows.Where(w => w.Path == onlyApp).ToList();
            if (query.Text.Trim().Length > 0) return shown.Where(w => Texts.Matches(query.Text, w.Title + " " + w.App)).Select(w => new Item(w)).ToList();
            var found = settings.Groups && onlyApp == null && !isGrouping ? WindowList.Group(shown) : shown.Select(w => new Item(w)).ToList();
            return usePins && onlyApp == null ? pins.Order(found, Ids) : found;
        }

        private void Rebuild(bool keepSelection = true)
        {
            var key = keepSelection ? Current?.Main.Handle : null;
            if (keepSelection)
            {
                items = Filter();
                var same = items.FindIndex(i => i.Windows.Any(w => w.Handle == key));
                selected = same >= 0 && query.Text.Length == 0 ? same : Math.Max(0, Math.Min(selected, items.Count - 1));
            }
            StopGliding();
            ClearThumbnails();
            if (keep.Parent is Border holder) holder.Child = null;
            stage.Children.Clear();
            tiles.Clear();
            double maxWidth = screen.Area.Width * 0.88 - Edge * 2, header = SearchHeight + SearchGap, footer = KeepGap + KeepHeight;
            var maxHeight = screen.Area.Height * 0.82 - Edge * 2 - header - footer - (settings.Puppies ? 50 : 0);
            var showsFiles = ShowsFiles;
            files.State.HasWindows = items.Count > 0;
            files.State.Settle();
            files.Rows = screen.Area.Height > 950 ? 7 : screen.Area.Height > 820 ? 6 : 5;
            tilesTop = Edge + header;
            if (showsFiles)
            {
                header += FileResults.HeaderHeight + files.Tall + FileResults.Gap;
                maxHeight = Math.Max(90, maxHeight - FileResults.HeaderHeight - files.Tall - FileResults.Gap);
                tilesTop += FileResults.HeaderHeight + (settings.SearchFilesFirst ? files.Tall + FileResults.Gap : 0);
            }
            var isEmpty = items.Count == 0 && !showsFiles;
            room = new Size(maxWidth, maxHeight);
            grid = LayOut(maxWidth, maxHeight);
            double width = Math.Max(Math.Min(showsFiles ? 880 : SearchWidth, maxWidth), Math.Max(grid.Width, isEmpty ? 420 : 0)), height = items.Count == 0 && showsFiles ? 0 : Math.Max(grid.Height, isEmpty ? 90 : 0);
            var tilesBottom = Edge + header + height;
            var size = new Box(0, 0, width + Edge * 2, height + header + footer + Edge * 2);
            var above = settings.Puppies ? 40 : 0;
            PlaceAt(size.MoveTo(screen.Area.MidX - size.Width / 2, screen.Area.MidY - size.Height / 2 + above), screen);
            searchHome = new Box((size.Width - Math.Min(SearchWidth, width)) / 2, Edge, Math.Min(SearchWidth, width), SearchHeight);
            search.At(searchHome);
            search.BeginAnimation(Canvas.LeftProperty, null);
            stage.Children.Add(search);
            StyleSearch();
            if (showsFiles)
            {
                var top = tilesTop - FileResults.HeaderHeight;
                stage.Children.Add(files.At(new Box(Edge, settings.SearchFilesFirst ? top - files.Tall - FileResults.Gap : tilesTop + height + FileResults.Gap, width, files.Tall)));
                files.InvalidateVisual();
                windowsTitle.Text = "Cửa sổ đang mở" + (items.Count > 0 ? "  " + items.Count : "");
                windowsTitle.Foreground = items.Count > 0 ? theme.Text : theme.SecondaryText;
                stage.Children.Add(windowsTitle.At(new Box(Edge + 4, top + 6, 300, 22)));
                var windowsStar = Ui.Text(FileResults.FirstTitle(!settings.SearchFilesFirst), 12, Theme.Solid(Theme.Mix(theme.Accent, theme.IsDark ? System.Windows.Media.Colors.White : System.Windows.Media.Colors.Black, theme.IsDark ? 0.5 : 0.25)), FontWeights.SemiBold);
                windowsStar.Margin = new Thickness(11, 0, 11, 0);
                windowsFirst.Background = Theme.Solid(Theme.Fade(theme.Accent, 0.16));
                windowsFirst.Child = windowsStar;
                windowsStar.Measure(new Size(400, 26));
                var pill = Math.Ceiling(windowsStar.DesiredSize.Width);
                stage.Children.Add(windowsFirst.At(new Box(Edge + width - pill - 2, top + 4, pill, 26)));
            }
            stage.Children.Add(new Border { Child = keep }.At(new Box(Edge, tilesBottom + KeepGap + 4, width, KeepHeight)));
            StyleKeep();
            var dragged = drag.IsOn ? items.FindIndex(drag.IsAbout) : -1;
            if (drag.IsOn && dragged < 0) drag.Reset();
            var made = new Tile[items.Count];
            // the dragged tile comes last, to pass over the others
            foreach (var i in Enumerable.Range(0, items.Count).OrderBy(i => i == dragged))
            {
                made[i] = new Tile(items[i], Slot(i), settings.Style, grid.PictureHeight, theme, stage, AddThumbnail);
            }
            tiles.AddRange(made);
            if (isEmpty)
                stage.Children.Add(new Border { Child = new TextBlock { Text = "Không thấy cửa sổ nào", FontSize = 16, Foreground = theme.SecondaryText, HorizontalAlignment = HorizontalAlignment.Center, VerticalAlignment = VerticalAlignment.Center } }
                    .At(new Box(Edge, Edge + header, width, height)));
            puppies.Follow(Place, screen, null);
            ShowPicked();
            Highlight(false);
        }

        private GridLayout LayOut(double maxWidth, double maxHeight)
        {
            var step = GridLayout.Step(settings.Size == TileSize.Auto ? (int?)null : (int)settings.Size, items.Count);
            switch (settings.Style)
            {
                case TileStyle.Icons: return GridLayout.Fit(items.Select(i => 1.15).ToList(), maxWidth, maxHeight, new[] { 52, 80, 116 }[step]);
                case TileStyle.Titles: return GridLayout.List(items.Count, Math.Min(maxWidth, new[] { 420, 560, 700 }[step]), maxHeight, new[] { 34, 46, 60 }[step]);
                default: return GridLayout.Fit(items.Select(i => i.Frame.Height > 0 && !i.Main.IsMinimized ? i.Frame.Width / i.Frame.Height : 1.5).ToList(), maxWidth, maxHeight, new[] { 100, 150, 220 }[step]);
            }
        }

        private int? TileAt(Point point) { var i = tiles.FindIndex(t => t.Box.Contains(point.X, point.Y)); return i < 0 ? (int?)null : i; }

        private void OnMouse(Point point)
        {
            // the pointer that happens to rest where the panel opens chooses nothing
            if ((screen.Mouse - mouseAtStart).Length < 12) return;
            mouseAtStart = new Point(-99999, -99999);
            if (TileAt(point) is int index && (index != selected || files.OwnsSelection)) { files.LeaveFiles(); Select(index, true); }
        }

        private void Select(int index, bool byMouse)
        {
            if (!isOpen || items.Count == 0) return;
            var from = selected;
            selected = (index + items.Count) % items.Count;
            if (selected == from) return;
            putAway = null;
            Highlight(byMouse);
            if (settings.Puppies) puppies.SelectionMoved(selected > from ? 1 : -1);
        }

        private void Highlight(bool byMouse)
        {
            var isInFiles = ShowsFiles && files.OwnsSelection;
            for (var i = 0; i < tiles.Count; i++) tiles[i].Highlight(i == selected && !isInFiles);
            picker.Dismiss();
            Clear(null);
            later.Stop();
            previewLater.Stop();
            if (Current == null || drag.IsOn || isInFiles || !settings.Preview) preview.Dismiss();
            if (Current == null || drag.IsOn || isInFiles) return;
            previewLater.Interval = TimeSpan.FromMilliseconds(preview.IsShown ? 50 : 140);
            if (settings.Preview) previewLater.Start();
            if (!Current.IsGroup) return;
            later.Interval = TimeSpan.FromMilliseconds(byMouse ? 80 : 300);
            later.Start();
        }

        // MARK: dragging a tile

        private static IEnumerable<long> Ids(Item item) => item.Windows.Select(w => w.Handle.ToInt64());
        private bool CanDrag => isOpen && !isGrouping && onlyApp == null && query.Text.Trim().Length == 0 && items.Count > 1;

        private void Drag(Point at)
        {
            if (!drag.IsOn)
            {
                if (!CanDrag || !drag.Starts(at)) return;
                drag.Begin(pins.Copy());
                machine.Stay();
                CaptureMouse();
                Cursor = Cursors.SizeAll;
                selected = items.FindIndex(drag.IsAbout);
                if (selected < 0) return;
                RaiseThumbnails(items[selected].Windows);
                StyleKeep();
                Highlight(false);
            }
            var index = items.FindIndex(drag.IsAbout);
            if (index < 0) return;
            var mouse = screen.Mouse;
            isLeaving = !new Box(Place.X - 16, Place.Y - 16, Place.Width + 32, Place.Height + 32).Contains(mouse.X, mouse.Y);
            if (isLeaving) dropOut.Follow(items[index].Main.Title, mouse, screen); else dropOut.Dismiss();
            if (!isLeaving && drag.Target(TileAt(at) is int over ? items[over] : null))
            {
                var to = TileAt(at)!.Value;
                var from = Place;
                Reorder(pins.Move(items, index, to, Ids));
                // the panel may have moved under the pointer
                at = new Point(at.X + from.X - Place.X, at.Y + from.Y - Place.Y);
                index = selected;
                drag.Passed(TileAt(at) is int now ? items[now] : null);
            }
            tiles[index].Raise(true);
            Shift(index, (Vector)at - drag.Grab - tiles[index].Drawn.Origin());
        }

        private void EndDrag()
        {
            if (!drag.IsOn) return;
            // back where it was: nothing to remember
            if (isLeaving || items.FindIndex(drag.IsAbout) == drag.Home) pins = drag.Before;
            if (isLeaving && isOpen) Reorder(Filter());
            isLeaving = false;
            dropOut.Dismiss();
            drag.Reset();
            Cursor = null;
            if (!isOpen) return;
            Highlight(false);
            Glide();
        }

        /// <summary>Gives the tiles their new places. They glide there with their live pictures, which are made anew only when the sizes change.</summary>
        private void Reorder(List<Item> next)
        {
            var seen = new Dictionary<IntPtr, Vector>();
            for (var i = 0; i < tiles.Count; i++) seen[items[i].Main.Handle] = tiles[i].Drawn.Origin() + tiles[i].Offset + Place.Origin();
            var known = items.Select((item, i) => (item.Main.Handle, tile: tiles[i])).ToDictionary(t => t.Handle, t => t.tile);
            items = next;
            selected = items.FindIndex(drag.IsAbout);
            var moved = LayOut(room.Width, room.Height);
            bool Same(double a, double b) => Math.Abs(a - b) < 0.5;
            if (Same(moved.Width, grid.Width) && Same(moved.Height, grid.Height) && Same(moved.PictureHeight, grid.PictureHeight) && items.Select((item, i) => known[item.Main.Handle].Box.Width - moved.Tiles[i].Width).All(d => Same(d, 0)))
            {
                grid = moved;
                tiles.Clear();
                tiles.AddRange(items.Select(i => known[i.Main.Handle]));
                for (var i = 0; i < tiles.Count; i++) tiles[i].Box = Slot(i);
            }
            else
            {
                Rebuild();
                for (var i = 0; i < tiles.Count; i++) if (seen.TryGetValue(items[i].Main.Handle, out var was)) Shift(i, was - Place.Origin() - tiles[i].Drawn.Origin());
            }
            Glide();
        }

        private void Shift(int index, Vector offset)
        {
            tiles[index].Move(offset);
            ShiftThumbnails(items[index].Windows, offset.X, offset.Y);
        }

        private void Glide()
        {
            if (glides) return;
            glides = true;
            glidedAt = DateTime.UtcNow;
            CompositionTarget.Rendering += OnFrame;
        }

        private void StopGliding() { if (glides) CompositionTarget.Rendering -= OnFrame; glides = false; }

        private void OnFrame(object? sender, EventArgs e)
        {
            var now = DateTime.UtcNow;
            var share = SystemParameters.ClientAreaAnimation ? 1 - Math.Exp(-(now - glidedAt).TotalSeconds * 16) : 1;
            glidedAt = now;
            var moves = false;
            for (var i = 0; i < tiles.Count; i++)
            {
                if (drag.IsOn && drag.IsAbout(items[i])) continue;
                var rest = tiles[i].Box.Origin() - tiles[i].Drawn.Origin() - tiles[i].Offset;
                if (rest.Length == 0) { tiles[i].Raise(false); continue; }
                var isNear = rest.Length < 0.5;
                Shift(i, tiles[i].Offset + (isNear ? rest : rest * share));
                moves |= !isNear;
            }
            if (!moves) StopGliding();
        }

        // MARK: the windows of a group

        private void ShowPicker()
        {
            if (!isOpen || Current is not Item item || !item.IsGroup) return;
            var tile = tiles[selected].Box;
            var home = new Box(searchHome.X + Place.X, searchHome.Y + Place.Y, searchHome.Width, searchHome.Height);
            var box = picker.Show(item, tile.MoveTo(tile.X + Place.X, tile.Y + Place.Y), home, Place, screen, theme);
            Clear(box);
        }

        /// <summary>Moves the search box and the puppies out of the picker's way, or back when it is gone.</summary>
        private void Clear(Box? box)
        {
            var local = box is Box b ? b.MoveTo(b.X - Place.X, b.Y - Place.Y) : (Box?)null;
            var target = local is Box l ? PickerLayout.Dodge(searchHome, l, new Box(0, 0, Place.Width, Place.Height)) ?? searchHome : searchHome;
            search.Width = target.Width;
            if (Canvas.GetLeft(search) != target.X)
                search.BeginAnimation(Canvas.LeftProperty, new DoubleAnimation(target.X, TimeSpan.FromSeconds(SystemParameters.ClientAreaAnimation ? 0.18 : 0)) { EasingFunction = new QuadraticEase() });
            puppies.Follow(Place, screen, box);
        }

        private void StyleKeep()
        {
            var isKept = machine.Stays;
            keep.Visibility = isGrouping ? Visibility.Hidden : Visibility.Visible;
            keepText.Text = isKept ? "📌 Đang giữ bảng. Bấm một cửa sổ để vào." : "📌 Bấm vào đây để giữ nguyên bảng";
            keepText.Foreground = theme.Text;
            keepFrame.Stroke = Theme.Solid(Theme.Fade(theme.Accent, isKept ? 0.9 : 0.7));
            keepFrame.Fill = Theme.Solid(Theme.Fade(theme.Accent, isKept ? 0.2 : 0.07));
            keepFrame.StrokeDashArray = isKept ? null : new DoubleCollection { 3.5, 2.5 };
        }

        private void StyleSearch()
        {
            search.BorderThickness = new Thickness(isSearching ? 2.5 : 1.5);
            search.BorderBrush = Theme.Solid(Theme.Fade(theme.Accent, isSearching ? 1 : 0.55));
            query.Visibility = isGrouping ? Visibility.Hidden : Visibility.Visible;
            hint.Visibility = isGrouping || query.Text.Length > 0 ? Visibility.Hidden : Visibility.Visible;
            ask.Visibility = isGrouping ? Visibility.Visible : Visibility.Hidden;
            ask.Foreground = theme.Text;
            ask.Text = $"Chọn {layout.Cells.Count - picked.Count} cửa sổ";
            search.Cursor = isGrouping ? Cursors.Arrow : Cursors.IBeam;
            groupBar.Update(isGrouping, layout, picked.Count, theme);
        }

        // MARK: making a group

        private void BeginGroup()
        {
            if (!isOpen || isGrouping) return;
            machine.BeginGroup();
            isGrouping = true;
            isSearching = false;
            picked.Clear();
            query.Text = "";
            Rebuild();
        }

        private void EndGroup()
        {
            if (!isOpen || !isGrouping) return;
            machine.EndGroup();
            isGrouping = false;
            picked.Clear();
            Rebuild();
        }

        private void Choose(SplitLayout next)
        {
            layout = next;
            if (picked.Count > next.Cells.Count) picked.RemoveRange(next.Cells.Count, picked.Count - next.Cells.Count);
            Advance();
        }

        /// <summary>Picks the selected window, or puts it back.</summary>
        private void Pick()
        {
            if (Current == null) return;
            var window = Current.Main.Handle;
            if (!picked.Remove(window)) picked.Add(window);
            Advance();
        }

        private void Advance()
        {
            var chosen = picked.Select(p => windows.FirstOrDefault(w => w.Handle == p)).OfType<AppWindow>().ToList();
            if (chosen.Count < layout.Cells.Count) { ShowPicked(); return; }
            var frames = layout.Frames(screen.WorkPixels);
            machine.Close();
            Finish();
            WindowList.Arrange(chosen, frames);
        }

        private void ShowPicked()
        {
            picked.RemoveAll(p => windows.All(w => w.Handle != p));
            for (var i = 0; i < tiles.Count; i++) tiles[i].Number(picked.IndexOf(items[i].Main.Handle) + 1);
            StyleSearch();
        }

        private sealed class Tile
        {
            /// <summary>Its place. It is drawn at `Drawn`, `Offset` away from there while it moves.</summary>
            public Box Box;
            public readonly Box Drawn;
            public Vector Offset { get; private set; }
            private readonly Border back;
            private readonly Theme theme;
            private readonly TileStyle style;
            private readonly TextBlock name;
            private Border? badge;
            private readonly Canvas stage = new Canvas();

            private readonly TranslateTransform shift = new TranslateTransform();
            public void Move(Vector by) { Offset = by; shift.X = by.X; shift.Y = by.Y; }
            public void Raise(bool on) { Panel.SetZIndex(stage, on ? 1 : 0); stage.Opacity = on ? 0.92 : 1; }

            public Tile(Item item, Box box, TileStyle style, double picture, Theme theme, Canvas panel, Func<AppWindow, Box, bool> addThumbnail)
            {
                panel.Children.Add(stage);
                stage.RenderTransform = shift;
                Box = Drawn = box;
                this.theme = theme;
                this.style = style;
                back = Ui.Round(14).At(box);
                stage.Children.Add(back);
                name = Ui.Text(item.Title.Length > 0 ? item.Title : item.Main.App, 13.5, theme.Text, FontWeights.Medium);
                name.ToolTip = item.Title;
                if (style == TileStyle.Icons)
                {
                    var side = Math.Min(picture, box.Width - 16);
                    AddIcons(item, stage, box.MidX, box.Y + GridLayout.Padding + side / 2, side * (item.IsGroup ? 0.62 : 0.9));
                    name.TextAlignment = TextAlignment.Center;
                    name.FontSize = 12.5;
                    name.Text = item.IsGroup ? item.Title : item.Main.App;
                    stage.Children.Add(name.At(new Box(box.X + 6, box.Bottom - 30, box.Width - 12, 20)));
                    return;
                }
                var isList = style == TileStyle.Titles;
                double icon = isList ? Math.Min(28, box.Height - 10) : 22, top = isList ? box.Y + (box.Height - icon) / 2 : box.Y + 9;
                stage.Children.Add(Ui.Icon(item.Main, icon).At(new Box(box.X + 11, top, icon, icon)));
                name.FontSize = isList ? 15 : 13.5;
                stage.Children.Add(name.At(new Box(box.X + icon + 19, top + (icon - 20) / 2, box.Width - icon - 30, 22)));
                if (isList) return;
                Ui.Pieces(item, new Box(box.X + GridLayout.Padding, box.Y + GridLayout.Padding + GridLayout.Header, box.Width - GridLayout.Padding * 2, picture), (window, place) =>
                {
                    stage.Children.Add(Ui.Round(8, theme.Card).At(place));
                    if (window.IsMinimized || !addThumbnail(window, place)) AddIcons(new Item(window), stage, place.MidX, place.MidY, Math.Min(56, picture * 0.5));
                });
            }

            /// <summary>The place of this window in the group being made; 0 for none. Never over the live picture, which Windows paints on top of everything here.</summary>
            public void Number(int number)
            {
                if (badge != null) { stage.Children.Remove(badge); badge = null; if (style != TileStyle.Icons) name.Width += 30; }
                if (number == 0) return;
                var side = style == TileStyle.Icons ? 40.0 : 26;
                badge = Ui.Round(side / 2, Theme.Solid(theme.Accent), Brushes.White, 2);
                badge.Child = new TextBlock { Text = number.ToString(), FontSize = side * 0.52, FontWeight = FontWeights.Bold, Foreground = Brushes.White, HorizontalAlignment = HorizontalAlignment.Center, VerticalAlignment = VerticalAlignment.Center };
                badge.IsHitTestVisible = false;
                if (style == TileStyle.Icons) { stage.Children.Add(badge.At(new Box(Box.MidX - side / 2, Box.Y + 24, side, side))); return; }
                name.Width = Math.Max(0, name.Width - 30);
                stage.Children.Add(badge.At(new Box(Box.Right - side - 9, style == TileStyle.Titles ? Box.MidY - side / 2 : Box.Y + 7, side, side)));
            }

            private static void AddIcons(Item item, Canvas stage, double x, double y, double size)
            {
                var shown = item.Windows.GroupBy(w => w.Path).Select(g => g.First()).Take(3).ToList();
                var step = size * 0.72;
                for (var i = 0; i < shown.Count; i++)
                    stage.Children.Add(Ui.Icon(shown[i], size).At(new Box(x - size / 2 + (i - (shown.Count - 1) / 2.0) * step, y - size / 2, size, size)));
            }

            public void Highlight(bool on)
            {
                back.Background = on ? Theme.Solid(Theme.Fade(theme.Accent, theme.IsDark ? 0.34 : 0.22)) : null;
                back.BorderBrush = on ? Theme.Solid(theme.Accent) : null;
                back.BorderThickness = new Thickness(on ? 2.5 : 0);
            }
        }
    }

    /// <summary>A tile the mouse holds. It becomes a drag once the pointer has moved a little, so a click stays a click.</summary>
    internal sealed class TileDrag
    {
        private Point start;
        private Item? passed;
        public Item? Item { get; private set; }
        public Vector Grab { get; private set; }
        public int Home { get; private set; }
        public bool IsOn { get; private set; }
        public TilePins Before { get; private set; } = new TilePins();

        public void Press(Item item, int index, Point at, Box tile) { Reset(); Item = item; Home = index; start = at; Grab = (Vector)at - tile.Origin(); }
        public bool Starts(Point at) => (at - start).Length > 8;
        public void Begin(TilePins before) { IsOn = true; Before = before; }
        public void Reset() { IsOn = false; Item = passed = null; }
        public bool IsAbout(Item other) => Item != null && other.Main.Handle == Item.Main.Handle;

        /// <summary>After trading places, the pointer may still be over the other tile when it is wider: it must leave before they trade again.</summary>
        public void Passed(Item? under) => passed = under;
        public bool Target(Item? under)
        {
            if (under != null && passed != null && under.Main.Handle == passed.Main.Handle) return false;
            passed = null;
            return under != null && !IsAbout(under);
        }
    }

    /// <summary>Follows the pointer while a tile is dragged out of the panel: the tile itself is cut off at the edge, and closing needs a warning.</summary>
    internal sealed class DropOutTag : Overlay
    {
        private readonly TextBlock text = Ui.Text("", 14, Brushes.White, FontWeights.SemiBold);
        private readonly Border back = Ui.Round(19, Theme.Solid(Theme.Rgb(0xE8457A)));

        public DropOutTag(Window above) : base(true, true, above)
        {
            Background = Brushes.Transparent;
            back.Padding = new Thickness(18, 9, 18, 10);
            back.Child = text;
            Content = back;
        }

        public void Follow(string title, Point mouse, Screen screen)
        {
            text.Text = "✕  Thả ra để đóng " + (title.Length > 30 ? title.Substring(0, 29) + "…" : title);
            back.Measure(new Size(double.PositiveInfinity, double.PositiveInfinity));
            var size = back.DesiredSize;
            PlaceAt(new Box(mouse.X - size.Width / 2, mouse.Y - size.Height - 14, size.Width, size.Height), screen);
            if (IsVisible) return;
            Show();
            PlaceAt(Place, screen);
        }

        public void Dismiss() { if (IsVisible) Hide(); }
    }

    /// <summary>The windows of a split group, one by one, right above the group's tile.</summary>
    internal sealed class Picker : Overlay
    {
        private const double Pad = 10, Head = 30, Inset = 8;
        private readonly Canvas stage = new Canvas();
        private readonly List<(AppWindow window, Box box, Border back)> choices = new List<(AppWindow, Box, Border)>();
        private Theme theme = null!;
        public event Action<AppWindow>? Chosen;

        public Picker(Window above) : base(false, false, above)
        {
            Content = stage;
            MouseMove += (s, e) => Highlight(e.GetPosition(stage));
            MouseLeave += (s, e) => Highlight(new Point(-1, -1));
            MouseLeftButtonUp += (s, e) => { var at = e.GetPosition(stage); var hit = choices.FirstOrDefault(c => c.box.Contains(at.X, at.Y)); if (hit.window != null) Chosen?.Invoke(hit.window); };
        }

        public Box Show(Item item, Box tile, Box searchBox, Box switcher, Screen screen, Theme theme)
        {
            this.theme = theme;
            Dismiss();
            var room = tile.Y - screen.Area.Y - Pad * 2 - Head - Inset * 2;
            var picture = Math.Min(170, Math.Max(100, room));
            var x = Pad;
            var shapes = new List<(AppWindow window, Box box)>();
            foreach (var window in item.Windows.OrderBy(w => w.Frame.X).ThenBy(w => w.Frame.Y))
            {
                var width = Math.Min(280, Math.Max(120, window.Frame.Width * picture / Math.Max(1, window.Frame.Height)));
                shapes.Add((window, new Box(x, Pad, width + Inset * 2, picture + Head + Inset * 1.5)));
                x += width + Inset * 2 + Pad;
            }
            var place = PickerLayout.Place(x, picture + Head + Inset * 1.5 + Pad * 2, tile, screen.Area);
            // too narrow for both: sit above the search box instead
            if (PickerLayout.Dodge(searchBox, place, switcher) == null && searchBox.Y - 6 - place.Height >= screen.Area.Y) place = place.MoveTo(place.X, searchBox.Y - 6 - place.Height);
            Background = theme.Background();
            PlaceAt(place, screen);
            foreach (var (window, box) in shapes)
            {
                var back = Ui.Round(12).At(box);
                stage.Children.Add(back);
                stage.Children.Add(Ui.Icon(window, 20).At(new Box(box.X + Inset, box.Y + 6, 20, 20)));
                stage.Children.Add(Ui.Text(window.Title, 12.5, theme.Text, FontWeights.Medium).At(new Box(box.X + Inset + 26, box.Y + 7, box.Width - Inset * 2 - 26, 20)));
                Ui.Pieces(new Item(window), new Box(box.X + Inset, box.Y + Head, box.Width - Inset * 2, picture), (w, at) => { stage.Children.Add(Ui.Round(6, theme.Card).At(at)); AddThumbnail(w, at); });
                choices.Add((window, box, back));
            }
            Show();
            PlaceAt(place, screen);
            return place;
        }

        public void Dismiss()
        {
            ClearThumbnails();
            stage.Children.Clear();
            choices.Clear();
            if (IsVisible) Hide();
        }

        private void Highlight(Point at)
        {
            foreach (var (_, box, back) in choices)
            {
                var on = box.Contains(at.X, at.Y);
                back.Background = on ? Theme.Solid(Theme.Fade(theme.Accent, 0.24)) : null;
                back.BorderBrush = on ? Theme.Solid(theme.Accent) : null;
                back.BorderThickness = new Thickness(on ? 2 : 0);
            }
        }
    }

    /// <summary>Two puppies on the switcher's top edge. See PuppySpecs.md.</summary>
    internal sealed class Puppies
    {
        private readonly PuppyWindow right, left;
        private readonly DispatcherTimer mood = new DispatcherTimer();
        private Mood resting = Mood.Happy, next;
        private List<double> moves = new List<double>();
        private int? previousWindows;
        private double? lastSummon;
        private bool isOut;
        private static double Now => Environment.TickCount / 1000.0;

        private readonly Settings settings;
        private readonly PuppyBubble bubble;
        private readonly IdleWindows idle = new IdleWindows();
        private readonly RestClock rest = new RestClock(Minutes);
        private readonly BatteryWatch batteryWatch = new BatteryWatch();
        private readonly Random random = new Random();
        private (BatteryNews news, int percent) batteryNews;
        private static double Minutes => DateTime.UtcNow.Ticks / (double)TimeSpan.TicksPerMinute;
        private readonly DispatcherTimer talk = new DispatcherTimer(), thanks = new DispatcherTimer { Interval = TimeSpan.FromSeconds(1.6) };
        private Wardrobe.Item? news;
        private List<AppWindow> shown = new List<AppWindow>();
        private Theme theme = null!;
        private Box? rightSeat;
        private bool isBeside;
        private double scale;
        private Screen screen = null!;
        private static double Hours => DateTime.UtcNow.Ticks / (double)TimeSpan.TicksPerHour;

        public Puppies(Window above, Settings settings)
        {
            this.settings = settings;
            bubble = new PuppyBubble(above);
            // someone who only passes through is left alone
            talk.Interval = TimeSpan.FromSeconds(0.7);
            talk.Tick += (s, e) => { talk.Stop(); SpeakUp(); };
            thanks.Tick += (s, e) => { thanks.Stop(); if (!bubble.HasAnswers) bubble.Dismiss(); };
            right = new PuppyWindow(above, false);
            left = new PuppyWindow(above, true);
            mood.Tick += (s, e) => { mood.Stop(); Show(next); if (next != Mood.Sleeping) ScheduleSleep(); };
            var handle = new System.Windows.Interop.WindowInteropHelper(above).EnsureHandle();
            Native.WatchDisplay(handle);
            System.Windows.Interop.HwndSource.FromHwnd(handle)!.AddHook((IntPtr window, int message, IntPtr w, IntPtr l, ref bool isDone) =>
            {
                if (Native.DisplayIsOn(message, w, l) is bool isOn) { if (isOn) rest.CameBack(Minutes); else rest.Left(Minutes); }
                return IntPtr.Zero;
            });
            // these come on a thread of their own
            void Break(bool isAway) => above.Dispatcher.BeginInvoke(new System.Action(() => { if (isAway) rest.Left(Minutes); else rest.CameBack(Minutes); }));
            Microsoft.Win32.SystemEvents.SessionSwitch += (s, e) =>
            {
                if (e.Reason == Microsoft.Win32.SessionSwitchReason.SessionLock) Break(true); else if (e.Reason == Microsoft.Win32.SessionSwitchReason.SessionUnlock) Break(false);
            };
            Microsoft.Win32.SystemEvents.PowerModeChanged += (s, e) =>
            {
                if (e.Mode == Microsoft.Win32.PowerModes.Suspend) Break(true); else if (e.Mode == Microsoft.Win32.PowerModes.Resume) Break(false);
            };
        }

        /// <summary>Out of power is worse than tired.</summary>
        private void ScheduleSleep() { if (resting != Mood.Weak) Schedule(Mood.Sleeping, Moods.FallAsleepDelay); }

        private void Dress()
        {
            right.Puppy.Wear(settings.Closet.Outfit(0, Closet.Today), settings.Closet.TurnedSlots(0), settings.Closet.Name(0));
            left.Puppy.Wear(settings.Closet.Outfit(1, Closet.Today), settings.Closet.TurnedSlots(1), settings.Closet.Name(1));
        }

        private void SpeakUp()
        {
            if (!isOut || System.Windows.Input.Mouse.LeftButton == System.Windows.Input.MouseButtonState.Pressed) return;
            if (batteryNews.news != BatteryNews.None) { TellBattery(); return; }
            if (news is Wardrobe.Item item) { news = null; TellNews(item); return; }
            if (settings.Closet.Cares && rest.ShouldAsk(Minutes)) { SuggestBreak(); return; }
            if (!settings.Closet.Tidies || !(idle.Pick(shown.Select(w => w.Handle.ToInt64()), Hours) is long id)) return;
            AskToClose(shown.First(w => w.Handle.ToInt64() == id));
        }

        private void TellBattery()
        {
            var (what, percent) = batteryNews;
            batteryNews = (BatteryNews.None, 0);
            if (what == BatteryNews.Low) Say(Mood.Weak, Wardrobe.Shared.Text("batteryLow", percent), (Wardrobe.Shared.Text("okay"), bubble.Dismiss)); else Thank("charged");
        }

        private void SuggestBreak() => Say(Mood.Curious, Wardrobe.Shared.Text(new[] { "restWater", "restEyes", "restStretch" }[random.Next(3)]),
            (Wardrobe.Shared.Text("restNow"), () => Thank("restThanks")), (Wardrobe.Shared.Text("restLater"), () => { rest.AskLater(Minutes); bubble.Dismiss(); }));

        private void Thank(string text) { Say(Mood.Love, Wardrobe.Shared.Text(text)); thanks.Start(); }

        private void TellNews(Wardrobe.Item item) => Say(Mood.Love, Wardrobe.Shared.Text("news", item.Name),
            (Wardrobe.Shared.Text("try"), () => { settings.Closet.Wear(0, item.Id, Closet.Today); settings.Save(false); Dress(); bubble.Dismiss(); Cheer(Mood.Excited); }),
            (Wardrobe.Shared.Text("later"), bubble.Dismiss));

        private void AskToClose(AppWindow window) => Say(Mood.Curious, Wardrobe.Shared.Text("ask", window.Title.Length > 40 ? window.Title.Substring(0, 39) + "…" : window.Title),
            (Wardrobe.Shared.Text("close"), () => { WindowList.Close(window); Thank("thanks"); }),
            (Wardrobe.Shared.Text("keep"), () => { idle.Keep(window.Handle.ToInt64()); bubble.Dismiss(); }));

        private void Say(Mood feeling, string text, params (string, System.Action)[] answers)
        {
            bubble.Say(text, theme, answers);
            Cheer(feeling);
            bubble.Sit(rightSeat, scale, screen, isBeside, right.Puppy.Headroom);
        }

        public void Greet(Box switcher, Screen screen, List<AppWindow> open, Theme theme)
        {
            this.theme = theme;
            shown = open;
            idle.Note(open.Select(w => (w.Handle.ToInt64(), WindowList.UseMark(w.Handle))), Hours);
            if (settings.Closet.Count(Closet.Today) is List<Wardrobe.Item> opened) { news = opened.LastOrDefault() ?? news; settings.Save(false); }
            Dress();
            talk.Start();
            var windows = open.Count;
            var now = Now;
            var battery = settings.Closet.Cares ? Native.Battery : null;
            var told = batteryWatch.Note(battery);
            if (told != BatteryNews.None) batteryNews = (told, battery!.Value.percent);
            resting = Moods.OnSummon(windows, previousWindows, lastSummon is double last ? now - last : (double?)null, DateTime.Now.Hour, BatteryWatch.IsWeak(battery));
            previousWindows = windows;
            lastSummon = now;
            moves.Clear();
            isOut = true;
            Show(resting);
            Follow(switcher, screen, null);
            if (resting == Mood.Happy) { right.Puppy.Hop(0); left.Puppy.Hop(0); }
            ScheduleSleep();
        }

        public void Follow(Box switcher, Screen screen, Box? picker)
        {
            if (!isOut) return;
            // the taskbar may be on a side
            var home = PuppyLayout.Fit(switcher, new Box(screen.Area.X, screen.Full.Y, screen.Area.Width, screen.Full.Height), 24, Math.Max(right.Puppy.Headroom, left.Puppy.Headroom));
            var layout = picker is Box box ? home.Avoiding(box, switcher, screen.Full.Y) : home;
            right.Sit(layout.Right, layout.Scale, screen);
            (rightSeat, scale, this.screen) = (picker == null ? layout.Right : (Box?)null, layout.Scale, screen);
            isBeside = layout.IsBeside;
            bubble.Sit(rightSeat, scale, screen, isBeside, right.Puppy.Headroom);
            if (layout.Left is Box seat) left.Sit(seat, layout.Scale, screen); else left.Leave();
        }

        public void SelectionMoved(int direction)
        {
            if (!isOut) return;
            moves.Add(Now);
            moves = Moods.RecentMoves(moves, Now);
            var feeling = Moods.OnMove(moves);
            Show(feeling);
            if (feeling == Mood.Playful) { right.Puppy.Hop(direction); left.Puppy.Hop(direction); }
            Schedule(resting, Moods.PlayDuration);
        }

        /// <summary>The switcher heard the click that keeps it open.</summary>
        public void Cheer(Mood feeling = Mood.Playful)
        {
            if (!isOut) return;
            Show(feeling);
            right.Puppy.Hop(0);
            left.Puppy.Hop(0);
            Schedule(resting, Moods.PlayDuration);
        }

        public void Dismiss()
        {
            isOut = false;
            mood.Stop();
            talk.Stop();
            thanks.Stop();
            bubble.Dismiss();
            right.Leave();
            left.Leave();
        }

        private void Show(Mood feeling) { right.Puppy.Show(feeling); left.Puppy.Show(feeling); }
        private void Schedule(Mood feeling, double seconds) { next = feeling; mood.Stop(); mood.Interval = TimeSpan.FromSeconds(seconds); mood.Start(); }
    }

    internal sealed class PuppyWindow : Overlay
    {
        public readonly PuppyView Puppy;
        private readonly DispatcherTimer jump = new DispatcherTimer(DispatcherPriority.Render) { Interval = TimeSpan.FromMilliseconds(16) };
        private Box from, seat;
        private DateTime started;

        public PuppyWindow(Window above, bool mirrored) : base(true, true, above)
        {
            Background = Brushes.Transparent;
            Puppy = new PuppyView(mirrored);
            Content = new Viewbox { Child = Puppy, Stretch = Stretch.Uniform };
            jump.Tick += (s, e) =>
            {
                var share = Math.Min(1, (DateTime.UtcNow - started).TotalSeconds / 0.28);
                var eased = share * share * (3 - 2 * share);
                PlaceAt(seat.MoveTo(from.X + (seat.X - from.X) * eased, from.Y + (seat.Y - from.Y) * eased), Screen);
                if (share >= 1) jump.Stop();
            };
        }

        public void Sit(Box next, double scale, Screen screen)
        {
            if (IsVisible && next.Equals(seat)) return;
            jump.Stop();
            var jumps = IsVisible && SystemParameters.ClientAreaAnimation;
            seat = next;
            if (!jumps) { PlaceAt(next, screen); Show(); PlaceAt(next, screen); return; }
            from = Place;
            started = DateTime.UtcNow;
            Puppy.Hop(next.X > from.X ? 1 : -1);
            jump.Start();
        }

        public void Leave()
        {
            jump.Stop();
            if (!IsVisible) return;
            Hide();
            Puppy.Reset();
        }
    }
}
