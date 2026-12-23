using System;
using System.Collections.Generic;
using System.Linq;

namespace AmysTab.Core
{
    /// <summary>Tiles in centered rows, as large as the screen allows.</summary>
    public sealed class GridLayout
    {
        public const double Header = 30, Padding = 10, Gap = 6;
        private const double MinAspect = 0.62, MaxAspect = 2.1;
        public readonly List<Box> Tiles = new List<Box>();
        public readonly List<int> Rows = new List<int>();
        public double Width { get; private set; }
        public double Height { get; private set; }
        public double PictureHeight { get; private set; }

        /// <summary>Small, medium or large: what the user chose, or else what suits the number of windows.</summary>
        public static int Step(int? chosen, int windows) => chosen ?? (windows <= 4 ? 2 : windows <= 10 ? 1 : 0);

        public static GridLayout Fit(IReadOnlyList<double> aspects, double maxWidth, double maxHeight, double largest)
        {
            GridLayout? layout = null;
            for (var height = largest; height >= 40; height -= 10)
            {
                layout = Place(aspects, maxWidth, height);
                if (layout.Height <= maxHeight) break;
            }
            return layout ?? new GridLayout();
        }

        private static GridLayout Place(IReadOnlyList<double> aspects, double maxWidth, double pictureHeight)
        {
            var layout = new GridLayout { PictureHeight = pictureHeight };
            double x = 0, y = 0, tileHeight = pictureHeight + Header + Padding * 2;
            var row = 0;
            foreach (var aspect in aspects)
            {
                var width = Math.Round(Math.Max(MinAspect, Math.Min(MaxAspect, aspect)) * pictureHeight) + Padding * 2;
                if (x > 0 && x + width > maxWidth) { x = 0; y += tileHeight + Gap; row++; }
                layout.Tiles.Add(new Box(x, y, width, tileHeight));
                layout.Rows.Add(row);
                x += width + Gap;
            }
            if (layout.Tiles.Count == 0) return layout;
            layout.Width = layout.Tiles.Max(t => t.Right);
            layout.Height = y + tileHeight;
            foreach (var r in layout.Rows.Distinct().ToList())
            {
                var indexes = Enumerable.Range(0, layout.Tiles.Count).Where(i => layout.Rows[i] == r).ToList();
                var shift = (layout.Width - layout.Tiles[indexes[indexes.Count - 1]].Right) / 2;
                foreach (var i in indexes) layout.Tiles[i] = layout.Tiles[i].MoveTo(layout.Tiles[i].X + shift, layout.Tiles[i].Y);
            }
            return layout;
        }

        /// <summary>One tile per row, for the style that shows titles only.</summary>
        public static GridLayout List(int count, double width, double maxHeight, double rowHeight)
        {
            var layout = new GridLayout();
            if (count == 0) return layout;
            var height = Math.Min(rowHeight, Math.Max(20, maxHeight / count));
            for (var i = 0; i < count; i++) { layout.Tiles.Add(new Box(0, i * height, width, height)); layout.Rows.Add(i); }
            layout.Width = width;
            layout.Height = height * count;
            return layout;
        }

        /// <summary>The tile straight above (-1) or below (1), going around at the ends.</summary>
        public int Vertical(int index, int direction)
        {
            var rows = Rows.Count == 0 ? 0 : Rows[Rows.Count - 1] + 1;
            if (rows < 2 || index < 0 || index >= Tiles.Count) return index;
            var target = (Rows[index] + direction + rows) % rows;
            return Enumerable.Range(0, Tiles.Count).Where(i => Rows[i] == target).OrderBy(i => Math.Abs(Tiles[i].MidX - Tiles[index].MidX)).First();
        }
    }

    /// <summary>Places a split group's windows above its tile, and the search box out of their way.</summary>
    public static class PickerLayout
    {
        /// <summary>The picker reaches into the tile a little, so the pointer never crosses a gap on its way up.</summary>
        private const double Overlap = 8, DodgeGap = 14, MinSearchWidth = 180;

        public static Box Place(double width, double height, Box tile, Box screen)
        {
            var x = Math.Min(Math.Max(tile.MidX - width / 2, screen.X), Math.Max(screen.X, screen.Right - width));
            var y = tile.Y + Overlap - height;
            return new Box(x, y >= screen.Y ? y : tile.Bottom - Overlap, width, height);
        }

