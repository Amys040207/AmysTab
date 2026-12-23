using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Globalization;
using System.Linq;
using System.Windows;
using System.Windows.Input;
using System.Windows.Media;
using AmysTab.Core;

namespace AmysTab
{
    /// <summary>The second group of the search: apps, folders and files of this computer, with a closer look at the selected one.</summary>
    internal sealed class FileResults : FrameworkElement
    {
        public const double HeaderHeight = 34, Gap = 12;
        private const double Header = 44, Deep = 46, Top = Header + Deep, Row = 42;
        private static readonly string home = Environment.GetFolderPath(Environment.SpecialFolder.UserProfile);
        private static readonly FoundKind?[] filters = { null, FoundKind.App, FoundKind.Document, FoundKind.Image, FoundKind.Video, FoundKind.Folder };
        private static readonly Typeface face = new Typeface("Segoe UI"), medium = new Typeface(new FontFamily("Segoe UI"), FontStyles.Normal, FontWeights.SemiBold, FontStretches.Normal);
        private static readonly Typeface mono = new Typeface("Consolas");
        private readonly Settings settings;
        private readonly List<(Rect place, System.Action act)> buttons = new List<(Rect, System.Action)>();
        private List<FoundItem> items = new List<FoundItem>(), found = new List<FoundItem>();
        private Theme theme = null!;
        private string query = "";
        private FoundKind? kind;
        private double? progress;
        private int first, wheel;
        private Point? pressed;
        private (string path, string? text) glance = ("", null);
        public readonly SearchGroups State = new SearchGroups();
        /// <summary>The selection moved, here or away from here.</summary>
        public event System.Action? Moved;
        public event System.Action? OrderChanged;
        public event Action<FoundItem, bool>? Chosen;
        /// <summary>An answer waits for a second Enter.</summary>
        public event System.Action? Asked;
        private string asked = "";
        /// <summary>`found` is for what is typed now.</summary>
        private bool isAnswered;

        public FileResults(Settings settings)
        {
            this.settings = settings;
            Cursor = Cursors.Arrow;
            QuickActions.Changed += Mix;
            RenderOptions.SetBitmapScalingMode(this, BitmapScalingMode.HighQuality);
        }

        public int Rows = 7;
        public double Tall => Top + Row * Rows + 12;
        public bool OwnsSelection => query.Length > 0 && State.IsInFiles;

        public void Prepare() => FileIndex.Prepare(() => settings.SearchDeep, share => Dispatcher.BeginInvoke(new System.Action(() => { progress = share; InvalidateVisual(); Ask(); })));

        public void Reset(Theme theme)
        {
            this.theme = theme;
            FileIndex.Cancel();
            DeepIndex.Release();
            items = found = new List<FoundItem>();
            asked = "";
            isAnswered = false;
            query = "";
            kind = null;
            glance = ("", null);
            first = 0;
            State.FileCount = 0;
            State.QueryChanged();
        }

        public void QueryChanged(string text, bool hasWindows)
        {
            query = text.Trim();
            if (query.Length == 0) { found = new List<FoundItem>(); kind = null; }
            asked = "";
            isAnswered = false;
            State.FilesFirst = settings.SearchFilesFirst;
            State.HasWindows = hasWindows;
            items = WithAnswers();
            State.FileCount = items.Count;
            State.QueryChanged();
            first = 0;
            Ask();
        }

        /// <summary>An answer needs no files, so it is there at once.</summary>
        private List<FoundItem> WithAnswers()
        {
            if (query.Length == 0 || kind != null) return found;
            var (first, later) = QuickActions.Find(query);
            var all = FileQuery.Merge(found, first, later);
            // alone it would take Enter away from the windows
            if (isAnswered && first.Count == 0 && (all.Count > 0 || !State.HasWindows) && QuickAnswers.Shared.WebSearch(query) is QuickAnswer web) all.Add(new FoundItem { Path = "", Name = web.Title, Kind = FoundKind.Other, Answer = web });
            return all;
        }

