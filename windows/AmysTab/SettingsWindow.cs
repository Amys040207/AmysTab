using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Linq;
using System.Text;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Shapes;
using System.Windows.Threading;
using AmysTab.Core;

namespace AmysTab
{
    internal sealed class SettingsWindow : Window
    {
        private static readonly Color ink = Theme.Rgb(0x2B2440), purple = Theme.Rgb(0x8B7CF8);
        private static readonly Brush inkBrush = Theme.Solid(ink), soft = Theme.Solid(Theme.Rgb(0x7A6B9E)), accent = Theme.Solid(purple), line = Theme.Solid(Theme.Fade(ink, 0.08)), control = Theme.Solid(Theme.Fade(ink, 0.09));
        private static readonly int[] cardColors = { 0xECE8FC, 0xFBE8EE, 0xE4F1FC, 0xE4F6EE, 0xFDF1E4 };
        private static readonly Dictionary<KeyAction, string> keyNames = new Dictionary<KeyAction, string>
        {
            [KeyAction.Open] = "Mở bảng chuyển cửa sổ", [KeyAction.OpenSameApp] = "Chỉ cửa sổ của app đang dùng", [KeyAction.Search] = "Tìm kiếm", [KeyAction.Group] = "Nhóm cửa sổ", [KeyAction.Close] = "Đóng cửa sổ",
            [KeyAction.Minimize] = "Thu nhỏ", [KeyAction.Maximize] = "Phóng to", [KeyAction.Quit] = "Thoát app"
        };
        private readonly Settings settings;
        private readonly KeyMachine machine;
        private readonly Updater updater;
        private readonly StackPanel news = new StackPanel { Margin = new Thickness(24, 20, 24, 0) };
        private readonly TextBlock updateStatus = new TextBlock { FontSize = 13, Foreground = soft, VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(0, 0, 10, 0) };
        private readonly StackPanel page = new StackPanel { Margin = new Thickness(24, 20, 24, 24) };
        private readonly ScrollViewer scroll;
        private readonly List<Border> tabs = new List<Border>();
        private readonly TextBlock message = new TextBlock { FontSize = 13, TextWrapping = TextWrapping.Wrap, Foreground = Theme.Solid(Theme.Rgb(0xD6336C)), Margin = new Thickness(4, 0, 4, 10) };
        private readonly PuppyView puppy = new PuppyView(false);
        private int tab, cards, treats;
        private KeyAction? recording;

        public SettingsWindow(Settings settings, KeyMachine machine, Updater updater)
        {
            this.updater = updater;
            this.settings = settings;
            this.machine = machine;
            Title = "AmysTab";
            Icon = Theme.Image("logo.png");
            Width = 900;
            Height = 640;
            MinWidth = 760;
            MinHeight = 480;
            WindowStartupLocation = WindowStartupLocation.CenterScreen;
            FontFamily = new FontFamily("Segoe UI");
            Foreground = inkBrush;
            UseLayoutRounding = true;
            Background = new LinearGradientBrush(new GradientStopCollection { new GradientStop(Theme.Rgb(0xFDF2F8), 0), new GradientStop(Theme.Rgb(0xF6F3FF), 0.5), new GradientStop(Theme.Rgb(0xEEF6FF), 1) }, 45);
            scroll = new ScrollViewer { Content = new StackPanel { Children = { news, page } }, Focusable = false, VerticalScrollBarVisibility = ScrollBarVisibility.Auto };
            var grid = new Grid { ColumnDefinitions = { new ColumnDefinition { Width = new GridLength(210) }, new ColumnDefinition() } };
            grid.Children.Add(Sidebar());
            Grid.SetColumn(scroll, 1);
            grid.Children.Add(scroll);
            Content = grid;
            updater.Changed += ShowNews;
            Closed += (s, e) => updater.Changed -= ShowNews;
            ShowNews();
            Deactivated += (s, e) => StopRecording();
            // friends set up their own keys first
            Open(settings.IsFirstRun ? 1 : 0);
        }

