using System;
using System.Collections.Generic;
using System.Linq;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using System.Windows.Media.Animation;
using System.Windows.Media.Effects;
using System.Windows.Shapes;
using AmysTab.Core;

namespace AmysTab
{
    /// <summary>The puppy, the cat, the seal, the rabbit and the hamster of the Mac app (PuppyView.swift), stroke for stroke: same coordinates, y going up.</summary>
    internal class PuppyView : Canvas
    {
        private const double EdgeY = 18, W = PuppyLayout.CanvasWidth, H = PuppyLayout.CanvasHeight;
        private static readonly Brush ink = Theme.Solid(Theme.Rgb(0x3B2963)), fur = Theme.Solid(Theme.Rgb(0xFFF7F0)), caramel = Theme.Solid(Theme.Rgb(0xE69E61)),
            patchColor = Theme.Solid(Theme.Rgb(0xF7CFA3)), pink = Theme.Solid(Theme.Rgb(0xFF8099)), blush = Theme.Solid(Color.FromArgb(191, 255, 158, 176)),
            tearColor = Theme.Solid(Theme.Rgb(0x73BFFF)), gold = Theme.Solid(Theme.Rgb(0xFFCC40)), lilac = Theme.Solid(Theme.Rgb(0x9987FF)), white = Brushes.White;
        private static readonly Point[] eyeCenters = { new Point(60, 66), new Point(90, 66) };

        /// <summary>A layer that turns and stretches around its own pivot. The pose and the movement on top of it stay apart.</summary>
        private sealed class Part : Canvas
        {
            public readonly Path Shape = new Path();
            public readonly RotateTransform Pose = new RotateTransform(), Turn = new RotateTransform(), Lean = new RotateTransform();
            public readonly TranslateTransform Place = new TranslateTransform(), Move = new TranslateTransform(), Jump = new TranslateTransform();
            public readonly ScaleTransform Stretch = new ScaleTransform(1, 1), Squash = new ScaleTransform(1, 1);
            public Part(double x, double y)
            {
                Pivot(x, y);
                RenderTransform = new TransformGroup { Children = { Stretch, Squash, Turn, Lean, Pose, Move, Jump, Place } };
                Children.Add(Shape);
            }
            public void Pivot(double x, double y)
            {
                foreach (var turn in new[] { Pose, Turn, Lean }) { turn.CenterX = x; turn.CenterY = y; }
                foreach (var stretch in new[] { Stretch, Squash }) { stretch.CenterX = x; stretch.CenterY = y; }
            }
            public void Still()
            {
                foreach (var turn in new[] { Turn, Lean }) turn.BeginAnimation(RotateTransform.AngleProperty, null);
                foreach (var move in new[] { Move, Jump }) { move.BeginAnimation(TranslateTransform.XProperty, null); move.BeginAnimation(TranslateTransform.YProperty, null); }
                foreach (var stretch in new[] { Stretch, Squash }) { stretch.BeginAnimation(ScaleTransform.ScaleXProperty, null); stretch.BeginAnimation(ScaleTransform.ScaleYProperty, null); }
            }
        }

        private readonly Part dog = new Part(75, EdgeY), head = new Part(75, 36), tail = new Part(100, 26), brows = new Part(75, 78), mouth = new Part(75, 47), tongue = new Part(75, 47);
        private readonly Part[] ears = { new Part(52, 90), new Part(98, 90) }, eyes = eyeCenters.Select(c => new Part(c.X, c.Y)).ToArray(), shines = eyeCenters.Select(c => new Part(c.X, c.Y)).ToArray();
        private readonly Canvas effects = new Canvas();
        private readonly bool mirrored;
        private readonly Dictionary<Slot, Canvas> worn = Enum.GetValues(typeof(Slot)).Cast<Slot>().ToDictionary(s => s, s => new Canvas());
        private readonly List<Path>[] coat = { new List<Path>(), new List<Path>(), new List<Path>() };
        private string[] outfit = new string[0];
        private Slot[] turned = new Slot[0];
        private string name = "";
        private UIElement? tag;
        private readonly List<Path> stripes = new List<Path>();
        private static readonly string[] gray = { "BDB4AF", "DAD3CE", "857A75" };
        private readonly Path bands = new Path();
        private string look = Pet.Dog.ToString().ToLowerInvariant();
        private Pet pet;
        private bool isCat => pet == Pet.Cat;
        private bool HasBigEyes => pet != Pet.Dog && pet != Pet.Cat;
        private readonly List<Path> sealBrows = new List<Path>();
        /// <summary>The fluff on a pup's head, squeezed flat by a hat.</summary>
        private readonly Path tuft = new Path();
        /// <summary>A rabbit's, when it smiles.</summary>
        private readonly Path teeth = new Path();
        private bool HasHat => worn[Slot.Hat].Children.Count > 0;
        private Mood? mood;
        private DateTime hopEnds;
        private readonly bool moves;
        private bool Animated => moves && SystemParameters.ClientAreaAnimation;

        public PuppyView(bool mirrored, bool moves = true)
        {
            this.mirrored = mirrored;
            this.moves = moves;
            Width = W;
            Height = H;
            IsHitTestVisible = false;
            // the drawing's y goes up
            var root = new Canvas { Width = W, Height = H, RenderTransformOrigin = new Point(0.5, 0.5), RenderTransform = new ScaleTransform(mirrored ? -1 : 1, -1) };
            BuildDog();
            root.Children.Add(dog);
            root.Children.Add(effects);
            Children.Add(root);
            Effect = new DropShadowEffect { BlurRadius = 9, ShadowDepth = 2, Direction = 270, Opacity = 0.22, RenderingBias = RenderingBias.Performance };
        }

        public void Show(Mood next)
        {
            if (mood == next) return;
            mood = next;
            Reset(false);
            Pose(next);
            if (Animated) Animate(next);
            AddEffects(next);
        }