        private void Mix()
        {
            if (query.Length == 0) return;
            items = WithAnswers();
            State.FileCount = items.Count;
            State.Settle();
            Show();
        }

        private void Ask()
        {
            if (query.Length == 0) { FileIndex.Cancel(); return; }
            Ask(query, QuickAnswers.Shared.WithoutVerb(query));
        }

        private void Ask(string words, string? otherwise) => FileIndex.Ask(words, kind, settings.SearchDeep, answer =>
        {
            if (answer.Count == 0 && otherwise != null) { Ask(otherwise, null); return; }
            found = answer;
            isAnswered = true;
            Mix();
        });

        private void Show()
        {
            first = Math.Max(0, Math.Min(Math.Max(Math.Min(first, State.Selected), State.Selected - Rows + 1), Math.Max(0, items.Count - Rows)));
            InvalidateVisual();
            Moved?.Invoke();
        }

        public bool Move(bool down, bool leavesWindows) { if (!State.Move(down, leavesWindows, Rows - 1)) return false; Show(); return true; }
        public void ChangeGroup() { if (State.HasWindows && State.FileCount > 0) { State.Choose(State.IsInFiles ? (int?)null : State.Selected); Show(); } }
        public void LeaveFiles() { if (State.IsInFiles) { State.Choose(null); Show(); } }
        public void Open(bool reveal)
        {
            if (State.Selected >= items.Count) return;
            var item = items[State.Selected];
            if (item.Answer is QuickAnswer answer && answer.AsksTwice && asked != answer.Command) { asked = answer.Command; InvalidateVisual(); Asked?.Invoke(); return; }
            Chosen?.Invoke(item, reveal);
        }

        public void ToggleDeep()
        {
            settings.SearchDeep = !settings.SearchDeep;
            settings.Save();
            FileIndex.Expire();
            Prepare();
            first = 0;
            InvalidateVisual();
            Ask();
        }

        public void PutFirst(bool files)
        {
            settings.SearchFilesFirst = State.FilesFirst = files;
            settings.Save();
            State.QueryChanged();
            OrderChanged?.Invoke();
        }

        private void Choose(FoundKind? next) { kind = next; first = 0; State.Choose(0); InvalidateVisual(); Ask(); }

        public static void Start(FoundItem item, bool reveal)
        {
            if (item.Answer != null) { QuickActions.Perform(item.Answer); return; }
            try
            {
                if (item.Path.StartsWith(FileIndex.Apps, StringComparison.Ordinal)) Process.Start("explorer.exe", item.Path);
                else if (reveal) Process.Start("explorer.exe", $"/select,\"{item.Path}\"");
                else Process.Start(new ProcessStartInfo(item.Path) { UseShellExecute = true });
            }
            // no app opens this kind of file: Windows' own question was declined, or the file is gone
            catch (Exception e) when (e is System.ComponentModel.Win32Exception || e is System.IO.FileNotFoundException) { }
        }

        // MARK: mouse

        protected override HitTestResult HitTestCore(PointHitTestParameters p) => new PointHitTestResult(this, p.HitPoint);
        private int? RowAt(Point at) { var row = (int)Math.Floor((at.Y - Top) / Row); return at.Y >= Top && at.X >= 8 && at.X < 8 + ListWidth && row < Rows && first + row < items.Count ? first + row : (int?)null; }
        private double ListWidth => Math.Round(ActualWidth * 0.46);

        protected override void OnMouseMove(MouseEventArgs e)
        {
            if (RowAt(e.GetPosition(this)) is int row && !(State.IsInFiles && State.Selected == row)) { State.Choose(row); Show(); }
        }

        protected override void OnMouseLeftButtonDown(MouseButtonEventArgs e) { pressed = e.GetPosition(this); e.Handled = true; }

