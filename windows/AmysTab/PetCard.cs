using System;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Media.Effects;
using System.Windows.Media.Imaging;
using AmysTab.Core;

namespace AmysTab
{
    /// <summary>A picture of both pets, dressed as they are, to send to friends. The same card as on the Mac (PetCard.swift).</summary>
    internal static class PetCard
    {
        private const int Width = 1080, Height = 1350;
        private const double PetScale = 3.9, Floor = Height - 470;

        public static BitmapSource Draw(Closet closet, CardScenes.Scene scene)
        {
            var visual = new DrawingVisual();
            using (var to = visual.RenderOpen())
            {
                DrawScene(to, scene);
                to.DrawRoundedRectangle(Theme.Solid(Color.FromArgb((byte)(scene.IsDark ? 51 : 184), 255, 255, 255)), null, new Rect(60, Floor, 960, 230), 56, 56);
                DrawPet(to, closet, 1, 290);
                DrawPet(to, closet, 0, 790);
                var ink = scene.IsDark ? System.Windows.Media.Colors.White : Theme.Rgb(0x3B2963);
                Write(to, "AmysTab", 64, FontWeights.ExtraBold, ink, Floor + 88);
                Write(to, Wardrobe.Shared.Text("cardDays", Math.Max(1, closet.Days)), 36, FontWeights.SemiBold, Theme.Fade(ink, 0.75), Floor + 158);
                Write(to, "github.com/Amys040207/AmysTab", 28, FontWeights.Medium, Theme.Fade(ink, 0.6), Height - 90);
            }
            return Picture(visual, Width, Height);
        }

        /// <summary>The background alone, small, to choose from.</summary>
        public static BitmapSource Thumbnail(CardScenes.Scene scene, int width)
        {
            var visual = new DrawingVisual();
            using (var to = visual.RenderOpen())
            {
                to.PushTransform(new ScaleTransform(width / (double)Width, width / (double)Width));
                DrawScene(to, scene);
            }
            return Picture(visual, width, width * Height / Width);
        }

        private static BitmapSource Picture(Visual visual, int width, int height)
        {
            var picture = new RenderTargetBitmap(width, height, 96, 96, PixelFormats.Pbgra32);
            picture.Render(visual);
            picture.Freeze();
            return picture;
        }

        private static void DrawScene(DrawingContext to, CardScenes.Scene scene)
        {
            var whole = new Rect(0, 0, Width, Height);
            to.PushClip(new RectangleGeometry(whole));
            to.DrawRectangle(new LinearGradientBrush(Theme.Rgb(scene.Top), Theme.Rgb(scene.Bottom), new Point(0.65, 0), new Point(0.35, 1)), null, whole);
            foreach (var stroke in scene.Strokes)
            {
                var shape = stroke.Oval is double[] o ? new EllipseGeometry(new Point(o[0], o[1]), o[2], o[3]) : Geometry.Parse(stroke.Path).Clone();
                var brush = Theme.Solid(Theme.Fade(Theme.Rgb(stroke.Color), stroke.Alpha));
                var pen = stroke.Width > 0 ? new Pen(brush, stroke.Width) { StartLineCap = PenLineCap.Round, EndLineCap = PenLineCap.Round, LineJoin = PenLineJoin.Round } : null;
                foreach (var (x, y, size, turn) in stroke.Places.Reverse())
                {
                    to.PushTransform(new TranslateTransform(x, y));
                    to.PushTransform(new RotateTransform(turn));
                    to.PushTransform(new ScaleTransform(size, size));
                }
                to.DrawGeometry(pen == null ? brush : null, pen, shape);
                for (var i = 0; i < stroke.Places.Length * 3; i++) to.Pop();
            }
            to.Pop();
        }

        private static void DrawPet(DrawingContext to, Closet closet, int puppy, double midX)
        {
            var pet = new PuppyView(puppy == 1, false);
            pet.Wear(closet.Outfit(puppy, Closet.Today), closet.TurnedSlots(puppy), closet.Name(puppy));
            pet.Show(Mood.Happy);
            pet.Effect = null;
            var size = new Size(PuppyLayout.CanvasWidth, PuppyLayout.CanvasHeight);
            var box = new Viewbox { Child = pet, Width = size.Width * PetScale, Height = size.Height * PetScale, Effect = new DropShadowEffect { BlurRadius = 30, ShadowDepth = 8, Direction = 270, Opacity = 0.22 } };
            box.Measure(new Size(box.Width, box.Height));
            box.Arrange(new Rect(0, 0, box.Width, box.Height));
            box.UpdateLayout();
            var picture = new RenderTargetBitmap((int)box.Width, (int)box.Height, 96, 96, PixelFormats.Pbgra32);
            picture.Render(box);
            to.DrawImage(picture, new Rect(midX - box.Width / 2, Floor + PuppyLayout.EdgeY * PetScale - box.Height, picture.Width, picture.Height));
        }

        private static void Write(DrawingContext to, string text, double size, FontWeight weight, Color color, double midY)
        {
            var words = new FormattedText(text, CultureInfo.CurrentUICulture, FlowDirection.LeftToRight, new Typeface(new FontFamily("Segoe UI"), FontStyles.Normal, weight, FontStretches.Normal), size, Theme.Solid(color), 1);
            to.DrawText(words, new Point((Width - words.Width) / 2, midY - words.Height / 2));
        }

        public static void Save(BitmapSource card, string path)
        {
            var png = new PngBitmapEncoder { Frames = { BitmapFrame.Create(card) } };
            using (var stream = File.Create(path)) png.Save(stream);
        }

        public static string FileName(Closet closet)
        {
            var names = string.Join(" & ", new[] { closet.Name(1), closet.Name(0) }.Where(n => n.Length > 0));
            return string.Concat(("AmysTab " + names).Trim().Split(Path.GetInvalidFileNameChars())) + ".png";
        }
    }
}