        /// <summary>Dresses it in these items of the wardrobe, and takes off everything else.</summary>
        public void Wear(string[] next, Slot[]? turnedSlots = null, string called = "")
        {
            var sides = turnedSlots ?? new Slot[0];
            if (next.SequenceEqual(outfit) && sides.SequenceEqual(turned) && called == name && look == Wardrobe.Shared.Look) return;
            outfit = next;
            turned = sides;
            name = called;
            if (look != Wardrobe.Shared.Look) ChangeAnimal();
            foreach (var layer in worn.Values) layer.Children.Clear();
            var items = next.Select(Wardrobe.Shared.Find).Where(i => i != null).ToList();
            foreach (var slot in worn.Keys) worn[slot].RenderTransform = turned.Contains(slot) && items.Any(i => i!.Slot == slot && i.Turns) ? new MatrixTransform(-1, 0, 0, 1, W, 0) : Transform.Identity;
            foreach (var item in items) foreach (var stroke in item!.Strokes) foreach (var path in Drawn(stroke)) worn[item.Slot].Children.Add(path);
            if (pet == Pet.Seal) foreach (var item in items) if (SealWidth(item!) is double wide && wide > 1) worn[item!.Slot].RenderTransform = new MatrixTransform(wide, 0, 0, 1, W / 2 * (1 - wide), 0);
            if (pet == Pet.Hamster) worn[Slot.Outfit].RenderTransform = new MatrixTransform(HamsterGirth, 0, 0, 1, W / 2 * (1 - HamsterGirth), 0);
            var colors = items.FirstOrDefault(i => i!.Slot == Slot.Fur)?.Coat.Select(Paint).ToArray() ?? (pet == Pet.Seal ? Wardrobe.Shared.SealCoat.Select(Paint).ToArray() : isCat ? gray.Select(Paint).ToArray() : pet == Pet.Rabbit ? rabbitCoat.Select(Paint).ToArray() : pet == Pet.Hamster ? hamsterCoat.Select(Paint).ToArray() : new[] { fur, patchColor, caramel });
            for (var i = 0; i < 3; i++) foreach (var path in coat[i]) path.Fill = colors[i];
            if (pet == Pet.Dog || isCat) tail.Shape.Stroke = isCat ? colors[0] : colors[2];
            tuft.Visibility = items.Any(i => i!.Slot == Slot.Hat) ? Visibility.Hidden : Visibility.Visible;
            bands.Stroke = colors[2];
            foreach (var stripe in stripes) stripe.Stroke = colors[2];
            if (mood is Mood feeling) PoseEars(feeling);
            ShowName();
            var top = worn.Values.SelectMany(l => l.Children.OfType<Path>()).Select(TopOf).DefaultIfEmpty(0).Max();
            if (pet == Pet.Rabbit) top = Math.Max(top, RabbitTop);
            Headroom = Math.Max(PuppyLayout.BodyHeight, Math.Min(H, Math.Max(top, tag == null ? 0 : GetTop(tag) + 16)) - EdgeY);
        }

        /// <summary>From `EdgeY` to the top of what it wears, its name included.</summary>
        public double Headroom { get; private set; } = PuppyLayout.BodyHeight;
        private static double TopOf(Path path) => path.Data.Bounds.Bottom + (path.Stroke == null ? 0 : path.StrokeThickness / 2);

        /// <summary>A small tag over the head, or over the hat, that jumps along.</summary>
        private void ShowName()
        {
            if (tag != null) dog.Children.Remove(tag);
            tag = null;
            if (name.Length == 0) return;
            const double height = 16;
            var text = new TextBlock { Text = name, FontSize = 9.5, FontWeight = FontWeights.Bold, Foreground = Theme.Solid(Theme.Rgb(0x4A3373)), TextTrimming = TextTrimming.CharacterEllipsis, VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(8, 0, 8, 1) };
            // the drawing's y goes up, and the left puppy is drawn in a mirror
            var pill = new Border { Child = text, Height = height, MaxWidth = W - 4, CornerRadius = new CornerRadius(height / 2), Background = Theme.Solid(Color.FromArgb(240, 255, 255, 255)), RenderTransformOrigin = new Point(0.5, 0.5), RenderTransform = new ScaleTransform(mirrored ? -1 : 1, -1) };
            pill.Measure(new Size(W, H));
            var hat = worn[Slot.Hat].Children.OfType<Path>().Select(TopOf).DefaultIfEmpty(0).Max();
            SetLeft(pill, (W - pill.DesiredSize.Width) / 2);
            SetTop(pill, Math.Min(Math.Max(hat, pet == Pet.Rabbit && !HasHat ? RabbitTop : isCat || IsPup || pet == Pet.Hamster ? 108 : 98) + 3, H - height - 1));
            dog.Children.Add(pill);
            tag = pill;
        }

        /// <summary>Head to paws with the hat, as a picture with an outline that keeps white fur apart from a light taskbar.</summary>
        public BitmapSource Portrait(int pixels, bool hasOutline = true)
        {
            var hat = worn[Slot.Hat].Children.OfType<Path>().Select(TopOf).DefaultIfEmpty(0).Max();
            // under a very tall hat the paws are left out instead
            double top = Math.Max(isCat ? 116 : 103, hat), side = Math.Min(126, top - 4), left = W / 2 - side / 2, line = hasOutline ? pixels / 36.0 : 0, scale = (pixels - line * 2) / side;
            if (pet == Pet.Seal)
            {
                // its tail reaches the edge of the canvas, and it is wider than tall
                double head = Math.Max(IsPup ? 107 : 99, hat);
                (left, side) = (9, 140);
                top = Math.Max(head, (head + 5 + side) / 2);
                scale = (pixels - line * 2) / side;
            }
            if (pet == Pet.Rabbit)
            {
                (left, side) = (8, 136);
                top = Math.Max(HasHat ? 131 : RabbitTop + 1, hat);
                scale = (pixels - line * 2) / side;
            }
            Effect = null;
            // at 16 pixels its own eyes would be a blur
            if (pixels < 28) for (var i = 0; i < 2; i++) { Fill(eyes[i], Oval(eyeCenters[i].X, eyeCenters[i].Y, 7.5, 9), ink); shines[i].Shape.Data = null; }
            Measure(new Size(W, H));
            Arrange(new Rect(0, 0, W, H));
            UpdateLayout();
            RenderTargetBitmap Draw(Action<DrawingContext> what)
            {
                var visual = new DrawingVisual();
                using (var to = visual.RenderOpen()) what(to);
                var image = new RenderTargetBitmap(pixels, pixels, 96, 96, PixelFormats.Pbgra32);
                image.Render(visual);
                return image;
            }
            var place = new Rect(0, 0, pixels, pixels);
            var plain = Draw(to => to.DrawRectangle(new VisualBrush(this) { ViewboxUnits = BrushMappingMode.Absolute, Viewbox = new Rect(left, H - top, side, side) }, null, new Rect(line, line, side * scale, side * scale)));
            if (!hasOutline) return plain;
            return Draw(to =>
            {
                for (var step = 0; step < 12; step++)
                {
                    var shifted = place;
                    shifted.Offset(Math.Cos(step * Math.PI / 6) * line, Math.Sin(step * Math.PI / 6) * line);
                    to.PushOpacityMask(new ImageBrush(plain) { ViewportUnits = BrushMappingMode.Absolute, Viewport = shifted });
                    to.DrawRectangle(Theme.Solid(Theme.Rgb(0x3B2963)), null, shifted);
                    to.Pop();
                }
                to.DrawImage(plain, place);
            });
        }

