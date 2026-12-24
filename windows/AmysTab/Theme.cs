using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Reflection;
using System.Windows;
using System.Windows.Media;
using System.Windows.Media.Animation;
using System.Windows.Media.Imaging;
using Microsoft.Win32;
using AmysTab.Core;

namespace AmysTab
{
    internal sealed class Theme
    {
        private const double FlowSeconds = 15, DarkPastel = 0.26;
        private static readonly Color[] flowTints = { Rgb(0xFFD0E2), Rgb(0xE2D4FF), Rgb(0xC9E0FF), Rgb(0xC8F2E0), Rgb(0xFFE3C4) };
        private static readonly Color[] flowAccents = { Rgb(0xEE6FA0), Rgb(0x8B7CF8), Rgb(0x4F97EE), Rgb(0x35B58A), Rgb(0xF0935A) };
        public readonly bool IsDark;
        public readonly Color Accent;
        public readonly Brush Text, SecondaryText, Card, Field;
        private readonly Color top, bottom;
        private readonly bool flows;

        public Theme(Colors colors, Appearance appearance)
        {
            // pastels look best light and midnight dark, unless the user says otherwise
            IsDark = appearance == Appearance.Dark || appearance == Appearance.System && (colors == Colors.Midnight || SystemIsDark && colors != Colors.Pastel && colors != Colors.Flowing);
            Color tintTop = Rgb(0), tintBottom = Rgb(0);
            var share = 0.0;
            Accent = Rgb(0x2F80ED);
            switch (colors)
            {
                case Colors.Puppy: Accent = Rgb(IsDark ? 0x9A8CFF : 0x7A6BF5); tintTop = Rgb(0x9C8CFF); tintBottom = Rgb(0xFF93AE); share = 0.32; break;
                case Colors.Pastel: Accent = Rgb(0xF27BA5); tintTop = Rgb(0xFFD6E7); tintBottom = Rgb(0xCDE9FF); share = IsDark ? DarkPastel : 0.8; break;
                case Colors.Midnight: Accent = Rgb(IsDark ? 0x6EA8FF : 0x3D6FD6); tintTop = Rgb(IsDark ? 0x0A1030 : 0xC3D3FA); tintBottom = Rgb(IsDark ? 0x1D1444 : 0xD9CDF7); share = 0.8; break;
                case Colors.Flowing:
                    flows = true;
                    var position = Elapsed / FlowSeconds * flowTints.Length;
                    int from = (int)position % flowTints.Length;
                    Accent = Mix(flowAccents[from], flowAccents[(from + 1) % flowAccents.Length], position - Math.Floor(position));
                    break;
            }
            var ground = IsDark ? Rgb(0x26242E) : Rgb(0xF6F5FA);
            top = Mix(ground, tintTop, share);
            bottom = Mix(ground, tintBottom, share);
            Text = Solid(IsDark ? Rgb(0xF3F1FA) : Rgb(0x2B2440));
            SecondaryText = Solid(IsDark ? Rgb(0xA9A3BD) : Rgb(0x7A6B9E));
            Card = Solid(IsDark ? Color.FromArgb(26, 255, 255, 255) : Color.FromArgb(150, 255, 255, 255));
            Field = Solid(IsDark ? Color.FromArgb(46, 255, 255, 255) : Color.FromArgb(236, 255, 255, 255));
        }

        private static double Elapsed => DateTime.UtcNow.TimeOfDay.TotalSeconds % FlowSeconds;

        /// <summary>The flowing pastel carries on from the clock, so it doesn't start over each time.</summary>
        public Brush Background()
        {
            Color Tint(int index) => IsDark ? Mix(Rgb(0x26242E), flowTints[index % flowTints.Length], DarkPastel) : flowTints[index % flowTints.Length];
            var brush = new LinearGradientBrush(top, bottom, new Point(0, 0), new Point(1, 1));
            if (!flows) { brush.Freeze(); return brush; }
            for (var stop = 0; stop < 2; stop++)
            {
                brush.GradientStops[stop].Color = Tint(stop * 2);
                if (!SystemParameters.ClientAreaAnimation) continue;
                var animation = new ColorAnimationUsingKeyFrames { Duration = TimeSpan.FromSeconds(FlowSeconds), RepeatBehavior = RepeatBehavior.Forever, BeginTime = TimeSpan.FromSeconds(-Elapsed) };
                for (var i = 0; i <= flowTints.Length; i++)
                    animation.KeyFrames.Add(new LinearColorKeyFrame(Tint(i + stop * 2), KeyTime.FromPercent(i / (double)flowTints.Length)));
                Timeline.SetDesiredFrameRate(animation, 20);
                brush.GradientStops[stop].BeginAnimation(GradientStop.ColorProperty, animation);
            }
            return brush;
        }