        /// <summary>A newer version shows on top of every page; one click installs it.</summary>
        private void ShowNews()
        {
            updateStatus.Text = updater.Available == null ? updater.Status : "";
            news.Children.Clear();
            news.Visibility = updater.Available == null ? Visibility.Collapsed : Visibility.Visible;
            if (updater.Available == null) return;
            var row = new DockPanel { MinHeight = 52 };
            var button = Ui.Round(17, Brushes.White);
            button.Padding = new Thickness(18, 7, 18, 8);
            button.VerticalAlignment = VerticalAlignment.Center;
            button.Child = Ui.Text("Cập nhật ngay", 14.5, accent, FontWeights.Bold);
            button.Cursor = Cursors.Hand;
            button.Visibility = updater.IsInstalling ? Visibility.Collapsed : Visibility.Visible;
            button.MouseLeftButtonUp += async (s, e) => await updater.Install();
            DockPanel.SetDock(button, Dock.Right);
            row.Children.Add(button);
            var about = updater.Status.Length > 0 ? updater.Status : "Bấm một cái là app tự tải, tự cài và mở lại.";
            row.Children.Add(new StackPanel { VerticalAlignment = VerticalAlignment.Center, Children = { Ui.Text($"✨ Có bản mới {updater.Available.Version}", 16, Brushes.White, FontWeights.Bold), new TextBlock { Text = about, FontSize = 13, Foreground = Brushes.White, TextWrapping = TextWrapping.Wrap } } });
            var card = Ui.Round(14, new LinearGradientBrush(Theme.Rgb(0x8B7CF8), Theme.Rgb(0xE879AE), 0));
            card.Padding = new Thickness(16, 6, 12, 6);
            card.Child = row;
            news.Children.Add(card);
        }

        // MARK: sidebar

        private UIElement Sidebar()
        {
            var side = new DockPanel { Margin = new Thickness(14, 18, 6, 16) };
            var name = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(6, 0, 0, 18) };
            name.Children.Add(new Image { Source = Theme.Image("logo.png"), Width = 42, Height = 42, Margin = new Thickness(0, 0, 12, 0) });
            name.Children.Add(Ui.Text("AmysTab", 20, inkBrush, FontWeights.SemiBold));
            DockPanel.SetDock(name, Dock.Top);
            side.Children.Add(name);
            var bottom = new Grid { Height = 186, VerticalAlignment = VerticalAlignment.Bottom };
            DockPanel.SetDock(bottom, Dock.Bottom);
            var quit = Button("Thoát AmysTab", () => Application.Current.Shutdown());
            quit.VerticalAlignment = VerticalAlignment.Bottom;
            quit.HorizontalAlignment = HorizontalAlignment.Center;
            bottom.Children.Add(quit);
            var seat = new Viewbox { Child = puppy, Height = 151, VerticalAlignment = VerticalAlignment.Bottom, Margin = new Thickness(0, 0, 0, 20), Cursor = Cursors.Hand };
            puppy.IsHitTestVisible = true;
            seat.MouseLeftButtonDown += (s, e) => Treat();
            bottom.Children.Add(seat);
            puppy.Show(Mood.Happy);
            side.Children.Add(bottom);
            var list = new StackPanel();
            var names = new[] { ("🎨", "Giao diện"), ("⌨️", "Phím tắt"), ("⚙️", "Tổng quát"), ("🙈", "Ngoại lệ") };
            for (var i = 0; i < names.Length; i++)
            {
                var index = i;
                var row = Ui.Round(9);
                row.Padding = new Thickness(10, 8, 10, 8);
                row.Margin = new Thickness(0, 0, 0, 4);
                row.Cursor = Cursors.Hand;
                row.Child = new StackPanel { Orientation = Orientation.Horizontal, Children = { new TextBlock { Text = names[i].Item1, FontSize = 16, Width = 30, FontFamily = new FontFamily("Segoe UI Emoji") }, Ui.Text(names[i].Item2, 15, inkBrush) } };
                row.MouseLeftButtonDown += (s, e) => Open(index);
                tabs.Add(row);
                list.Children.Add(row);
            }
            side.Children.Add(list);
            return side;
        }