        private void ChangeAnimal()
        {
            (pet, look) = (Wardrobe.Shared.Pet, Wardrobe.Shared.Look);
            var feeling = mood;
            Reset();
            foreach (var part in new[] { dog, head }) while (part.Children.Count > 1) part.Children.RemoveAt(1);
            foreach (var layer in coat) layer.Clear();
            stripes.Clear();
            sealBrows.Clear();
            BuildDog();
            if (feeling is Mood now) Show(now);
        }

        private static Brush Paint(string hex)
        {
            var color = Theme.Rgb(Convert.ToInt32(hex.Substring(0, 6), 16));
            return Theme.Solid(hex.Length > 6 ? Color.FromArgb(Convert.ToByte(hex.Substring(6), 16), color.R, color.G, color.B) : color);
        }

        private static IEnumerable<Path> Drawn(Wardrobe.Stroke stroke)
        {
            for (var side = 0; side < (stroke.IsDouble ? 2 : 1); side++)
            {
                var shape = stroke.Oval is double[] o ? Oval(o[0], o[1], o[2], o[3]) : Geometry.Parse(stroke.Path).Clone();
                if (side == 1) shape.Transform = new MatrixTransform(-1, 0, 0, 1, W, 0);
                var brush = Paint(stroke.Color);
                yield return stroke.Width == 0 ? Filled(shape, brush) : Line(shape, brush, stroke.Width);
            }
        }

        public void Reset(bool forget = true)
        {
            foreach (var part in new[] { dog, head, tail, brows, mouth, tongue }.Concat(ears).Concat(eyes).Concat(shines)) part.Still();
            effects.Children.Clear();
            if (forget) mood = null;
        }

        /// <summary>One jump. `direction` is 1 for right, -1 for left, 0 for straight up.</summary>
        public void Hop(double direction)
        {
            if (!Animated || DateTime.UtcNow < hopEnds) return;
            const double duration = 0.62;
            hopEnds = DateTime.UtcNow.AddSeconds(duration);
            dog.Jump.BeginAnimation(TranslateTransform.YProperty, Bounce(new[] { 0, 0, 42.0, 0, 14, 0 }, new[] { 0, 0.1, 0.4, 0.7, 0.85, 1 }, duration, false));
            dog.Squash.BeginAnimation(ScaleTransform.ScaleYProperty, Frames(new[] { 1, 0.82, 1.1, 1, 0.84, 1.04, 0.94, 1 }, new[] { 0, 0.1, 0.22, 0.6, 0.72, 0.85, 0.96, 1 }, duration, false));
            dog.Lean.BeginAnimation(RotateTransform.AngleProperty, Frames(Degrees(0, -0.16 * direction * (mirrored ? -1 : 1), 0), new[] { 0, 0.4, 1 }, duration, false));
        }

        // MARK: drawing

        private static Path Filled(Geometry shape, Brush color) => new Path { Data = shape, Fill = color };
        private static Geometry Oval(double x, double y, double rx, double ry) => new EllipseGeometry(new Point(x, y), rx, ry);
        private static Geometry Rounded(double x, double y, double width, double height, double radius) => new RectangleGeometry(new Rect(x, y, width, height), radius, radius);
        private static Geometry Draw(FormattableString path) => Geometry.Parse(FormattableString.Invariant(path));

        private void BuildDog()
        {
            foreach (var ear in ears) while (ear.Children.Count > 1) ear.Children.RemoveAt(1);
            tail.Children.Remove(bands);
            if (pet == Pet.Seal) { BuildSeal(); return; }
            if (pet == Pet.Rabbit) { BuildRabbit(); return; }
            if (pet == Pet.Hamster) { BuildHamster(); return; }
            tail.Pivot(100, 26);
            ears[0].Pivot(52, 90);
            ears[1].Pivot(98, 90);
            Stroke(tail, Draw($"M98,24 C114,22 126,34 122,48"), caramel, isCat ? 12 : 10);
            if (isCat)
            {
                bands.Data = tail.Shape.Data;
                bands.StrokeThickness = 12;
                // dashes are in units of the thickness
                bands.StrokeDashArray = new DoubleCollection { 4.5 / 12, 5.0 / 12 };
                bands.StrokeDashOffset = -9.0 / 12;
                bands.StrokeDashCap = PenLineCap.Flat;
                tail.Children.Add(bands);
            }
            var body = Filled(isCat ? Rounded(42, EdgeY - 3, 66, 34, 17) : Rounded(48, EdgeY - 3, 54, 34, 15), fur);
            coat[0].Add(body);
            BuildHead();
            foreach (var part in new UIElement[] { worn[Slot.Back], tail, body, worn[Slot.Outfit], head, worn[Slot.Neck] }) dog.Children.Add(part);
            foreach (var x in new[] { 57, 93 })
            {
                var paw = new Path { Data = Rounded(x - 9, EdgeY - 11, 18, 19, 9), Fill = fur, Stroke = isCat ? Paint("3B296333") : Theme.Solid(Theme.Rgb(0xEDD4C4)), StrokeThickness = 1 };
                coat[0].Add(paw);
                dog.Children.Add(paw);
            }
            dog.Children.Add(worn[Slot.Toy]);
        }

        private void BuildHead()
        {
            if (isCat) { BuildCatHead(); return; }
            Path face = Filled(Rounded(40, 33, 70, 62, 25), fur), patch = Filled(Oval(91, 68, 14, 17), patchColor);
            coat[0].Add(face);
            coat[1].Add(patch);
            coat[2].AddRange(ears.Select(e => e.Shape));
            var shapes = new UIElement[]
            {
                face, patch, Filled(Oval(49, 53, 5.5, 3.5), blush), Filled(Oval(101, 53, 5.5, 3.5), blush),
                Filled(Oval(75, 50, 16, 11.5), white), tongue, mouth, brows, Filled(Draw($"M69,58 Q75,61 81,58 Q82,53 75,51 Q68,53 69,58"), ink),
                eyes[0], shines[0], eyes[1], shines[1], ears[0], ears[1], worn[Slot.Glasses], worn[Slot.Hat]
            };
            foreach (var shape in shapes) head.Children.Add(shape);
            Fill(ears[0], Ear(x => x), caramel);
            Fill(ears[1], Ear(x => 150 - x), caramel);
        }