        protected override void OnMouseLeftButtonUp(MouseButtonEventArgs e)
        {
            e.Handled = true;
            if (pressed is not Point from) return;
            pressed = null;
            var at = e.GetPosition(this);
            var button = buttons.LastOrDefault(b => b.place.Contains(at) && b.place.Contains(from));
            if (button.act != null) button.act();
            else if (RowAt(at) is int row && RowAt(from) == row) { State.Choose(row); Open(false); }
        }

        protected override void OnMouseWheel(MouseWheelEventArgs e)
        {
            e.Handled = true;
            wheel -= e.Delta;
            var rows = wheel / 60;
            wheel -= rows * 60;
            first = Math.Max(0, Math.Min(first + rows, items.Count - Rows));
            InvalidateVisual();
        }

        // MARK: drawing

        private FormattedText Write(string text, double size, Brush color, double width, bool isBold = false, TextAlignment alignment = TextAlignment.Left) =>
            new FormattedText(text, CultureInfo.CurrentUICulture, FlowDirection.LeftToRight, isBold ? medium : face, size, color, VisualTreeHelper.GetDpi(this).PixelsPerDip)
            { MaxTextWidth = Math.Max(1, width), MaxLineCount = 1, Trimming = TextTrimming.CharacterEllipsis, TextAlignment = alignment };

        private FormattedText Write(Snippet snippet, double size, double width, int lines, TextAlignment alignment = TextAlignment.Left)
        {
            var text = Write(snippet.Before + snippet.Match + snippet.After, size, theme.SecondaryText, width, false, alignment);
            text.MaxLineCount = lines;
            text.SetFontWeight(FontWeights.Bold, snippet.Before.Length, snippet.Match.Length);
            text.SetForegroundBrush(Label, snippet.Before.Length, snippet.Match.Length);
            return text;
        }

        private Brush Label => Theme.Solid(Theme.Mix(theme.Accent, theme.IsDark ? System.Windows.Media.Colors.White : System.Windows.Media.Colors.Black, theme.IsDark ? 0.5 : 0.25));
        private static void Fill(DrawingContext to, Brush? brush, Rect place, double radius, Pen? pen = null) => to.DrawRoundedRectangle(brush, pen, place, radius, radius);

        /// <summary>Draws a pill with its right edge on `right`, and returns its place.</summary>
        private Rect Pill(DrawingContext to, string title, double right, double midY, bool isFilled, System.Action act)
        {
            var text = Write(title, 12, isFilled ? Brushes.White : Label, 400, true);
            var place = new Rect(right - Math.Ceiling(text.Width) - 22, midY - 13, Math.Ceiling(text.Width) + 22, 26);
            Fill(to, Theme.Solid(isFilled ? theme.Accent : Theme.Fade(theme.Accent, 0.16)), place, 13);
            to.DrawText(text, new Point(place.X + 11, midY - text.Height / 2));
            buttons.Add((place, act));
            return place;
        }

        public static string FirstTitle(bool isFirst) => isFirst ? "★ Đang ưu tiên" : "☆ Ưu tiên";

        protected override void OnRender(DrawingContext to)
        {
            buttons.Clear();
            Fill(to, theme.Card, new Rect(0, 0, ActualWidth, ActualHeight), 18);
            DrawHeader(to);
            DrawDeepSwitch(to);
            if (items.Count == 0) { to.DrawText(Write("Không tìm thấy gì", 14, theme.SecondaryText, ActualWidth, false, TextAlignment.Center), new Point(0, ActualHeight / 2)); return; }
            for (var i = first; i < Math.Min(items.Count, first + Rows); i++) DrawRow(to, i);
            if (items.Count > Rows)
            {
                double all = Row * Rows, length = Math.Max(28, all * Rows / items.Count);
                Fill(to, Theme.Solid(Theme.Fade(theme.Accent, 0.35)), new Rect(12 + ListWidth, Top + (all - length) * first / (items.Count - Rows), 4, length), 2);
            }
            DrawDetails(to, items[State.Selected]);
        }