        private void Treat()
        {
            var moods = new[] { Mood.Love, Mood.Excited, Mood.Playful, Mood.Curious };
            var mood = moods[treats++ % moods.Length];
            puppy.Show(mood);
            puppy.Hop(treats % 2 == 0 ? 1 : -1);
            var calm = new DispatcherTimer { Interval = TimeSpan.FromSeconds(2.5) };
            var count = treats;
            calm.Tick += (s, e) => { calm.Stop(); if (count == treats) puppy.Show(Mood.Happy); };
            calm.Start();
        }

        // MARK: pages

        private void Open(int index)
        {
            StopRecording();
            tab = index;
            message.Text = "";
            scroll.ScrollToTop();
            Fill();
        }

        private void Fill()
        {
            for (var i = 0; i < tabs.Count; i++) tabs[i].Background = i == tab ? control : Brushes.Transparent;
            page.Children.Clear();
            cards = 0;
            if (tab == 0) LookPage(); else if (tab == 1) KeysPage(); else if (tab == 2) GeneralPage(); else HiddenPage();
        }

        private void Change(System.Action change) { change(); settings.Save(); Fill(); }

        private void Heading(string title, string about)
        {
            page.Children.Add(Ui.Text(title, 22, inkBrush, FontWeights.SemiBold));
            page.Children.Add(new TextBlock { Text = about, FontSize = 13.5, Foreground = soft, TextWrapping = TextWrapping.Wrap, Margin = new Thickness(0, 4, 0, 14) });
        }

        private void LookPage()
        {
            Heading("Giao diện", "Chọn kiểu và màu bạn thích.");
            var styles = new Grid();
            var theme = new Theme(settings.Colors, settings.Appearance);
            var scale = new[] { 0.76, 0.9, 1.05, 0.9 }[(int)settings.Size];
            var names = new[] { "Hình thu nhỏ", "Biểu tượng ứng dụng", "Tiêu đề" };
            for (var i = 0; i < 3; i++)
            {
                var style = (TileStyle)i;
                styles.ColumnDefinitions.Add(new ColumnDefinition());
                var picture = Ui.Round(12, theme.Background(), settings.Style == style ? accent : line, 3);
                picture.Height = 116;
                picture.Child = StylePicture(style, theme);
                picture.Child.RenderTransformOrigin = new Point(0.5, 0.5);
                picture.Child.RenderTransform = new ScaleTransform(scale, scale);
                var cell = new StackPanel { Margin = new Thickness(6), Cursor = Cursors.Hand, Background = Brushes.Transparent, Children = { picture, new TextBlock { Text = names[i], FontSize = 13.5, HorizontalAlignment = HorizontalAlignment.Center, Margin = new Thickness(0, 7, 0, 0), FontWeight = settings.Style == style ? FontWeights.SemiBold : FontWeights.Normal } } };
                cell.MouseLeftButtonDown += (s, e) => Change(() => settings.Style = style);
                Grid.SetColumn(cell, i);
                styles.Children.Add(cell);
            }
            Card(styles, Row("Kích cỡ", Choice(new[] { "Nhỏ", "Vừa", "Lớn", "Tự động" }, (int)settings.Size, i => settings.Size = (TileSize)i)));
            var dots = new StackPanel { Orientation = Orientation.Horizontal };
            var colorNames = new[] { "Mặc định", "Tím cún", "Pastel", "Nửa đêm", "Pastel đổi màu" };
            dots.Children.Add(new TextBlock { Text = colorNames[(int)settings.Colors], Foreground = soft, FontSize = 14, VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(0, 0, 8, 0) });
            foreach (Colors colors in Enum.GetValues(typeof(Colors)))
            {
                var ring = new Border { Width = 34, Height = 34, CornerRadius = new CornerRadius(17), BorderThickness = new Thickness(settings.Colors == colors ? 2.5 : 0), BorderBrush = accent, Margin = new Thickness(3, 0, 0, 0), Cursor = Cursors.Hand, Background = Brushes.Transparent, ToolTip = colorNames[(int)colors] };
                ring.Child = new Ellipse { Width = 24, Height = 24, Fill = Theme.Swatch(colors), Stroke = line, StrokeThickness = 1 };
                ring.MouseLeftButtonDown += (s, e) => Change(() => settings.Colors = colors);
                dots.Children.Add(ring);
            }
            Card(Row("Chủ đề", Choice(new[] { "Sáng", "Tối", "Theo máy" }, (int)settings.Appearance, i => settings.Appearance = (Appearance)i)), Row("Bộ màu", dots), Row("Hiện bé cún", Toggle(settings.Puppies, on => settings.Puppies = on)));
            Card(Row("Xem trước cửa sổ đang chọn", Toggle(settings.Preview, on => settings.Preview = on)), Row("Gom cửa sổ chia đôi thành nhóm", Toggle(settings.Groups, on => settings.Groups = on)));
        }