        private void BuildCatHead()
        {
            Path face = Filled(Rounded(35, 32, 80, 62, 30), fur), muzzle = Filled(Oval(75, 50, 18, 12.5), Paint("FFFFFF99"));
            // a cat's ears stand behind its head
            foreach (var ear in ears) head.Children.Add(ear);
            foreach (var shape in new[] { face, muzzle, Filled(Oval(49, 53, 5.5, 3.5), blush), Filled(Oval(101, 53, 5.5, 3.5), blush) }) head.Children.Add(shape);
            foreach (var part in new[] { tongue, mouth, brows }) head.Children.Add(part);
            head.Children.Add(Filled(Draw($"M70.5,57.5 Q75,59.5 79.5,57.5 Q79,53.5 75,52 Q71,53.5 70.5,57.5"), pink));
            for (var i = 0; i < 2; i++) { head.Children.Add(eyes[i]); head.Children.Add(shines[i]); }
            foreach (var (x, bottom) in new[] { (66, 83), (75, 80), (84, 83) }) { var stripe = Line(Draw($"M{x},92 L{x},{bottom}"), caramel, 4); stripes.Add(stripe); head.Children.Add(stripe); }
            foreach (var side in new[] { 1, -1 }) head.Children.Add(Line(Draw($"M{75 + side * 33},57 L{75 + side * 49},61 M{75 + side * 33},51 L{75 + side * 49},50"), ink, 1.8));
            for (var i = 0; i < 2; i++)
            {
                var mirror = i == 1 ? new MatrixTransform(-1, 0, 0, 1, W, 0) : Transform.Identity;
                var outer = Draw($"M35,68 L37.7,109 Q38,114 42.1,111.1 L71,91 Z").Clone();
                var inner = Draw($"M42,82 L42.9,103 Q43,106 45.4,104 L61,91 Z").Clone();
                outer.Transform = inner.Transform = mirror;
                Fill(ears[i], outer, fur);
                ears[i].Children.Add(Filled(inner, blush));
            }
            coat[0].Add(face);
            coat[0].AddRange(ears.Select(e => e.Shape));
            head.Children.Add(worn[Slot.Glasses]);
            head.Children.Add(worn[Slot.Hat]);
        }

        // MARK: the seal, one round dome with flippers in place of paws and ears

        private const double SealGirth = 1.36;
        private bool IsPup => pet == Pet.Seal && Wardrobe.Shared.SealStage == 0;

        /// <summary>Clothes are cut wider for it, and what it carries on its back reaches out past its sides.</summary>
        private double SealWidth(Wardrobe.Item item)
        {
            if (item.Slot == Slot.Outfit) return SealGirth;
            if (item.Slot != Slot.Back || item.Turns) return 1;
            var reach = worn[Slot.Back].Children.OfType<Path>().Max(p => Math.Max(p.Data.Bounds.Right - W / 2, W / 2 - p.Data.Bounds.Left) + (p.Stroke == null ? 0 : p.StrokeThickness / 2));
            return Math.Max(1, Math.Min(1.7, 66 / reach));
        }

        private void BuildSeal()
        {
            var edge = Paint("3B296333");
            tail.Pivot(126, 36);
            Fill(tail, Draw($"M125,36 C118,48 118,59 125,62 C132,62 136,55 135,49 C141,54 149,50 148,42 C147,34 138,29 130,30 Z"), fur);
            Path rump = Filled(Draw($"M92,14 L92,60 C116,64 136,48 137,32 C138,19 126,13 112,13 Z"), fur), body = Filled(Draw($"M27,46 C26,38 24,32 25,26 C27,14 40,12 75,12 C110,12 123,14 125,26 C126,32 124,38 123,46 Z"), fur);
            for (var i = 0; i < 2; i++)
            {
                ears[i].Pivot(i == 0 ? 50 : 100, 28);
                var mirror = i == 1 ? new MatrixTransform(-1, 0, 0, 1, W, 0) : Transform.Identity;
                Geometry flipper = Draw($"M51,26 C49,33 41,32 34,26 C27,21 20,16 20,11 C21,5 33,5 41,8 C49,11 53,18 51,26 Z").Clone(), toes = Draw($"M28,13.5 L32.5,17 M34,10.5 L37.5,14").Clone();
                flipper.Transform = toes.Transform = mirror;
                Fill(ears[i], flipper, fur);
                ears[i].Children.Add(Line(toes, edge, 1.4));
            }
            foreach (var path in new[] { tail.Shape, rump, ears[0].Shape, ears[1].Shape }) { path.Stroke = edge; path.StrokeThickness = 1; path.StrokeLineJoin = PenLineJoin.Round; }
            coat[0].AddRange(new[] { tail.Shape, rump, body, ears[0].Shape, ears[1].Shape });
            BuildSealHead();
            foreach (var part in new UIElement[] { tail, rump, worn[Slot.Back], body, worn[Slot.Outfit], head, worn[Slot.Neck], ears[0], ears[1], worn[Slot.Toy] }) dog.Children.Add(part);
        }

        private void BuildSealHead()
        {
            Path face = Filled(Draw($"M27,44 C26,76 45,99 75,99 C105,99 124,76 123,44 C121,29 29,29 27,44 Z"), fur), muzzle = Filled(Draw($"M75,58.5 C82,60 91,57 91.5,50 C92,42.5 81,39.5 75,43 C69,39.5 58,42.5 58.5,50 C59,57 68,60 75,58.5 Z"), fur);
            tuft.Data = IsPup ? Draw($"M66,95 C63,101 67,105 71,101 C71,108 78,110 79,102 C83,106 87,101 84,95 Z") : null;
            foreach (var side in new[] { -1, 1 }) sealBrows.Add(Filled(new EllipseGeometry(new Point(75 + side * 15.5, 80), 3.6, 2.3, new RotateTransform(Degree(-side * 0.45), 75 + side * 15.5, 80)), fur));
            var spots = IsPup ? new Path[0] : new[] { (110, 75, 3.4), (115, 66, 2.3), (103, 83, 2.3) }.Select(s => Filled(Oval(s.Item1, s.Item2, s.Item3, s.Item3 * 0.85), fur)).ToArray();
            coat[0].AddRange(new[] { face, tuft });
            coat[1].Add(muzzle);
            coat[2].AddRange(spots.Concat(sealBrows));
            var shapes = new UIElement[] { tuft, face, Filled(Draw($"M42,77 C45,84 50,88.5 56,90.6 C58,91.4 57.4,93.6 55.2,93 C48,91 42.5,85.5 39.6,78.4 C39,76.4 41.2,75.2 42,77 Z"), Paint("FFFFFF80")) }.Concat(spots).Concat(sealBrows)
                .Concat(new UIElement[] { Filled(Oval(45, 53, 7, 4.4), blush), Filled(Oval(105, 53, 7, 4.4), blush), muzzle });
            foreach (var shape in shapes) head.Children.Add(shape);
            foreach (var side in new[] { 1, -1 }) head.Children.Add(Line(Draw($"M{75 + side * 24},49.5 Q{75 + side * 30},51 {75 + side * 35},49 M{75 + side * 24},45 Q{75 + side * 30},44 {75 + side * 35},40.5"), Paint("3B296366"), 1.4));
            foreach (var part in new UIElement[] { tongue, mouth, brows, Filled(Draw($"M70.6,57.6 C72.4,59.4 77.6,59.4 79.4,57.6 C80.6,55 77.2,52.6 75,52.6 C72.8,52.6 69.4,55 70.6,57.6 Z"), ink), eyes[0], shines[0], eyes[1], shines[1], worn[Slot.Glasses], worn[Slot.Hat] }) head.Children.Add(part);
        }