        private void DrawHeader(DrawingContext to)
        {
            var title = Write("Trong máy", 14, theme.Text, 200, true);
            to.DrawText(title, new Point(16, Header / 2 - title.Height / 2));
            var star = Pill(to, FirstTitle(settings.SearchFilesFirst), ActualWidth - 12, Header / 2, false, () => PutFirst(true));
            var x = 16 + Math.Ceiling(title.Width) + 16;
            foreach (var filter in filters)
            {
                var isOn = filter == kind;
                var text = Write(Title(filter), 12, isOn ? Brushes.White : theme.SecondaryText, 200, isOn);
                var chip = new Rect(x, Header / 2 - 12, Math.Ceiling(text.Width) + 18, 24);
                if (chip.Right > star.X - 6) break;
                Fill(to, Theme.Solid(isOn ? theme.Accent : Theme.Fade(theme.Accent, 0.08)), chip, 12);
                to.DrawText(text, new Point(chip.X + 9, Header / 2 - text.Height / 2));
                buttons.Add((chip, () => Choose(filter)));
                x = chip.Right + 6;
            }
        }

        /// <summary>Says what it does right where it is switched, since nobody can guess it from its name.</summary>
        private void DrawDeepSwitch(DrawingContext to)
        {
            var isOn = settings.SearchDeep;
            var box = new Rect(10, Header + 1, Math.Max(200, ActualWidth - 20), 38);
            double midY = box.Y + box.Height / 2, share = isOn ? 0.34 : 0.2;
            var fill = new LinearGradientBrush(Theme.Fade(theme.Accent, share), Theme.Fade(Theme.Rgb(0xF272AD), share), 0);
            Fill(to, fill, Rect.Inflate(box, -0.75, -0.75), 12, new Pen(Theme.Solid(Theme.Fade(theme.Accent, isOn ? 1 : 0.5)), 1.5));
            buttons.Add((box, ToggleDeep));
            var track = new Rect(box.Right - 50, midY - 11, 40, 22);
            Fill(to, isOn ? Theme.Solid(theme.Accent) : Theme.Solid(Color.FromArgb(110, 128, 128, 140)), track, 11);
            to.DrawEllipse(Brushes.White, null, new Point(isOn ? track.Right - 11 : track.X + 11, midY), 9, 9);
            var key = Write("Ctrl D", 12, theme.SecondaryText, 100, true);
            var keyX = track.X - Math.Ceiling(key.Width) - 10;
            to.DrawText(key, new Point(keyX, midY - key.Height / 2));
            var title = Write("✨ Tìm sâu", 14, Label, 200, true);
            to.DrawText(title, new Point(box.X + 12, midY - title.Height / 2));
            var x = box.X + 12 + Math.Ceiling(title.Width) + 12;
            var about = Write(isOn && progress is double done ? $"Đang đọc file của bạn: {done * 100:0}%" : "Tìm cả chữ bên trong tài liệu và trong ảnh", 12.5, theme.Text, keyX - x - 10);
            to.DrawText(about, new Point(x, midY - about.Height / 2));
        }

        private static string Title(FoundKind? kind)
        {
            switch (kind)
            {
                case FoundKind.App: return "App";
                case FoundKind.Document: return "Tài liệu";
                case FoundKind.Image: return "Ảnh";
                case FoundKind.Video: return "Video";
                case FoundKind.Folder: return "Thư mục";
                default: return kind == null ? "Tất cả" : "File khác";
            }
        }

        private static string Place(FoundItem item) => item.Path.StartsWith(FileIndex.Apps, StringComparison.Ordinal) ? "Ứng dụng" : FileQuery.ShortFolder(item.Path, home);

