using System;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;
using AmysTab.Core;

namespace AmysTab
{
    /// <summary>What the right puppy says, with up to two answers to click. See PuppySpecs.md.</summary>
    internal sealed class PuppyBubble : Overlay
    {
        private const double Tail = 11, MouthHeight = 72, Cheek = 26, CanvasHeight = PuppyLayout.CanvasHeight, Margins = 8;
        private readonly TextBlock text = new TextBlock { FontSize = 13.5, FontWeight = FontWeights.SemiBold, TextWrapping = TextWrapping.Wrap, MaxWidth = 236 };
        private readonly StackPanel answers = new StackPanel { Orientation = Orientation.Horizontal };
        private readonly Border body = Ui.Round(16);
        private readonly System.Windows.Shapes.Polygon tail = new System.Windows.Shapes.Polygon { Points = { new Point(0, 0), new Point(Tail + 1, 11), new Point(0, 18) }, VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(-1, 0, 0, 0) };
        private readonly StackPanel root;
        public bool IsSaying { get; private set; }
        public bool HasAnswers => answers.Children.Count > 0;

        public PuppyBubble(Window above) : base(true, false, above)
        {
            Background = Brushes.Transparent;
            body.Padding = new Thickness(14, 11, 14, 12);
            body.Child = new StackPanel { Children = { text, answers } };
            root = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(Margins), Children = { body, tail }, Effect = new System.Windows.Media.Effects.DropShadowEffect { BlurRadius = 9, ShadowDepth = 1, Direction = 270, Opacity = 0.28 } };
            Content = root;
            FontFamily = new FontFamily("Segoe UI");
        }

        public void Say(string what, Theme theme, params (string title, System.Action action)[] choices)
        {
            IsSaying = true;
            text.Text = what;
            text.Foreground = Theme.Solid(theme.IsDark ? System.Windows.Media.Colors.White : Theme.Rgb(0x2B2440));
            body.Background = tail.Fill = Theme.Solid(theme.IsDark ? Theme.Rgb(0x332B4D) : System.Windows.Media.Colors.White);
            answers.Children.Clear();
            answers.Margin = new Thickness(0, choices.Length > 0 ? 9 : 0, 0, 0);
            for (var i = 0; i < choices.Length; i++)
            {
                var (title, action) = choices[i];
                answers.Children.Add(Answer(title, i == 0, text.Foreground, action));
            }
        }

        public static Border Answer(string title, bool isFirst, Brush ink, System.Action action)
        {
            var accent = Theme.Rgb(0x8B7CF8);
            Brush calm = Theme.Solid(isFirst ? accent : Theme.Fade(accent, 0.18)), lit = Theme.Solid(isFirst ? Theme.Rgb(0x7463E8) : Theme.Fade(accent, 0.34));
            var button = Ui.Round(14, calm);
            button.Height = 28;
            button.Padding = new Thickness(13, 0, 13, 1);
            button.Margin = new Thickness(0, 0, 8, 0);
            button.Cursor = Cursors.Hand;
            button.Child = Ui.Text(title, 13, isFirst ? Brushes.White : ink, FontWeights.SemiBold);
            button.MouseEnter += (s, e) => button.Background = lit;
            button.MouseLeave += (s, e) => button.Background = calm;
            button.MouseLeftButtonUp += (s, e) => { e.Handled = true; action(); };
            return button;
        }

        /// <summary>Beside the head of the puppy sitting at `seat`, or over it when that would cover the switcher; null hides the bubble for now.</summary>
        public void Sit(Box? seat, double scale, Screen screen, bool isOverHead, double headroom)
        {
            if (!IsSaying) return;
            if (!(seat is Box box)) { if (IsVisible) Hide(); return; }
            root.Orientation = isOverHead ? Orientation.Vertical : Orientation.Horizontal;
            tail.LayoutTransform = new RotateTransform(isOverHead ? 90 : 0);
            tail.HorizontalAlignment = HorizontalAlignment.Center;
            tail.Margin = isOverHead ? new Thickness(0, -1, 0, 0) : new Thickness(-1, 0, 0, 0);
            root.Measure(new Size(double.PositiveInfinity, double.PositiveInfinity));
            var size = root.DesiredSize;
            var y = Math.Max(screen.Full.Y, isOverHead ? box.Bottom - (PuppyLayout.EdgeY + headroom) * scale - size.Height + Margins - 4 : box.Y + (CanvasHeight - MouthHeight) * scale - size.Height / 2);
            var x = isOverHead ? Math.Min(box.MidX - size.Width / 2, screen.Area.Right - size.Width) : box.X + Cheek * scale - size.Width + Margins;
            var place = new Box(x, y, size.Width, size.Height);
            PlaceAt(place, screen);
            if (IsVisible) return;
            Show();
            PlaceAt(place, screen);
        }

        public void Dismiss() { IsSaying = false; if (IsVisible) Hide(); }
    }
}