        // MARK: the rabbit, with long ears, one of them folded, and a ball of a tail

        private const double RabbitTop = 140;
        private static readonly string[] rabbitCoat = { "FFFFFF", "FFE3EA", "FFB9CB" };

        private void BuildRabbit()
        {
            var edge = Paint("3B296333");
            tail.Pivot(106, 28);
            ears[0].Pivot(58, 88);
            ears[1].Pivot(92, 88);
            Fill(tail, Draw($"M103,25 C99,31 102,38 108,38 C111,43 119,43 121,38 C127,37 129,30 125,26 C126,19 119,15 114,18 C108,15 102,19 103,25 Z"), fur);
            Fill(ears[0], Draw($"M46,86 C38,102 33,124 41,135 C46,142 57,139 62,124 C66,112 68,100 69,88 Z"), fur);
            Fill(ears[1], Draw($"M81,88 C81,102 83,112 88,121 C92,129 104,130 109,122 C113,114 109,98 104,86 Z"), fur);
            Path body = Filled(Draw($"M44,28 C43,42 55,52 75,52 C95,52 107,42 106,28 C105,18 95,14 75,14 C55,14 45,18 44,28 Z"), fur), flap = Filled(Draw($"M87,119 C90,131 103,136 114,129 C125,121 131,106 126,99 C121,93 113,99 108,106 C102,114 94,117 87,119 Z"), fur),
                inner = Filled(Draw($"M52,90 C45,104 41,122 46,130 C49,134 54,131 57,121 C60,111 62,100 62,90 Z"), pink), foldedInner = Filled(Draw($"M88,90 C88,102 90,110 94,116 C97,120 102,118 103,113 C104,106 101,97 98,90 Z"), pink);
            ears[0].Children.Add(inner);
            ears[1].Children.Add(foldedInner);
            ears[1].Children.Add(flap);
            Path face = Filled(Draw($"M33,55 C33,80 50,97 75,97 C100,97 117,80 117,55 C116,38 98,31 75,31 C52,31 34,38 33,55 Z"), fur);
            var paws = new[] { 57, 93 }.Select(x => Filled(Oval(x, 16, 11, 8.6), fur)).ToArray();
            foreach (var path in new[] { tail.Shape, flap, ears[0].Shape, ears[1].Shape }.Concat(paws)) { path.Stroke = edge; path.StrokeThickness = 1; path.StrokeLineJoin = PenLineJoin.Round; }
            teeth.Data = Draw($"M71,46 L71,42 Q71,40.4 72.6,40.4 L73.4,40.4 Q75,40.4 75,42 L75,48.5 M75,48.5 L75,42 Q75,40.4 76.6,40.4 L77.4,40.4 Q79,40.4 79,42 L79,46");
            teeth.Fill = white;
            teeth.Stroke = Paint("3B296366");
            coat[0].AddRange(new[] { tail.Shape, body, face, flap, ears[0].Shape, ears[1].Shape }.Concat(paws));
            coat[2].AddRange(new[] { inner, foldedInner });
            var nose = Filled(Draw($"M71,57.4 C72.6,59 77.4,59 79,57.4 C80,55.4 77,53 75,53 C73,53 70,55.4 71,57.4 Z"), pink);
            foreach (var part in new UIElement[] { ears[0], ears[1], face, Filled(Oval(47, 52, 7.4, 4.8), blush), Filled(Oval(103, 52, 7.4, 4.8), blush), tongue, teeth, mouth, brows, nose, eyes[0], shines[0], eyes[1], shines[1], worn[Slot.Glasses], worn[Slot.Hat] }) head.Children.Add(part);
            foreach (var part in new UIElement[] { worn[Slot.Back], tail, body, worn[Slot.Outfit], head, worn[Slot.Neck], paws[0], paws[1], worn[Slot.Toy] }) dog.Children.Add(part);
        }

        // MARK: the hamster, all cheeks, with round ears and a white face and belly

        private const double HamsterGirth = 1.26;
        private static readonly string[] hamsterCoat = { "F7BC78", "FFFFFF", "E89A55" };

        private void BuildHamster()
        {
            tail.Pivot(109, 22);
            Fill(tail, Oval(114, 23, 7, 5.6), fur);
            for (var i = 0; i < 2; i++)
            {
                double x = i == 0 ? 46 : 104;
                ears[i].Pivot(i == 0 ? 48 : 102, 82);
                Fill(ears[i], Oval(x, 90, 12.5, 12.5), fur);
                ears[i].Children.Add(Filled(Oval(x, 90, 7.6, 7.6), blush));
            }
            Path body = Filled(Draw($"M37,29 C36,46 52,54 75,54 C98,54 114,46 113,29 C112,16 97,12 75,12 C53,12 38,16 37,29 Z"), fur), belly = Filled(Oval(75, 30, 26, 17.4), fur),
                skin = Filled(Draw($"M30,53 C29,72 43,95 75,95 C107,95 121,72 120,53 C119,37 98,31 75,31 C52,31 31,37 30,53 Z"), fur),
                face = Filled(Draw($"M75,89 C71,83 71,73 66,66 C58,61 45,62 40,52 C38,40 56,33 75,33 C94,33 112,40 110,52 C105,62 92,61 84,66 C79,73 79,83 75,89 Z"), fur),
                nose = Filled(Draw($"M71,57.4 C72.6,59 77.4,59 79,57.4 C80,55.4 77,53 75,53 C73,53 70,55.4 71,57.4 Z"), pink);
            var paws = new[] { 57, 93 }.Select(x => Filled(Oval(x, 15, 10.5, 7.6), fur)).ToArray();
            foreach (var path in new[] { tail.Shape, ears[0].Shape, ears[1].Shape }.Concat(paws)) { path.Stroke = Paint("3B296333"); path.StrokeThickness = 1; }
            coat[0].AddRange(new[] { body, skin });
            coat[1].AddRange(new[] { belly, face }.Concat(paws));
            coat[2].AddRange(new[] { tail.Shape, ears[0].Shape, ears[1].Shape });
            foreach (var part in new UIElement[] { ears[0], ears[1], skin, face, Filled(Oval(43.5, 50, 8.6, 5.8), blush), Filled(Oval(106.5, 50, 8.6, 5.8), blush), tongue, mouth, brows, nose, eyes[0], shines[0], eyes[1], shines[1], worn[Slot.Glasses], worn[Slot.Hat] }) head.Children.Add(part);
            foreach (var part in new UIElement[] { worn[Slot.Back], tail, body, belly, worn[Slot.Outfit], head, worn[Slot.Neck], paws[0], paws[1], worn[Slot.Toy] }) dog.Children.Add(part);
        }

