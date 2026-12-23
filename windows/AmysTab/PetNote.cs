using System;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Media.Animation;
using System.Windows.Threading;
using AmysTab.Core;

namespace AmysTab
{
    /// <summary>The right pet tells something while the switcher is closed: a reminder stays until it is answered, news leaves by itself.</summary>
    internal sealed class PetNote : Overlay
    {
        private const double Margins = 14, Pet = 76;
        private static PetNote? shown;
        private static Settings settings = null!;
        private readonly DispatcherTimer leaving = new DispatcherTimer { Interval = TimeSpan.FromSeconds(2.4) };

        public static void Start(Settings settings) => PetNote.settings = settings;

        public static void Show(string text, Mood mood, params (string title, System.Action action)[] answers)
        {
            shown?.Close();
            shown = new PetNote(text, mood, answers);
            shown.Appear(answers.Length == 0);
        }

        private PetNote(string text, Mood mood, (string title, System.Action action)[] answers) : base(true, false)
        {
            Background = Brushes.Transparent;
            FontFamily = new FontFamily("Segoe UI");
            var isDark = new Theme(settings.Colors, settings.Appearance).IsDark;
            Brush ink = Theme.Solid(isDark ? System.Windows.Media.Colors.White : Theme.Rgb(0x2B2440));
            var puppy = new PuppyView(false, false);
            puppy.Wear(settings.Closet.Outfit(0, Closet.Today), settings.Closet.TurnedSlots(0));
            puppy.Show(mood);
            var picture = new Image { Source = puppy.Portrait((int)(Pet * 2), false), Width = Pet, Height = Pet, Margin = new Thickness(0, 0, 14, 0) };
            RenderOptions.SetBitmapScalingMode(picture, BitmapScalingMode.HighQuality);
            var words = Ui.Text(text, 14.5, ink, FontWeights.SemiBold);
            words.TextWrapping = TextWrapping.Wrap;
            words.MaxWidth = 260;
            var row = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(0, answers.Length > 0 ? 10 : 0, 0, 0) };
            for (var i = 0; i < answers.Length; i++)
            {
                var act = answers[i].action;
                row.Children.Add(PuppyBubble.Answer(answers[i].title, i == 0, ink, () => { Close(); act(); }));
            }
            var body = Ui.Round(20, Theme.Solid(isDark ? Theme.Rgb(0x332B4D) : System.Windows.Media.Colors.White));
            body.Padding = new Thickness(14, 12, 20, 12);
            body.Margin = new Thickness(Margins);
            body.Effect = new System.Windows.Media.Effects.DropShadowEffect { BlurRadius = 14, ShadowDepth = 2, Direction = 270, Opacity = 0.3 };
            body.Child = new StackPanel { Orientation = Orientation.Horizontal, Children = { picture, new StackPanel { VerticalAlignment = VerticalAlignment.Center, Children = { words, row } } } };
            Content = body;
            leaving.Tick += (s, e) => { leaving.Stop(); Leave(); };
            Closed += (s, e) => { leaving.Stop(); if (shown == this) shown = null; };
        }

        private void Appear(bool isBrief)
        {
            var screen = Screen.UnderMouse();
            var body = (FrameworkElement)Content;
            body.Measure(new Size(double.PositiveInfinity, double.PositiveInfinity));
            var size = body.DesiredSize;
            var place = new Box(screen.Area.MidX - size.Width / 2, screen.Area.Y, size.Width, size.Height);
            Opacity = 0;
            PlaceAt(place, screen);
            Show();
            PlaceAt(place, screen);
            BeginAnimation(OpacityProperty, new DoubleAnimation(1, TimeSpan.FromSeconds(0.25)));
            if (isBrief) leaving.Start();
        }

        private void Leave()
        {
            var fade = new DoubleAnimation(0, TimeSpan.FromSeconds(0.2));
            fade.Completed += (s, e) => Close();
            BeginAnimation(OpacityProperty, fade);
        }
    }
}