        /// <summary>Where the search box goes when the picker would cover it; null when neither side has room.</summary>
        public static Box? Dodge(Box home, Box picker, Box bounds)
        {
            if (!home.Intersects(picker)) return home;
            double right = Math.Max(home.X, picker.Right + DodgeGap), leftEdge = Math.Min(home.Right, picker.X - DodgeGap);
            double rightWidth = Math.Min(home.Width, bounds.Right - DodgeGap - right), leftWidth = Math.Min(home.Width, leftEdge - bounds.X - DodgeGap);
            var free = new[] { new Box(right, home.Y, rightWidth, home.Height), new Box(leftEdge - leftWidth, home.Y, leftWidth, home.Height) }
                .Where(b => b.Width >= MinSearchWidth).OrderByDescending(b => b.Width).ThenBy(b => Math.Abs(b.MidX - home.MidX)).ToList();
            return free.Count == 0 ? (Box?)null : free[0];
        }
    }

    /// <summary>Where the puppies sit on the switcher's top edge. Same rules as the Mac app, see PuppySpecs.md.</summary>
    public sealed class PuppyLayout
    {
        public const double CanvasWidth = 150, CanvasHeight = 178, FullScale = 1.45, BodyHeight = 96, EdgeY = 18;
        private const double ComfortableScale = 1.05, SideGap = 4, SideMargin = 20, CornerLean = 0.15, BoxGap = 6;
        public readonly double Scale;
        public readonly Box Right;
        public readonly Box? Left;
        public readonly bool IsBeside;
        private PuppyLayout(double scale, Box right, Box? left, bool isBeside = false) { Scale = scale; Right = right; Left = left; IsBeside = isBeside; }

        /// <summary>`headroom`: from the edge to the top of the tallest hat or name. Under a switcher that reaches too close to the
        /// top of the screen, the puppies stand on both sides of it instead, on the same floor.</summary>
        public static PuppyLayout Fit(Box switcher, Box screen, double corner, double headroom = BodyHeight)
        {
            var above = Math.Min(FullScale, (switcher.Y - screen.Y) / headroom);
            var beside = Math.Min(FullScale, (Math.Min(switcher.X - screen.X, screen.Right - switcher.Right) - SideGap * 2) / CanvasWidth);
            if (above < ComfortableScale && beside >= 0.9 && beside > above)
            {
                double wide = CanvasWidth * beside, tall = CanvasHeight * beside, floor = switcher.Bottom + EdgeY * beside - tall;
                return new PuppyLayout(beside, new Box(switcher.Right + SideGap, floor, wide, tall), new Box(switcher.X - SideGap - wide, floor, wide, tall), true);
            }
            var scale = Math.Max(0.6, above);
            double width = CanvasWidth * scale, height = CanvasHeight * scale, y = switcher.Y + EdgeY * scale - height, inset = corner - SideMargin * scale;
            var right = new Box(Math.Max(switcher.X, switcher.Right - inset - width), y, width, height);
            var left = new Box(switcher.X + inset, y, width, height);
            return new PuppyLayout(scale, right, left.Right <= right.X ? left : (Box?)null);
        }

        /// <summary>A puppy the box would hide moves to its own corner, else right beside the box, else on top of it.</summary>
        public PuppyLayout Avoiding(Box box, Box switcher, double screenTop)
        {
            if (IsBeside) return this;
            var right = Seat(Right, Left, box, switcher, screenTop, false);
            return new PuppyLayout(Scale, right, Left is Box l ? Seat(l, right, box, switcher, screenTop, true) : (Box?)null);
        }

        private Box Seat(Box home, Box? other, Box box, Box switcher, double screenTop, bool onLeft)
        {
            double edge = home.Bottom - EdgeY * Scale, margin = SideMargin * Scale, body = home.Width - margin * 2;
            if (box.Y >= edge || home.X + margin >= box.Right || home.Right - margin <= box.X) return home;
            // the paws still rest on the edge when the body leans out this far
            double lean = body * CornerLean, first = switcher.X - lean, last = switcher.Right + lean - body;
            var corner = onLeft ? Math.Max(first, box.X - BoxGap - body) : Math.Min(last, box.Right + BoxGap);
            var beside = onLeft ? box.Right + BoxGap : box.X - BoxGap - body;
            foreach (var x in new[] { corner, beside })
            {
                var clearOfBox = x + body <= box.X || x >= box.Right;
                var clearOfOther = !(other is Box o) || x + body <= o.X + margin || x >= o.Right - margin;
                if (x >= first && x <= last && clearOfBox && clearOfOther) return home.MoveTo(x - margin, home.Y);
            }
            if (box.Y - BodyHeight * Scale < screenTop) return home;
            var top = Math.Min(Math.Max(home.X, box.X), Math.Max(box.X, box.Right - home.Width));
            return home.MoveTo(top, box.Y + EdgeY * Scale - home.Height);
        }
    }
}