        private static Path Line(Geometry shape, Brush color, double width) => new Path { Data = shape, Stroke = color, StrokeThickness = width, StrokeStartLineCap = PenLineCap.Round, StrokeEndLineCap = PenLineCap.Round, StrokeLineJoin = PenLineJoin.Round };

        private static Geometry Ear(Func<double, double> x) => Draw(
            $"M{x(57)},95 C{x(51)},101 {x(39)},99 {x(33)},88 C{x(28)},79 {x(27)},69 {x(32)},65 C{x(37)},61 {x(43)},66 {x(46)},74 C{x(49)},81 {x(62)},83 {x(57)},95 Z");

        private static void Fill(Part part, Geometry? shape, Brush color) { part.Shape.Data = shape; part.Shape.Fill = color; part.Shape.Stroke = null; }
        private static void Stroke(Part part, Geometry? shape, Brush color, double width)
        {
            var path = part.Shape;
            path.Data = shape;
            path.Fill = null;
            path.Stroke = color;
            path.StrokeThickness = width;
            path.StrokeStartLineCap = path.StrokeEndLineCap = PenLineCap.Round;
            path.StrokeLineJoin = PenLineJoin.Round;
        }

        // MARK: expressions

        private static double Of(Mood mood, params (Mood mood, double value)[] values) => values.FirstOrDefault(v => v.mood == mood).value;

        private void Pose(Mood mood)
        {
            PoseEyes(mood);
            PoseMouth(mood);
            PoseBrows(mood);
            PoseEars(mood);
            tail.Pose.Angle = Degree(Of(mood, (Mood.Sad, -0.95), (Mood.Weak, -0.95), (Mood.Sleeping, -0.7), (Mood.Sleepy, -0.4))) / (pet == Pet.Seal ? 2 : 1);
            head.Place.Y = Of(mood, (Mood.Sleeping, -7), (Mood.Weak, -6), (Mood.Sad, -3), (Mood.Sleepy, -2));
            head.Pose.Angle = Degree(Of(mood, (Mood.Curious, 0.2), (Mood.Weak, 0.14), (Mood.Sleeping, 0.1)));
        }

        private void PoseEars(Mood mood)
        {
            var angle = Of(mood, (Mood.Excited, -0.35), (Mood.Playful, -0.15), (Mood.Sad, 0.22), (Mood.Weak, 0.26), (Mood.Sleeping, 0.12), (Mood.Sleepy, 0.1));
            // long ears fall further, and make room for a hat
            if (pet == Pet.Rabbit) angle = (angle < 0 ? angle * 0.3 : angle * 2.6) + (HasHat ? 0.42 : 0);
            ears[0].Pose.Angle = Degree(angle);
            ears[1].Pose.Angle = -Degree(angle);
        }

        private void PoseEyes(Mood mood)
        {
            for (var i = 0; i < 2; i++)
            {
                double x = eyeCenters[i].X, y = eyeCenters[i].Y;
                shines[i].Shape.Data = null;
                switch (mood)
                {
                    case Mood.Playful: case Mood.Excited: Stroke(eyes[i], Arc(x, y, 7), ink, 3); break;
                    case Mood.Sleeping: Stroke(eyes[i], Arc(x, y, -6), ink, 2.6); break;
                    case Mood.Sleepy: Fill(eyes[i], Draw($"M{x - 5.5},{y} L{x + 5.5},{y} C{x + 5},{y - 7.5} {x - 5},{y - 7.5} {x - 5.5},{y}"), ink); break;
                    case Mood.Weak: Stroke(eyes[i], Draw($"M{x - 4.6},{y - 4.6} L{x + 4.6},{y + 4.6} M{x - 4.6},{y + 4.6} L{x + 4.6},{y - 4.6}"), ink, 2.8); break;
                    case Mood.Love: Fill(eyes[i], Heart(x, y, 7.5), pink); break;
                    default:
                        var big = mood == Mood.Sad;
                        if (HasBigEyes)
                        {
                            Fill(eyes[i], Oval(x, y, pet == Pet.Seal ? 7.4 : 7, 8.2), ink);
                            Fill(shines[i], new GeometryGroup { FillRule = FillRule.Nonzero, Children = { Oval(x + 2.4, y + 3, big ? 3.4 : 2.9, big ? 3.4 : 2.9), Oval(x - 2.6, y - 3, big ? 2 : 1.5, big ? 2 : 1.5), Oval(x + 2.8, y - 3.8, 0.8, 0.8) } }, white);
                            break;
                        }
                        Fill(eyes[i], Oval(x, y, 5, 6.5), ink);
                        Fill(shines[i], new GeometryGroup { Children = { Oval(x + 1.7, y + 2.6, big ? 2.5 : 1.9, big ? 2.5 : 1.9), Oval(x - 1.6, y - 2.6, big ? 1.5 : 0.9, big ? 1.5 : 0.9) } }, white);
                        break;
                }
            }
        }

        private static Geometry Arc(double x, double y, double bend) => Draw($"M{x - 5.5},{y - bend * 0.25} Q{x},{y + bend} {x + 5.5},{y - bend * 0.25}");
        private static Geometry Heart(double x, double y, double r) => Draw(
            $"M{x},{y - r} C{x - r * 1.9},{y + r * 0.3} {x - r * 0.7},{y + r * 1.5} {x},{y + r * 0.5} C{x + r * 0.7},{y + r * 1.5} {x + r * 1.9},{y + r * 0.3} {x},{y - r}");

