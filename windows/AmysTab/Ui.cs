using System;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Shapes;
using AmysTab.Core;

namespace AmysTab
{
    internal static class Ui
    {
        public static Vector Origin(this Box box) => new Vector(box.X, box.Y);

        public static T At<T>(this T element, Box box) where T : FrameworkElement
        {
            Canvas.SetLeft(element, box.X);
            Canvas.SetTop(element, box.Y);
            element.Width = Math.Max(0, box.Width);
            element.Height = Math.Max(0, box.Height);
            return element;
        }

        public static TextBlock Text(string text, double size, Brush color, FontWeight? weight = null) => new TextBlock
        {
            Text = text, FontSize = size, Foreground = color, FontWeight = weight ?? FontWeights.Normal, TextTrimming = TextTrimming.CharacterEllipsis, VerticalAlignment = VerticalAlignment.Center
        };

        public static Border Round(double radius, Brush? fill = null, Brush? line = null, double thickness = 0) =>
            new Border { CornerRadius = new CornerRadius(radius), Background = fill, BorderBrush = line, BorderThickness = new Thickness(thickness) };

        public static Image Icon(AppWindow window, double size)
        {
            var image = new Image { Width = size, Height = size, Stretch = Stretch.Uniform };
            RenderOptions.SetBitmapScalingMode(image, BitmapScalingMode.HighQuality);
            Icons.Load(window, icon => image.Source = icon);
            return image;
        }

        /// <summary>The pictures of an item's windows, each at its place inside `box`.</summary>
        public static void Pieces(Item item, Box box, Action<AppWindow, Box> add)
        {
            var frame = item.Frame;
            if (!item.IsGroup) { add(item.Main, Fit(frame, box)); return; }
            var whole = Fit(frame, box);
            var scale = whole.Width / frame.Width;
            foreach (var window in item.Windows)
                add(window, new Box(whole.X + (window.Frame.X - frame.X) * scale + 1, whole.Y + (window.Frame.Y - frame.Y) * scale + 1, window.Frame.Width * scale - 2, window.Frame.Height * scale - 2));
        }

        private static Box Fit(Box frame, Box box)
        {
            if (frame.Width <= 0 || frame.Height <= 0) return box;
            var scale = Math.Min(box.Width / frame.Width, box.Height / frame.Height);
            double width = frame.Width * scale, height = frame.Height * scale;
            return new Box(box.X + (box.Width - width) / 2, box.Y + (box.Height - height) / 2, width, height);
        }
    }
}