        private void DrawRow(DrawingContext to, int index)
        {
            var item = items[index];
            var row = new Rect(8, Top + (index - first) * Row, ListWidth, Row);
            if (index == State.Selected)
                Fill(to, Theme.Solid(Theme.Fade(theme.Accent, OwnsSelection ? 0.24 : 0.08)), Rect.Inflate(row, -1, -1), 11, OwnsSelection ? new Pen(Theme.Solid(theme.Accent), 1.8) : null);
            if (item.Answer != null) DrawIcon(to, item.Answer.Icon, new Rect(row.X + 9, row.Y + 7, 28, 28)); else Picture(to, item, 64, new Rect(row.X + 9, row.Y + 7, 28, 28));
            double x = row.X + 46, width = row.Width - 58;
            to.DrawText(Write(item.Name, 13.5, theme.Text, width, true), new Point(x, row.Y + 3));
            to.DrawText(item.Snippet != null ? Write(item.Snippet, 11, width, 1) : Write(item.Answer?.Subtitle ?? Place(item), 11, theme.SecondaryText, width), new Point(x, row.Y + 22));
        }

        private void DrawDetails(DrawingContext to, FoundItem item)
        {
            const double buttonsHeight = 36;
            double x = ListWidth + 26, width = ActualWidth - x - 16, height = Row * Rows, snippetHeight = item.Snippet == null ? 0 : 40;
            if (item.Answer != null) { DrawAnswer(to, item.Answer, new Rect(x, Top, width, height)); return; }
            var facts = new[]
            {
                ("Loại", item.Kind == FoundKind.App || item.Kind == FoundKind.Folder ? Title(item.Kind) : TypeOf(item) + " · " + Size(item.Size)),
                ("Sửa lúc", item.Modified is DateTime date ? date.ToLocalTime().ToString("HH:mm dd/MM/yyyy") : ""), ("Nằm ở", Place(item))
            }.Where(f => f.Item2.Length > 0).ToList();
            var stage = new Rect(x, Top, width, Math.Max(40, height - 30 - FactHeight * facts.Count - snippetHeight - buttonsHeight));
            if (Glance(item) is string start) DrawText(to, start, stage); else Picture(to, item, 512, stage);
            var y = stage.Bottom + 5;
            to.DrawText(Write(item.Name, 14.5, theme.Text, width, true), new Point(x, y));
            y += 25;
            if (item.Snippet != null) { to.DrawText(Write(item.Snippet, 12, width, 2), new Point(x, y)); y += snippetHeight; }
            DrawFacts(to, facts, x, y, width);
            var open = Pill(to, "Mở  Enter", x + width, Top + height - 14, true, () => Open(false));
            if (!item.Path.StartsWith(FileIndex.Apps, StringComparison.Ordinal)) Pill(to, "Hiện trong thư mục  Ctrl Enter", open.X - 8, Top + height - 14, false, () => Open(true));
        }

        private const double FactHeight = 22;

        private void DrawFacts(DrawingContext to, IEnumerable<(string, string)> facts, double x, double y, double width)
        {
            foreach (var (label, value) in facts)
            {
                to.DrawRectangle(Theme.Solid(Theme.Fade(theme.Accent, 0.18)), null, new Rect(x, y, width, 1));
                var name = Write(label, 12, theme.SecondaryText, 120);
                to.DrawText(name, new Point(x, y + 3));
                var left = Math.Ceiling(name.Width) + 14;
                to.DrawText(Write(value, 12, theme.Text, width - left, false, TextAlignment.Right), new Point(x + left, y + 3));
                y += FactHeight;
            }
        }

        private void DrawIcon(DrawingContext to, string icon, Rect place)
        {
            var text = Write(icon, place.Height * 0.78, Label, place.Width * 2);
            to.DrawText(text, new Point(place.X + (place.Width - text.Width) / 2, place.Y + (place.Height - text.Height) / 2));
        }