        public static Brush Swatch(Colors colors)
        {
            switch (colors)
            {
                case Colors.Standard: return new LinearGradientBrush(System.Windows.Media.Colors.White, Rgb(0x7C7C80), 45);
                case Colors.Puppy: return new LinearGradientBrush(Rgb(0x9C8CFF), Rgb(0xFF93AE), 45);
                case Colors.Pastel: return new LinearGradientBrush(Rgb(0xFFD6E7), Rgb(0xCDE9FF), 45);
                case Colors.Midnight: return new LinearGradientBrush(Rgb(0x0A1030), Rgb(0x1D1444), 45);
                default: return Wheel();
            }
        }

        /// <summary>Every colour it flows through, around a circle. WPF has no conic gradient, so it is cut in thin slices.</summary>
        private static Brush Wheel()
        {
            const int slices = 90;
            var wheel = new DrawingGroup();
            Point At(double slice) => new Point(50 + 71 * Math.Sin(slice / slices * 2 * Math.PI), 50 - 71 * Math.Cos(slice / slices * 2 * Math.PI));
            for (var i = 0; i < slices; i++)
            {
                var position = (double)i / slices * flowAccents.Length;
                var color = Mix(flowAccents[(int)position], flowAccents[((int)position + 1) % flowAccents.Length], position - Math.Floor(position));
                // each slice reaches under the next, or hairlines show between them
                var slice = new PathFigure(new Point(50, 50), new[] { new LineSegment(At(i), false), new LineSegment(At(i + (i == slices - 1 ? 1 : 1.6)), false) }, true);
                wheel.Children.Add(new GeometryDrawing(Solid(Mix(color, System.Windows.Media.Colors.White, 0.25)), null, new PathGeometry(new[] { slice })));
            }
            var brush = new DrawingBrush(wheel) { Viewbox = new Rect(0, 0, 100, 100), ViewboxUnits = BrushMappingMode.Absolute };
            brush.Freeze();
            return brush;
        }

        public static bool SystemIsDark
        {
            get
            {
                using (var key = Registry.CurrentUser.OpenSubKey(@"Software\Microsoft\Windows\CurrentVersion\Themes\Personalize"))
                    return key?.GetValue("AppsUseLightTheme") is int light && light == 0;
            }
        }

        public static Color Rgb(int hex) => Color.FromRgb((byte)(hex >> 16), (byte)(hex >> 8), (byte)hex);
        public static Color Fade(Color color, double opacity) => Color.FromArgb((byte)(opacity * 255), color.R, color.G, color.B);
        public static SolidColorBrush Solid(Color color) { var brush = new SolidColorBrush(color); brush.Freeze(); return brush; }
        public static Color Mix(Color a, Color b, double share)
        {
            byte Blend(byte x, byte y) => (byte)Math.Round(x + (y - x) * share);
            return Color.FromRgb(Blend(a.R, b.R), Blend(a.G, b.G), Blend(a.B, b.B));
        }

        public static Stream Asset(string name) => Assembly.GetExecutingAssembly().GetManifestResourceStream(name)!;
        /// <summary>The picture of the animal the user picked: the cat's files end in -cat, the seal's in -seal.</summary>
        public static string OfPet(string name) => Wardrobe.Shared.Pet == Pet.Dog ? name : name.Replace(".", $"-{Wardrobe.Shared.PetName}.");
        public static ImageSource Image(string name)
        {
            var image = BitmapFrame.Create(Asset(name), BitmapCreateOptions.None, BitmapCacheOption.OnLoad);
            image.Freeze();
            return image;
        }
    }
}