        private static UIElement StylePicture(TileStyle style, Theme theme)
        {
            var panel = Ui.Round(9, Theme.Solid(Theme.Fade(System.Windows.Media.Colors.White, theme.IsDark ? 0.14 : 0.6)));
            panel.VerticalAlignment = VerticalAlignment.Center;
            panel.HorizontalAlignment = HorizontalAlignment.Center;
            panel.Padding = new Thickness(7);
            var inside = new StackPanel { Orientation = style == TileStyle.Titles ? Orientation.Vertical : Orientation.Horizontal };
            var tints = new[] { 0xCFE6FF, 0xFFD9E8, 0xFFE3C9 };
            for (var i = 0; i < 3; i++)
            {
                if (style == TileStyle.Thumbnails && i == 2) break;
                var on = i == 1;
                var cell = Ui.Round(7, on ? Theme.Solid(Theme.Fade(theme.Accent, 0.3)) : null, on ? Theme.Solid(theme.Accent) : null, on ? 1.5 : 0);
                cell.Padding = new Thickness(on ? 4 : 5.5);
                var tint = Theme.Solid(Theme.Rgb(tints[i]));
                if (style == TileStyle.Thumbnails) cell.Child = new Border { Width = 62, Height = 48, CornerRadius = new CornerRadius(4), Background = Brushes.White, Child = new StackPanel { Children = { new Border { Height = 9, Background = tint, CornerRadius = new CornerRadius(4, 4, 0, 0) }, new Border { Height = 5, Margin = new Thickness(6, 7, 14, 0), Background = tint, CornerRadius = new CornerRadius(2) }, new Border { Height = 5, Margin = new Thickness(6, 5, 26, 0), Background = tint, CornerRadius = new CornerRadius(2) } } } };
                else if (style == TileStyle.Icons) cell.Child = new Border { Width = 32, Height = 32, CornerRadius = new CornerRadius(9), Background = tint, BorderBrush = Brushes.White, BorderThickness = new Thickness(2) };
                else cell.Child = new StackPanel { Orientation = Orientation.Horizontal, Children = { new Border { Width = 12, Height = 12, CornerRadius = new CornerRadius(4), Background = tint }, new Border { Width = 82, Height = 6, CornerRadius = new CornerRadius(3), Background = theme.SecondaryText, Opacity = 0.5, Margin = new Thickness(7, 0, 0, 0) } } };
                inside.Children.Add(cell);
            }
            panel.Child = inside;
            return panel;
        }

        private void KeysPage()
        {
            Heading("Phím tắt", "Bấm vào ô rồi nhấn phím bạn muốn. Esc để bỏ qua, chuột phải để xoá phím.");
            page.Children.Add(message);
            if (settings.IsFirstRun) message.Text = "Xong rồi! Alt + Tab giờ mở AmysTab thay cho bảng của Windows.";
            Card(KeyRow(KeyAction.Open), KeyRow(KeyAction.OpenSameApp));
            page.Children.Add(new TextBlock { Text = "Khi bảng đang mở, vẫn giữ phím mở rồi nhấn:", FontSize = 13.5, Foreground = soft, Margin = new Thickness(4, 0, 0, 8) });
            Card(new[] { KeyAction.Search, KeyAction.Group, KeyAction.Close, KeyAction.Minimize, KeyAction.Maximize, KeyAction.Quit }.Select(KeyRow).ToArray());
            Card(Row("Sau khi nhả phím", Choice(new[] { "Vào cửa sổ", "Giữ bảng", "Tìm kiếm" }, (int)settings.AfterRelease, i => settings.AfterRelease = (AfterRelease)i)));
            var reset = Button("Đặt lại phím mặc định", () => Change(() => { message.Text = ""; foreach (var pair in Shortcuts.Defaults) settings.Shortcuts[pair.Key] = pair.Value; }));
            reset.HorizontalAlignment = HorizontalAlignment.Left;
            page.Children.Add(reset);
        }