        /// <summary>The answer as large as it fits, over what it was made from.</summary>
        private void DrawAnswer(DrawingContext to, QuickAnswer answer, Rect area)
        {
            var stage = new Rect(area.X, area.Y, area.Width, Math.Max(40, area.Height - 42 - FactHeight * answer.Facts.Length));
            Fill(to, theme.Card, stage, 10);
            var room = stage.Width - 28;
            var size = Math.Max(13, Math.Min(30, 30 * room / Write(answer.Title, 30, Label, 5000, true).Width));
            // a low one has no room for the picture
            double side = stage.Height < 130 ? 0 : Math.Min(44, stage.Height * 0.36), middle = stage.Y + stage.Height / 2 + side / 2;
            if (side > 0) DrawIcon(to, answer.Icon, new Rect(stage.X + (stage.Width - side) / 2, middle - size * 0.7 - side - 6, side, side));
            to.DrawText(Write(answer.Title, size, Label, room, true, TextAlignment.Center), new Point(stage.X + 14, middle - size * 0.7));
            to.DrawText(Write(answer.Subtitle, 12.5, theme.SecondaryText, room, false, TextAlignment.Center), new Point(stage.X + 14, middle + size * 0.8));
            DrawFacts(to, answer.Facts, area.X, stage.Bottom + 5, area.Width);
            Pill(to, QuickAnswers.Shared.Text(asked == answer.Command && answer.AsksTwice ? "again" : answer.Command.Length > 0 ? "run" : "copy") + (asked == answer.Command && answer.AsksTwice ? "" : "  Enter"), area.Right, area.Bottom - 14, true, () => Open(false));
        }

        private static string TypeOf(FoundItem item)
        {
            var type = System.IO.Path.GetExtension(item.Name).TrimStart('.').ToUpperInvariant();
            return type.Length == 0 ? Title(item.Kind) : Title(item.Kind) + " " + type;
        }

        private void DrawText(DrawingContext to, string start, Rect stage)
        {
            Fill(to, theme.Card, stage, 10);
            var text = new FormattedText(start, CultureInfo.CurrentUICulture, FlowDirection.LeftToRight, mono, 11, theme.Text, VisualTreeHelper.GetDpi(this).PixelsPerDip)
            { MaxTextWidth = Math.Max(1, stage.Width - 24), MaxTextHeight = Math.Max(1, stage.Height - 16), Trimming = TextTrimming.CharacterEllipsis };
            to.DrawText(text, new Point(stage.X + 12, stage.Y + 8));
        }

        /// <summary>How a text file starts. It is read a moment later the first time, and only the last one is kept.</summary>
        private string? Glance(FoundItem item)
        {
            if (item.Kind != FoundKind.Document && item.Kind != FoundKind.Other || item.Path.StartsWith(FileIndex.Apps, StringComparison.Ordinal)) return null;
            if (glance.path == item.Path) return glance.text;
            var path = item.Path;
            glance = (path, null);
            System.Threading.Tasks.Task.Run(() => DeepReader.Glance(path)).ContinueWith(read => Dispatcher.BeginInvoke(new System.Action(() =>
            {
                if (glance.path != path || read.Result == null) return;
                glance = (path, read.Result);
                InvalidateVisual();
            })));
            return null;
        }

        private static string Size(long bytes) => bytes < 1000 ? bytes + " B" : bytes < 1_000_000 ? $"{bytes / 1000.0:0} KB" : bytes < 1_000_000_000 ? $"{bytes / 1e6:0.#} MB" : $"{bytes / 1e9:0.##} GB";

        /// <summary>The file's own picture when it has one, else its icon. It comes a moment later the first time.</summary>
        private void Picture(DrawingContext to, FoundItem item, int size, Rect room)
        {
            var image = Icons.OfFile(item.Path, size, () => InvalidateVisual()) ?? (size > 64 ? Icons.OfFile(item.Path, 64, () => InvalidateVisual()) : null);
            if (image == null) return;
            // an icon stays an icon: only pictures fill the room
            var most = image.Width <= 64 ? 64 : size > 64 && item.Kind != FoundKind.Image && item.Kind != FoundKind.Video && item.Kind != FoundKind.Document ? 96 : double.MaxValue;
            var scale = Math.Min(Math.Min(room.Width / image.Width, room.Height / image.Height), most / Math.Max(image.Width, image.Height));
            double width = image.Width * scale, height = image.Height * scale;
            to.DrawImage(image, new Rect(room.X + (room.Width - width) / 2, room.Y + (room.Height - height) / 2, width, height));
        }
    }
}