        private void PoseMouth(Mood mood)
        {
            tongue.Shape.Data = null;
            teeth.Visibility = mood == Mood.Happy ? Visibility.Visible : Visibility.Hidden;
            switch (mood)
            {
                case Mood.Sad: Stroke(mouth, Draw($"M69,43 Q75,50 81,43"), ink, 2.4); break;
                case Mood.Weak: Stroke(mouth, Draw($"M66,46 Q69,50 72,46 Q75,42 78,46 Q81,46 84,46"), ink, 2.4); break;
                case Mood.Sleepy: Fill(mouth, Oval(75, 45, 3.6, 4.2), ink); break;
                case Mood.Curious: Fill(mouth, Oval(75, 45.5, 2.4, 2.4), ink); break;
                default: Stroke(mouth, HasBigEyes ? Draw($"M68,49.5 Q71.5,43.5 75,50 Q78.5,43.5 82,49.5") : Draw($"M66,49 Q70.5,42 75,49.5 Q79.5,42 84,49"), ink, 2.4); break;
            }
            if (mood != Mood.Playful && mood != Mood.Excited && mood != Mood.Love) return;
            var length = mood == Mood.Excited ? 12 : 8.5;
            Fill(tongue, Rounded(70.8, 48 - length, 8.4, length, 4.2), pink);
        }

        private void PoseBrows(Mood mood)
        {
            foreach (var brow in sealBrows) brow.Visibility = mood == Mood.Sad || mood == Mood.Curious ? Visibility.Hidden : Visibility.Visible;
            if (mood != Mood.Sad && mood != Mood.Curious) { brows.Shape.Data = null; return; }
            double inner = mood == Mood.Sad ? 80 : 77, raise = mood == Mood.Curious ? 4 : 0;
            Stroke(brows, Draw($"M55,76 L64,{inner} M86,{inner + raise} L95,{76 + raise}"), ink, 2.2);
        }

        // MARK: movements

        private static readonly KeySpline easeInOut = new KeySpline(0.42, 0, 0.58, 1), easeOut = new KeySpline(0, 0, 0.58, 1), easeIn = new KeySpline(0.42, 0, 1, 1);
        private static double Degree(double radians) => radians * 180 / Math.PI;
        private static double[] Degrees(params double[] radians) => radians.Select(Degree).ToArray();

        private DoubleAnimationUsingKeyFrames Frames(double[] values, double[] times, double seconds, bool forever, Func<double, double, KeySpline>? ease = null)
        {
            var animation = new DoubleAnimationUsingKeyFrames { Duration = TimeSpan.FromSeconds(seconds), FillBehavior = FillBehavior.Stop };
            // two puppies moving in lockstep look mechanical
            animation.SpeedRatio = mirrored ? 0.9 : 1;
            if (forever) animation.RepeatBehavior = RepeatBehavior.Forever;
            for (var i = 0; i < values.Length; i++)
                animation.KeyFrames.Add(new SplineDoubleKeyFrame(values[i], KeyTime.FromPercent(times[i]), i == 0 ? easeInOut : ease?.Invoke(values[i - 1], values[i]) ?? easeInOut));
            Timeline.SetDesiredFrameRate(animation, 40);
            return animation;
        }

        /// <summary>Heights of a jump, alternating ground and top: fast off the ground, slow at the top.</summary>
        private DoubleAnimationUsingKeyFrames Bounce(double[] heights, double[] times, double seconds, bool forever) => Frames(heights, times, seconds, forever, (from, to) => to > from ? easeOut : easeIn);

        private void Turn(Part part, double[] radians, double[] times, double seconds) => part.Turn.BeginAnimation(RotateTransform.AngleProperty, Frames(Degrees(radians), times, seconds, true));
        private void Sway(Part part, double amount, double seconds) => Turn(part, new[] { 0, amount, 0, -amount, 0 }, new[] { 0, 0.25, 0.5, 0.75, 1 }, seconds);
        private void StretchY(Part part, double[] values, double[] times, double seconds) => part.Stretch.BeginAnimation(ScaleTransform.ScaleYProperty, Frames(values, times, seconds, true));
        private void Grow(Part part, double[] values, double[] times, double seconds)
        {
            StretchY(part, values, times, seconds);
            part.Stretch.BeginAnimation(ScaleTransform.ScaleXProperty, Frames(values, times, seconds, true));
        }
        private void MoveY(Part part, double[] values, double[] times, double seconds) => part.Move.BeginAnimation(TranslateTransform.YProperty, Frames(values, times, seconds, true));
        private void BounceForever(double[] heights, double[] times, double seconds) => dog.Move.BeginAnimation(TranslateTransform.YProperty, Bounce(heights, times, seconds, true));
        private void Breathe(double seconds) => StretchY(dog, new[] { 1, 1.025, 1 }, new[] { 0, 0.5, 1 }, seconds);
        private void Blink(double seconds) { foreach (var part in eyes.Concat(shines)) StretchY(part, new[] { 1, 1, 0.08, 1, 1 }, new[] { 0, 0.9, 0.93, 0.97, 1 }, seconds); }
        private void FlapEars(double amount, double seconds)
        {
            Turn(ears[0], new[] { 0, -amount, 0 }, new[] { 0, 0.5, 1 }, seconds);
            Turn(ears[1], new[] { 0, amount, 0 }, new[] { 0, 0.5, 1 }, seconds);
        }
        private void Pant(double seconds) => StretchY(tongue, new[] { 1, 1.18, 1 }, new[] { 0, 0.5, 1 }, seconds);

