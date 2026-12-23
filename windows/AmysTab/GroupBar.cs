using System;
using System.Linq;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;
using AmysTab.Core;

namespace AmysTab
{
    /// <summary>The right end of the search box: the Group button, or the layouts to choose from once it was clicked.</summary>
    internal sealed class GroupBar : StackPanel
    {
        public event Action? Started, Ended;
        public event Action<SplitLayout>? Chosen;

        public GroupBar()
        {
            Orientation = Orientation.Horizontal;
            VerticalAlignment = VerticalAlignment.Center;
            Cursor = Cursors.Hand;
        }

        public void Update(bool isOn, SplitLayout layout, int picked, Theme theme)
        {
            Children.Clear();
            if (!isOn)
            {
                var label = Ui.Text("Nhóm", 14, Theme.Solid(theme.Accent), FontWeights.SemiBold);
                label.Margin = new Thickness(7, 0, 4, 1);
                var content = new StackPanel { Orientation = Orientation.Horizontal, Children = { Draw(SplitLayout.Quarters, theme.Accent, 0), label } };
                Children.Add(Button(content, 16, Theme.Solid(Theme.Fade(theme.Accent, 0.16)), () => Started?.Invoke()));
                return;
            }
            var text = ((SolidColorBrush)theme.Text).Color;
            foreach (var choice in SplitLayout.All)
            {
                var isChosen = choice == layout;
                Children.Add(Button(Draw(choice, isChosen ? theme.Accent : Theme.Fade(text, 0.6), isChosen ? picked : 0), 8, isChosen ? Theme.Solid(Theme.Fade(theme.Accent, 0.2)) : Brushes.Transparent, () => Chosen?.Invoke(choice), 4));
            }
            Children.Add(Button(Ui.Text("✕", 14, theme.SecondaryText), 8, Brushes.Transparent, () => Ended?.Invoke(), 8));
        }

        private static Border Button(UIElement content, double radius, Brush fill, Action act, double side = 9)
        {
            var button = Ui.Round(radius, fill);
            button.Padding = new Thickness(side, 0, side, 0);
            button.Height = 32;
            button.Child = content;
            button.MouseLeftButtonDown += (s, e) => { e.Handled = true; act(); };
            return button;
        }

        private static Canvas Draw(SplitLayout layout, Color color, int filled)
        {
            const double width = 30, height = 20;
            var canvas = new Canvas { Width = width, Height = height, VerticalAlignment = VerticalAlignment.Center };
            foreach (var (cell, index) in layout.Cells.Select((c, i) => (c, i)))
                canvas.Children.Add(Ui.Round(2, index < filled ? Theme.Solid(color) : null, Theme.Solid(color), 1.2)
                    .At(new Box(cell.X * width + 0.8, cell.Y * height + 0.8, cell.Width * width - 1.6, cell.Height * height - 1.6)));
            return canvas;
        }
    }
}
