using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Linq;
using System.Text;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Media.Imaging;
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
        private readonly Ellipse newsDot = new Ellipse { Width = 9, Height = 9, Fill = Theme.Solid(Theme.Rgb(0xE8458B)), Margin = new Thickness(8, 2, 0, 0), VerticalAlignment = VerticalAlignment.Center };
        private int tab, cards, treats, side = 1;
        private int shelf;
        private readonly Image logo = new Image { Width = 42, Height = 42, Margin = new Thickness(0, 0, 12, 0) };
        private readonly PuppyView model = new PuppyView(false);
        private KeyAction? recording;

        public SettingsWindow(Settings settings, KeyMachine machine, Updater updater)
        {
            this.updater = updater;
            this.settings = settings;
            this.machine = machine;
            Title = "AmysTab";
            ShowPet();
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
            _ = updater.Refresh();
        }

        public void CheckUpdates() { Open(4); _ = updater.Check(true); }

        /// <summary>A newer version shows on top of every page; one click installs it.</summary>
        private void ShowNews()
        {
            updateStatus.Text = updater.Available != null ? "Có bản mới rồi, bấm Cập nhật ngay ở trên nhé." : updater.Status.Length > 0 ? updater.Status : "Bấm nút bên cạnh để xem có bản mới không.";
            newsDot.Visibility = updater.Available == null ? Visibility.Collapsed : Visibility.Visible;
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
            name.Children.Add(logo);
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
            DressPuppy();
            puppy.Show(Mood.Happy);
            side.Children.Add(bottom);
            var list = new StackPanel();
            var names = new[] { ("🎨", "Giao diện"), ("⌨️", "Phím tắt"), ("⚙️", "Tổng quát"), ("🙈", "Ngoại lệ"), ("🎁", "Cập nhật"), ("🐶", Wardrobe.Shared.Text("page")) };
            for (var i = 0; i < names.Length; i++)
            {
                var index = i;
                var row = Ui.Round(9);
                row.Padding = new Thickness(10, 8, 10, 8);
                row.Margin = new Thickness(0, 0, 0, 4);
                row.Cursor = Cursors.Hand;
                row.Child = new StackPanel { Orientation = Orientation.Horizontal, Children = { new TextBlock { Text = names[i].Item1, FontSize = 16, Width = 30, FontFamily = new FontFamily("Segoe UI Emoji") }, Ui.Text(names[i].Item2, 15, inkBrush) } };
                if (i == 4) ((Panel)row.Child).Children.Add(newsDot);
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
            if (tab == 0) LookPage(); else if (tab == 1) KeysPage(); else if (tab == 2) GeneralPage(); else if (tab == 3) HiddenPage(); else if (tab == 4) UpdatePage(); else PuppiesPage();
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
            var scale = new[] { 0.74, 0.86, 1, 0.86 }[(int)settings.Size];
            var names = new[] { "Hình thu nhỏ", "Biểu tượng ứng dụng", "Tiêu đề" };
            for (var i = 0; i < 3; i++)
            {
                var style = (TileStyle)i;
                styles.ColumnDefinitions.Add(new ColumnDefinition());
                var picture = Ui.Round(12, theme.Background(), settings.Style == style ? accent : line, 3);
                picture.Height = 124;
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
            var colorNames = new[] { "Mặc định", Wardrobe.Shared.Text("purple"), "Pastel", "Nửa đêm", "Pastel đổi màu" };
            dots.Children.Add(new TextBlock { Text = colorNames[(int)settings.Colors], Foreground = soft, FontSize = 14, VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(0, 0, 8, 0) });
            foreach (Colors colors in Enum.GetValues(typeof(Colors)))
            {
                var ring = new Border { Width = 34, Height = 34, CornerRadius = new CornerRadius(17), BorderThickness = new Thickness(settings.Colors == colors ? 2.5 : 0), BorderBrush = accent, Margin = new Thickness(3, 0, 0, 0), Cursor = Cursors.Hand, Background = Brushes.Transparent, ToolTip = colorNames[(int)colors] };
                ring.Child = new Ellipse { Width = 24, Height = 24, Fill = Theme.Swatch(colors), Stroke = line, StrokeThickness = 1 };
                ring.MouseLeftButtonDown += (s, e) => Change(() => settings.Colors = colors);
                dots.Children.Add(ring);
            }
            Card(Row("Chủ đề", Choice(new[] { "Sáng", "Tối", "Theo máy" }, (int)settings.Appearance, i => settings.Appearance = (Appearance)i)), Row("Bộ màu", dots), Row(Wardrobe.Shared.Text("showAny"), Toggle(settings.Puppies, on => settings.Puppies = on)));
            Card(Row("Xem trước cửa sổ đang chọn", Toggle(settings.Preview, on => settings.Preview = on)), Row("Gom cửa sổ chia đôi thành nhóm", Toggle(settings.Groups, on => settings.Groups = on)));
        }

        private static UIElement StylePicture(TileStyle style, Theme theme)
        {
            var panel = Ui.Round(9, Theme.Solid(Theme.Fade(System.Windows.Media.Colors.White, theme.IsDark ? 0.12 : 0.72)));
            panel.VerticalAlignment = VerticalAlignment.Center;
            panel.HorizontalAlignment = HorizontalAlignment.Center;
            panel.Padding = new Thickness(7);
            var inside = new StackPanel { Orientation = style == TileStyle.Titles ? Orientation.Vertical : Orientation.Horizontal };
            var apps = new[] { (0x3D8BFF, "\uE774", "Trình duyệt"), (0xF4558F, "\uEC4F", "Nghe nhạc"), (0xF59A23, "\uE8D5", "Thư mục") };
            for (var i = 0; i < 3; i++)
            {
                if (style == TileStyle.Thumbnails && i == 2) break;
                var on = i == 1;
                var (tint, glyph, name) = apps[i];
                var cell = Ui.Round(8, on ? Theme.Solid(Theme.Fade(theme.Accent, 0.28)) : null, on ? Theme.Solid(theme.Accent) : Brushes.Transparent, 2);
                cell.Padding = new Thickness(5);
                if (style == TileStyle.Icons) cell.Child = AppIcon(tint, glyph, 38);
                else
                {
                    var small = style == TileStyle.Thumbnails;
                    var title = Ui.Text(small ? i == 0 ? "Web" : "Nhạc" : name, small ? 9.5 : 12, theme.Text, FontWeights.SemiBold);
                    title.Margin = new Thickness(5, 0, 0, 0);
                    var head = new StackPanel { Orientation = Orientation.Horizontal, Children = { AppIcon(tint, glyph, small ? 13 : 18), title } };
                    if (small) cell.Child = new StackPanel { Children = { head, WindowPicture(tint, glyph, i == 0) } };
                    else { head.Width = 118; cell.Child = head; }
                }
                inside.Children.Add(cell);
            }
            panel.Child = inside;
            return panel;
        }

        private static Border AppIcon(int tint, string glyph, double size)
        {
            var icon = Ui.Round(size * 0.27, Theme.Solid(Theme.Rgb(tint)));
            icon.Width = icon.Height = size;
            icon.Child = new TextBlock { Text = glyph, FontFamily = new FontFamily("Segoe MDL2 Assets"), FontSize = size * 0.55, Foreground = Brushes.White, HorizontalAlignment = HorizontalAlignment.Center, VerticalAlignment = VerticalAlignment.Center };
            return icon;
        }

        /// <summary>What a small picture of a window looks like: a page of text, or a player with its cover.</summary>
        private static Border WindowPicture(int tint, string glyph, bool isPage)
        {
            Border Bar(double width, double height, Brush brush, double top) => new Border { Width = width, Height = height, CornerRadius = new CornerRadius(height / 2), Background = brush, HorizontalAlignment = HorizontalAlignment.Left, Margin = new Thickness(0, top, 0, 0) };
            var gray = Theme.Solid(Theme.Rgb(0xC3C7D3));
            var color = Theme.Solid(Theme.Rgb(tint));
            var content = new StackPanel { Margin = new Thickness(6, 5, 6, 0) };
            if (isPage) foreach (var bar in new[] { Bar(30, 5, color, 0), Bar(46, 3, gray, 5), Bar(40, 3, gray, 3), Bar(44, 3, gray, 3), Bar(26, 3, gray, 3) }) content.Children.Add(bar);
            else
            {
                content.Children.Add(new StackPanel { Orientation = Orientation.Horizontal, Children = { AppIcon(tint, glyph, 22), new StackPanel { Margin = new Thickness(5, 3, 0, 0), Children = { Bar(19, 4, gray, 0), Bar(13, 3, gray, 4) } } } });
                content.Children.Add(new Grid { Margin = new Thickness(0, 5, 0, 0), Children = { Bar(46, 3, gray, 0), Bar(27, 3, color, 0) } });
            }
            var window = Ui.Round(4, Brushes.White, Theme.Solid(Theme.Fade(ink, 0.18)), 1);
            window.Width = 60;
            window.Height = 46;
            window.Margin = new Thickness(0, 4, 0, 0);
            window.Child = content;
            return window;
        }

        private void KeysPage()
        {
            Heading("Phím tắt", "Bấm vào ô rồi nhấn phím bạn muốn. Esc để bỏ qua, chuột phải để xoá phím.");
            page.Children.Add(message);
            if (settings.IsFirstRun) message.Text = "Xong rồi! Nhấn Win + Tab để mở AmysTab. Muốn phím khác thì đổi ở dưới.";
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
                Shortcuts.Problem.NeedsModifier => $"“{KeyText(hotkey)}” cần đi kèm Alt, Ctrl hoặc Win, ví dụ Win + Tab.",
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
            if (Setup.IsInstalled) Card(Row("Gỡ app, trả lại Win + Tab của Windows", Button("Gỡ AmysTab", Setup.AskToUninstall)));
            page.Children.Add(new TextBlock { Text = "Làm bởi Amys 💜  Dựa trên AltTab của Louis Pontoise và những người đóng góp. Giấy phép GPL-3.0.", FontSize = 12.5, Foreground = soft, TextWrapping = TextWrapping.Wrap, Margin = new Thickness(4, 4, 0, 0) });
        }

        private void UpdatePage()
        {
            Heading("Cập nhật", "Không cần tải lại từ trang web, bấm ở đây là đủ.");
            (updateStatus.Parent as Panel)?.Children.Remove(updateStatus);
            var row = new DockPanel { MinHeight = 76 };
            var check = Ui.Round(17, accent);
            check.Padding = new Thickness(18, 8, 18, 9);
            check.VerticalAlignment = VerticalAlignment.Center;
            check.Cursor = Cursors.Hand;
            check.Child = Ui.Text("Kiểm tra cập nhật", 14.5, Brushes.White, FontWeights.Bold);
            check.MouseLeftButtonUp += async (s, e) => await updater.Check(true);
            DockPanel.SetDock(check, Dock.Right);
            row.Children.Add(check);
            updateStatus.TextWrapping = TextWrapping.Wrap;
            row.Children.Add(new StackPanel { VerticalAlignment = VerticalAlignment.Center, Children = { Ui.Text("Bạn đang dùng bản " + Updater.Current.ToString(3), 16, inkBrush, FontWeights.SemiBold), updateStatus } });
            Card(row);
            Card(Row("Tự báo khi có bản mới", Toggle(settings.ChecksUpdates, on => settings.ChecksUpdates = on)));
            Card(Step("1", "Có bản mới thì app báo ở góc màn hình và ở đầu cửa sổ này."), Step("2", "Bấm Cập nhật ngay."), Step("3", "Đợi vài giây, app tự cài rồi mở lại. Cài đặt của bạn giữ nguyên."));
        }

        private void ShowPet() => Icon = logo.Source = Theme.Image(Theme.OfPet("logo.png"));
        private void DressPuppy() => puppy.Wear(settings.Closet.Outfit(0, Closet.Today), settings.Closet.TurnedSlots(0));

        /// <summary>The seal came to Windows' emoji later than the dog and the cat.</summary>
        private static bool HasSealEmoji => new Typeface("Segoe UI Emoji").TryGetGlyphTypeface(out var glyphs) && glyphs.CharacterToGlyphMap.ContainsKey(0x1F9AD);

        private void PuppiesPage()
        {
            var texts = Wardrobe.Shared;
            var closet = settings.Closet;
            var outfit = closet.Outfit(side, Closet.Today);
            Heading(texts.Text("page"), texts.Text("about"));
            var pets = Choice(new[] { "🐶  " + texts.Text("dogs"), "🐱  " + texts.Text("cats"), (HasSealEmoji ? "🦭  " : "") + texts.Text("seals"), "🐰  " + texts.Text("rabbits"), "🐹  " + texts.Text("hamsters") }, (int)settings.Pet, i => { settings.Pet = (Pet)i; ShowPet(); DressPuppy(); });
            pets.HorizontalAlignment = HorizontalAlignment.Left;
            pets.Margin = new Thickness(0, 0, 0, 12);
            page.Children.Add(pets);
            Card(PuppyStory(outfit), Items(outfit));
            Card(Row(texts.Text("tray"), Choice(new[] { texts.Text("left"), texts.Text("right"), texts.Text("plain") }, settings.TrayPet == 1 ? 0 : settings.TrayPet == 0 ? 1 : 2, i => settings.TrayPet = i == 2 ? -1 : 1 - i)), Row(texts.Text("holidays"), Toggle(closet.Holidays, on => { closet.Holidays = on; DressPuppy(); })),
                Row(texts.Text("nights"), Toggle(closet.Nights, on => { closet.Nights = on; DressPuppy(); })), Row(texts.Text("cares"), Toggle(closet.Cares, on => closet.Cares = on)), Row(texts.Text("tidies"), Toggle(closet.Tidies, on => closet.Tidies = on)));
            page.Children.Add(new TextBlock { Text = texts.Text("caresAbout") + " " + texts.Text("tidiesAbout"), FontSize = 13, Foreground = soft, TextWrapping = TextWrapping.Wrap, Margin = new Thickness(4, 0, 4, 0) });
        }

        private void Dress(System.Action change) { Change(() => { change(); DressPuppy(); }); model.Hop(0); }

        private UIElement PuppyStory(string[] outfit)
        {
            var texts = Wardrobe.Shared;
            var closet = settings.Closet;
            model.Wear(outfit, closet.TurnedSlots(side), closet.Name(side));
            model.Show(Mood.Happy);
            if (model.Parent is Viewbox old) old.Child = null;
            var row = new DockPanel { Margin = new Thickness(0, 6, 0, 8) };
            row.Children.Add(new Viewbox { Child = model, Height = 184, Margin = new Thickness(6, 0, 20, 0) });
            var today = Math.Max(1, closet.Days);
            var specials = texts.Specials;
            var open = specials.Count(i => closet.IsUnlocked(i.Day));
            var next = specials.FirstOrDefault(i => !closet.IsUnlocked(i.Day));
            TextBlock Line(string text) => new TextBlock { Text = text, FontSize = 13.5, Foreground = soft, TextWrapping = TextWrapping.Wrap, Margin = new Thickness(0, 4, 0, 0) };
            var bar = Ui.Round(4, control);
            bar.Height = 8;
            bar.Width = 280;
            bar.HorizontalAlignment = HorizontalAlignment.Left;
            bar.Margin = new Thickness(0, 9, 0, 3);
            var done = Ui.Round(4, new LinearGradientBrush(purple, Theme.Rgb(0xE879AE), 0));
            done.Width = 280.0 * open / specials.Count;
            done.HorizontalAlignment = HorizontalAlignment.Left;
            bar.Child = done;
            var name = new TextBox { Text = closet.Name(side), MaxLength = Closet.LongestName, FontSize = 17, FontWeight = FontWeights.Bold, Foreground = inkBrush, CaretBrush = inkBrush, BorderThickness = new Thickness(0), Background = Brushes.Transparent };
            var hint = Ui.Text(texts.Text("name"), 17, soft);
            hint.IsHitTestVisible = false;
            hint.Margin = new Thickness(3, 0, 0, 0);
            hint.Visibility = name.Text.Length == 0 ? Visibility.Visible : Visibility.Collapsed;
            name.TextChanged += (s, e) =>
            {
                hint.Visibility = name.Text.Length == 0 ? Visibility.Visible : Visibility.Collapsed;
                closet.Rename(side, name.Text);
                settings.Save(false);
                model.Wear(outfit, closet.TurnedSlots(side), closet.Name(side));
            };
            var named = Ui.Round(8, control);
            named.Padding = new Thickness(8, 4, 8, 5);
            named.Width = 280;
            named.HorizontalAlignment = HorizontalAlignment.Left;
            named.Child = new Grid { Children = { hint, name } };
            var about = new StackPanel { VerticalAlignment = VerticalAlignment.Center, Children = { named, Line(texts.Level(today) + " · " + texts.Text("days", today, $"{open}/{specials.Count}")), bar, Line(next == null ? texts.Text("all") : texts.Text("next", next.Name, next.Day)) } };
            if (closet.Holiday(side, Closet.Today) != null) about.Children.Add(Line(texts.Text("holidayNow")));
            else if (closet.IsInPajamas(side, Closet.Today)) about.Children.Add(Line(texts.Text("nightNow")));
            var bare = Button(texts.Text("bare"), () => Dress(() => closet.TakeAllOff(side, Closet.Today)));
            var show = Button(texts.Text("show"), ShowCard);
            bare.Margin = show.Margin = new Thickness(8, 0, 0, 0);
            about.Children.Add(new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(0, 12, 0, 0), Children = { Choice(new[] { texts.Text("left"), texts.Text("right") }, 1 - side, i => side = 1 - i), bare, show } });
            var turners = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(0, 8, 0, 0) };
            foreach (var slot in new[] { Slot.Toy, Slot.Back }.Where(s => outfit.Any(o => texts.Find(o) is Wardrobe.Item item && item.Slot == s && item.Turns)))
            {
                var turn = Button(texts.Text("turn" + slot.ToString().ToLowerInvariant()), () => Dress(() => closet.Turn(side, slot)));
                turn.Margin = new Thickness(0, 0, 8, 0);
                turners.Children.Add(turn);
            }
            about.Children.Add(turners);
            row.Children.Add(about);
            return row;
        }

        /// <summary>The card with both pets, and what can be done with it.</summary>
        private void ShowCard()
        {
            var texts = Wardrobe.Shared;
            var scenes = CardScenes.Shared.Scenes;
            BitmapSource card = null!;
            var picture = new Image { Width = 340 };
            var choices = new System.Windows.Controls.Primitives.UniformGrid { Columns = 6, Margin = new Thickness(-3, 9, -3, 0), Width = 346 };
            void Choose(int index)
            {
                picture.Source = card = PetCard.Draw(settings.Closet, scenes[index]);
                for (var i = 0; i < choices.Children.Count; i++) ((Border)choices.Children[i]).BorderBrush = i == index ? accent : Brushes.Transparent;
            }
            for (var i = 0; i < scenes.Count; i++)
            {
                var index = i;
                var choice = new Border { Height = 50, Margin = new Thickness(2), CornerRadius = new CornerRadius(10), BorderThickness = new Thickness(3), Cursor = Cursors.Hand, ToolTip = scenes[i].Name, Background = new ImageBrush(PetCard.Thumbnail(scenes[i], 108)) { Stretch = Stretch.UniformToFill } };
                choice.MouseLeftButtonUp += (s, e) => Choose(index);
                choices.Children.Add(choice);
            }
            Choose(settings.Closet.Days % scenes.Count);
            RenderOptions.SetBitmapScalingMode(picture, BitmapScalingMode.HighQuality);
            var dialog = new Window { Title = texts.Text("show"), Owner = this, Icon = Icon, SizeToContent = SizeToContent.WidthAndHeight, ResizeMode = ResizeMode.NoResize, WindowStartupLocation = WindowStartupLocation.CenterOwner, Background = Brushes.White, FontFamily = FontFamily };
            var copy = Button(texts.Text("cardCopy"), () => { try { Clipboard.SetImage(card); dialog.Close(); } catch (System.Runtime.InteropServices.COMException) { System.Media.SystemSounds.Beep.Play(); } });
            var save = Button(texts.Text("cardSave"), () =>
            {
                var ask = new Microsoft.Win32.SaveFileDialog { FileName = PetCard.FileName(settings.Closet), Filter = "PNG|*.png" };
                if (ask.ShowDialog(dialog) != true) return;
                try { PetCard.Save(card, ask.FileName); dialog.Close(); } catch (Exception e) when (e is System.IO.IOException || e is UnauthorizedAccessException) { MessageBox.Show(dialog, e.Message, "AmysTab"); }
            });
            save.Margin = new Thickness(8, 0, 0, 0);
            var buttons = new StackPanel { Orientation = Orientation.Horizontal, HorizontalAlignment = HorizontalAlignment.Center, Margin = new Thickness(0, 12, 0, 0), Children = { copy, save } };
            dialog.Content = new StackPanel { Margin = new Thickness(16), Children = { picture, choices, buttons } };
            dialog.ShowDialog();
        }

        private UIElement Items(string[] outfit)
        {
            var texts = Wardrobe.Shared;
            var closet = settings.Closet;
            // the full sets come first
            var tabsRow = Choice(Enum.GetNames(typeof(Slot)).Prepend("set").Select(s => texts.Text(s.ToLowerInvariant())).ToArray(), shelf, i => shelf = i);
            var stack = new StackPanel { Margin = new Thickness(0, 10, 0, 6), Children = { new Viewbox { Child = tabsRow, StretchDirection = StretchDirection.DownOnly } } };
            var fur = outfit.Where(o => texts.Find(o)?.Slot == Slot.Fur).ToArray();
            foreach (var (title, pieces) in texts.Shelves(shelf == 0 ? (Slot?)null : (Slot)(shelf - 1)))
            {
                var heading = Ui.Text(title, 13.5, inkBrush, FontWeights.SemiBold);
                heading.Margin = new Thickness(5, 14, 0, 4);
                var grid = new WrapPanel();
                foreach (var piece in pieces) grid.Children.Add(Cell(piece, outfit, fur));
                stack.Children.Add(heading);
                stack.Children.Add(grid);
            }
            return stack;
        }

        private UIElement Cell(Wardrobe.Piece piece, string[] outfit, string[] fur)
        {
            var texts = Wardrobe.Shared;
            var closet = settings.Closet;
            bool isOpen = closet.IsUnlocked(piece.Day), isWorn = piece.Items.All(outfit.Contains);
            var dog = new PuppyView(false, false);
            dog.Wear(piece.Items.Any(i => texts.Find(i)?.Slot == Slot.Fur) ? piece.Items : fur.Concat(piece.Items).ToArray());
            dog.Show(Mood.Happy);
            // a shadow over that many shapes is slow to scroll, one picture is not
            dog.CacheMode = new BitmapCache(VisualTreeHelper.GetDpi(this).PixelsPerDip);
            var name = Ui.Text(isOpen ? piece.Name : "🔒 " + texts.Text("day", piece.Day), 11.5, isOpen ? inkBrush : soft, FontWeights.Medium);
            name.HorizontalAlignment = HorizontalAlignment.Center;
            var cell = Ui.Round(12, Theme.Solid(isWorn ? Theme.Fade(purple, 0.2) : Theme.Fade(System.Windows.Media.Colors.White, 0.6)), isWorn ? accent : Brushes.Transparent, 2.5);
            cell.Width = 94;
            cell.Height = 114;
            cell.Margin = new Thickness(3);
            cell.ToolTip = isOpen ? piece.Name : piece.Name + " · " + texts.Text("day", piece.Day);
            cell.Child = new DockPanel { LastChildFill = true, Children = { Docked(name), new Viewbox { Child = dog, Opacity = isOpen ? 1 : 0.35 } } };
            if (isOpen) { cell.Cursor = Cursors.Hand; cell.MouseLeftButtonDown += (s, e) => Dress(() => closet.Toggle(side, piece.Items, Closet.Today)); }
            return cell;
        }

        private static UIElement Docked(UIElement element) { DockPanel.SetDock(element, Dock.Bottom); return element; }

        private static UIElement Step(string number, string text)
        {
            var row = new DockPanel { MinHeight = 44 };
            var badge = Ui.Round(12, accent);
            badge.Width = badge.Height = 24;
            badge.Margin = new Thickness(0, 0, 12, 0);
            badge.VerticalAlignment = VerticalAlignment.Center;
            var digit = Ui.Text(number, 13, Brushes.White, FontWeights.Bold);
            digit.HorizontalAlignment = HorizontalAlignment.Center;
            badge.Child = digit;
            row.Children.Add(badge);
            row.Children.Add(new TextBlock { Text = text, FontSize = 14.5, Foreground = inkBrush, TextWrapping = TextWrapping.Wrap, VerticalAlignment = VerticalAlignment.Center });
            return row;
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