        private void Animate(Mood mood)
        {
            switch (mood)
            {
                case Mood.Happy:
                    Sway(tail, 0.25, 0.9);
                    BounceForever(new[] { 0, 0, 20.0, 0, 9, 0 }, new[] { 0, 0.62, 0.76, 0.88, 0.95, 1 }, 2.2);
                    Breathe(2.4);
                    Blink(3.4);
                    break;
                case Mood.Playful:
                    Sway(tail, 0.5, 0.32);
                    Sway(head, 0.05, 0.64);
                    FlapEars(0.18, 0.4);
                    Pant(0.4);
                    break;
                case Mood.Excited:
                    Sway(tail, 0.65, 0.2);
                    Sway(head, 0.09, 0.36);
                    FlapEars(0.4, 0.26);
                    Pant(0.24);
                    BounceForever(new[] { 0, 26.0, 0 }, new[] { 0, 0.5, 1 }, 0.46);
                    break;
                case Mood.Curious:
                    Turn(head, new[] { 0, 0, -0.4, -0.4, 0 }, new[] { 0, 0.35, 0.5, 0.85, 1 }, 2.8);
                    Sway(tail, 0.15, 1.4);
                    Blink(2.6);
                    break;
                case Mood.Love:
                    Sway(tail, 0.45, 0.4);
                    Sway(head, 0.08, 1.2);
                    foreach (var eye in eyes) Grow(eye, new[] { 1, 1.22, 1 }, new[] { 0, 0.4, 1 }, 0.6);
                    Pant(0.6);
                    break;
                case Mood.Sad:
                    Sway(head, 0.06, 3.2);
                    Breathe(3.2);
                    Blink(2.8);
                    break;
                case Mood.Sleepy:
                    MoveY(head, new[] { 0, -6.0, -6, 0, 0 }, new[] { 0, 0.45, 0.55, 0.65, 1 }, 2.6);
                    Grow(mouth, new[] { 0.6, 1.7, 1.7, 0.6, 0.6 }, new[] { 0, 0.3, 0.45, 0.6, 1 }, 2.6);
                    break;
                case Mood.Weak:
                    Breathe(3.6);
                    Sway(head, 0.05, 3.6);
                    break;
                case Mood.Sleeping:
                    Breathe(3);
                    MoveY(head, new[] { 0, 1.6, 0 }, new[] { 0, 0.5, 1 }, 3);
                    break;
            }
        }

        // MARK: little things floating around

        private void AddEffects(Mood mood)
        {
            switch (mood)
            {
                case Mood.Sleeping: AddLetters(new[] { "z", "z", "Z" }, 108, 88); break;
                case Mood.Curious: AddLetters(new[] { "?" }, 136, 98); break;
                case Mood.Love:
                    var sizes = new[] { 6, 4.5, 5.5 };
                    var xs = new[] { 30, 118, 106 };
                    for (var i = 0; i < 3; i++) AddFloating(Filled(Heart(0, 0, sizes[i]), pink), xs[i], 88 + i * 5, i, 3, Animated);
                    break;
                case Mood.Excited: AddSparkles(); break;
                case Mood.Sad: AddTear(); break;
                case Mood.Weak: AddEmptyBattery(); break;
            }
        }

        private Part AddFloating(FrameworkElement shape, double x, double y, int index, int count, bool animated)
        {
            var part = new Part(0, 0);
            part.Children.Add(shape);
            part.Place.X = x;
            part.Place.Y = y;
            effects.Children.Add(part);
            if (!animated) return part;
            const double duration = 2.1;
            var start = TimeSpan.FromSeconds(-duration * index / count);
            DoubleAnimationUsingKeyFrames Late(double[] values, double[] times) { var frames = Frames(values, times, duration, true); frames.BeginTime = start; return frames; }
            part.Move.BeginAnimation(TranslateTransform.YProperty, Late(new[] { 0, 24.0 }, new[] { 0, 1.0 }));
            part.Move.BeginAnimation(TranslateTransform.XProperty, Late(new[] { 0, 5.0, 0, 5 }, new[] { 0, 0.33, 0.66, 1 }));
            part.BeginAnimation(OpacityProperty, Late(new[] { 0, 1.0, 1, 0 }, new[] { 0, 0.2, 0.65, 1 }));
            return part;
        }

        private void AddLetters(string[] letters, double x, double y)
        {
            for (var i = 0; i < letters.Length; i++)
            {
                var text = new TextBlock
                {
                    Text = letters[i], FontSize = letters.Length == 1 ? 24 : 13 + i * 3, FontWeight = FontWeights.ExtraBold, Foreground = lilac, Width = 26, TextAlignment = TextAlignment.Center,
                    RenderTransform = new TransformGroup { Children = { new ScaleTransform(mirrored ? -1 : 1, -1), new TranslateTransform(mirrored ? 13 : -13, 15) } }
                };
                var step = Animated ? i * 5 : i * 10;
                var part = AddFloating(text, x + step, y + (Animated ? 0 : step), i, letters.Length, Animated && letters.Length > 1);
                if (Animated && letters.Length == 1) MoveY(part, new[] { 0, 5.0, 0 }, new[] { 0, 0.5, 1 }, 1.1);
            }
        }

        private void AddSparkles()
        {
            var places = new[] { new Point(26, 102), new Point(124, 106), new Point(18, 72), new Point(134, 78) };
            for (var i = 0; i < places.Length; i++)
            {
                double r = i % 2 == 0 ? 7 : 5;
                var star = AddFloating(Filled(Draw($"M0,{r} Q0,0 {r},0 Q0,0 0,{-r} Q0,0 {-r},0 Q0,0 0,{r}"), gold), places[i].X, places[i].Y, 0, 1, false);
                if (!Animated) continue;
                foreach (var side in new[] { ScaleTransform.ScaleXProperty, ScaleTransform.ScaleYProperty })
                {
                    var twinkle = Frames(new[] { 0.2, 1.1, 0.2 }, new[] { 0, 0.5, 1 }, 0.6, true);
                    twinkle.BeginTime = TimeSpan.FromSeconds(-i * 0.17);
                    star.Stretch.BeginAnimation(side, twinkle);
                }
            }
        }

        private void AddEmptyBattery()
        {
            var shell = new Canvas();
            var frame = Filled(Rounded(0, 0, 24, 14, 4), white);
            frame.Stroke = ink;
            frame.StrokeThickness = 2.2;
            var rest = Filled(Rounded(2.6, 2.6, 5, 8.8, 1.6), Theme.Solid(Theme.Rgb(0xF24D59)));
            foreach (var part in new[] { frame, Filled(Rounded(24.5, 4, 3, 6, 1.2), ink), rest }) shell.Children.Add(part);
            var battery = AddFloating(shell, 112, 100, 0, 1, false);
            if (!Animated) return;
            MoveY(battery, new[] { 0, 4.0, 0 }, new[] { 0, 0.5, 1 }, 1.8);
            rest.BeginAnimation(OpacityProperty, Frames(new[] { 1, 1, 0.15, 1 }, new[] { 0, 0.4, 0.7, 1 }, 1.2, true));
        }

        private void AddTear()
        {
            var tear = AddFloating(Filled(Draw($"M0,6 C5,0 4,-4 0,-4 C-4,-4 -5,0 0,6"), tearColor), 55, 53, 0, 1, false);
            if (!Animated) return;
            MoveY(tear, new[] { 0, 0, -20.0 }, new[] { 0, 0.45, 1 }, 2);
            tear.BeginAnimation(OpacityProperty, Frames(new[] { 0, 1.0, 1, 0 }, new[] { 0, 0.25, 0.75, 1 }, 2, true));
        }
    }
}