        private UIElement KeyRow(KeyAction action)
        {
            var isRecording = recording == action;
            var field = Ui.Round(9, isRecording ? Theme.Solid(Theme.Fade(purple, 0.16)) : Brushes.White, isRecording ? accent : line, isRecording ? 2 : 1);
            field.MinWidth = 150;
            field.Height = 34;
            field.Padding = new Thickness(12, 0, 12, 0);
            field.Cursor = Cursors.Hand;
            field.Child = new TextBlock { Text = isRecording ? "Nhấn phím…" : KeyText(settings.Shortcuts[action]), FontSize = 14, FontWeight = FontWeights.SemiBold, Foreground = isRecording ? accent : inkBrush, HorizontalAlignment = HorizontalAlignment.Center, VerticalAlignment = VerticalAlignment.Center };
            field.MouseLeftButtonDown += (s, e) => { recording = action; message.Text = ""; machine.Record(true); Fill(); };
            field.MouseRightButtonUp += (s, e) =>
            {
                StopRecording();
                if (action == KeyAction.Open) { message.Text = "Phím mở bảng thì phải có, đổi sang phím khác nhé."; return; }
                Change(() => settings.Shortcuts[action] = default);
            };
            return Row(keyNames[action], field);
        }

        /// <summary>The keyboard hook heard the new keys; none means Esc.</summary>
        public void Recorded(Hotkey hotkey)
        {
            if (recording is not KeyAction action) return;
            recording = null;
            if (!hotkey.IsSet) { Fill(); return; }
            var problem = settings.Shortcuts.Check(action, hotkey, out var owner);
            message.Text = problem switch
            {
                Shortcuts.Problem.NeedsModifier => $"“{KeyText(hotkey)}” cần đi kèm Alt, Ctrl hoặc Win, ví dụ Alt + Tab.",
                Shortcuts.Problem.Reserved => $"“{KeyText(hotkey)}” đã dùng để điều khiển bảng, chọn phím khác nhé.",
                Shortcuts.Problem.Taken => $"“{KeyText(hotkey)}” đang dùng cho “{keyNames[owner]}”.",
                _ => ""
            };
            if (problem == Shortcuts.Problem.None) Change(() => settings.Shortcuts[action] = hotkey); else Fill();
        }

        private void StopRecording()
        {
            if (recording == null) return;
            recording = null;
            machine.Record(false);
            Fill();
        }

        public static string KeyText(Hotkey hotkey)
        {
            if (!hotkey.IsSet) return "Chưa đặt";
            var parts = new List<string>();
            foreach (var mod in new[] { Mods.Ctrl, Mods.Alt, Mods.Shift, Mods.Win }) if ((hotkey.Mods & mod) != 0) parts.Add(mod.ToString());
            var name = new StringBuilder(64);
            // the arrows, Home, Delete and so on share codes with the number pad
            var isExtended = hotkey.Key >= 0x21 && hotkey.Key <= 0x2E;
            Native.GetKeyNameText((int)(Native.MapVirtualKey((uint)hotkey.Key, 0) << 16) | (isExtended ? 1 << 24 : 0), name, name.Capacity);
            parts.Add(name.Length > 0 ? name.ToString() : "Phím " + hotkey.Key);
            return string.Join(" + ", parts);
        }

        private void GeneralPage()
        {
            Heading("Tổng quát", "AmysTab nằm ở khay hệ thống, cạnh đồng hồ.");
            Card(Row("Mở cùng Windows", Toggle(Settings.StartsWithWindows, on => Settings.StartsWithWindows = on)));
            (updateStatus.Parent as Panel)?.Children.Remove(updateStatus);
            var check = new StackPanel { Orientation = Orientation.Horizontal, Children = { updateStatus, Button("Kiểm tra ngay", async () => await updater.Check(true)) } };
            Card(Row("Phiên bản " + Updater.Current.ToString(3), check), Row("Tự báo khi có bản mới", Toggle(settings.ChecksUpdates, on => settings.ChecksUpdates = on)));
            if (Setup.IsInstalled) Card(Row("Gỡ app, trả lại Alt + Tab của Windows", Button("Gỡ AmysTab", Setup.AskToUninstall)));
            page.Children.Add(new TextBlock { Text = "Làm bởi Amys 💜  Dựa trên AltTab của Louis Pontoise và những người đóng góp. Giấy phép GPL-3.0.", FontSize = 12.5, Foreground = soft, TextWrapping = TextWrapping.Wrap, Margin = new Thickness(4, 4, 0, 0) });
        }

        private void HiddenPage()
        {
            Heading("Ngoại lệ", "Những app bạn không muốn hiện trong bảng. Mỗi app một dòng.");
            var box = new TextBox { Text = string.Join("\r\n", settings.HiddenAppList), AcceptsReturn = true, FontSize = 14, Height = 190, BorderThickness = new Thickness(0), Background = Brushes.Transparent, VerticalScrollBarVisibility = ScrollBarVisibility.Auto };
            box.LostKeyboardFocus += (s, e) => { settings.HiddenApps = string.Join(",", box.Text.Split('\n').Select(l => l.Trim())); settings.Save(); };
            var frame = Ui.Round(9, Brushes.White, line, 1);
            frame.Padding = new Thickness(8);
            frame.Margin = new Thickness(0, 8, 0, 8);
            frame.Child = box;
            Card(frame);
        }

        // MARK: controls

        private void Card(params UIElement[] rows)
        {
            var stack = new StackPanel();
            for (var i = 0; i < rows.Length; i++)
            {
                if (i > 0) stack.Children.Add(new Border { Height = 1, Background = line });
                stack.Children.Add(rows[i]);
            }
            var card = Ui.Round(14, Theme.Solid(Theme.Rgb(cardColors[(cards++ + tab) % cardColors.Length])), Brushes.White, 1);
            card.Padding = new Thickness(14, 4, 14, 4);
            card.Margin = new Thickness(0, 0, 0, 12);
            card.Child = stack;
            page.Children.Add(card);
        }

        private static UIElement Row(string title, FrameworkElement control)
        {
            var row = new DockPanel { MinHeight = 48, LastChildFill = true };
            control.VerticalAlignment = VerticalAlignment.Center;
            DockPanel.SetDock(control, Dock.Right);
            row.Children.Add(control);
            row.Children.Add(Ui.Text(title, 15, inkBrush));
            return row;
        }

        private FrameworkElement Choice(string[] names, int chosen, Action<int> choose)
        {
            var row = new StackPanel { Orientation = Orientation.Horizontal };
            for (var i = 0; i < names.Length; i++)
            {
                var index = i;
                var cell = Ui.Round(7, i == chosen ? accent : Brushes.Transparent);
                cell.Padding = new Thickness(14, 5, 14, 6);
                cell.Cursor = Cursors.Hand;
                cell.Child = Ui.Text(names[i], 14, i == chosen ? Brushes.White : inkBrush);
                cell.MouseLeftButtonDown += (s, e) => Change(() => choose(index));
                row.Children.Add(cell);
            }
            var frame = Ui.Round(8, control);
            frame.Child = row;
            return frame;
        }

        private FrameworkElement Toggle(bool on, Action<bool> set)
        {
            var knob = new Ellipse { Width = 20, Height = 20, Fill = Brushes.White, HorizontalAlignment = on ? HorizontalAlignment.Right : HorizontalAlignment.Left, Margin = new Thickness(2, 0, 2, 0) };
            var back = Ui.Round(12, on ? accent : Theme.Solid(Theme.Fade(ink, 0.2)));
            back.Width = 44;
            back.Height = 24;
            back.Cursor = Cursors.Hand;
            back.Child = knob;
            back.MouseLeftButtonDown += (s, e) => Change(() => set(!on));
            return back;
        }

        private static Border Button(string text, System.Action click)
        {
            var button = Ui.Round(9, control);
            button.Padding = new Thickness(16, 7, 16, 8);
            button.Cursor = Cursors.Hand;
            button.Child = Ui.Text(text, 14, inkBrush);
            button.MouseLeftButtonUp += (s, e) => click();
            return button;
        }
    }
}
