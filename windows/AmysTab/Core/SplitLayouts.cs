using System;
using System.Collections.Generic;
using System.Linq;

namespace AmysTab.Core
{
    /// <summary>The ways to lay windows out side by side that the Group button offers. Same as the Mac app's SplitLayout.</summary>
    public sealed class SplitLayout
    {
        /// <summary>Parts of the screen, in the order the windows are picked.</summary>
        public readonly IReadOnlyList<Box> Cells;
        private SplitLayout(params Box[][] rows) { Cells = rows.SelectMany(r => r).ToList(); }

        public static readonly SplitLayout Quarters = new SplitLayout(Row(2, 0, 0.5), Row(2, 0.5, 0.5));
        public static readonly IReadOnlyList<SplitLayout> All = new[]
        {
            new SplitLayout(Row(2)),
            new SplitLayout(new[] { new Box(0, 0, 2 / 3.0, 1), new Box(2 / 3.0, 0, 1 / 3.0, 1) }),
            new SplitLayout(Row(3)),
            new SplitLayout(new[] { new Box(0, 0, 0.5, 1), new Box(0.5, 0, 0.5, 0.5), new Box(0.5, 0.5, 0.5, 0.5) }),
            Quarters,
            new SplitLayout(Row(2, 0, 0.5), Row(3, 0.5, 0.5)),
            new SplitLayout(Row(3, 0, 0.5), Row(3, 0.5, 0.5))
        };

        private static Box[] Row(int count, double y = 0, double height = 1) => Enumerable.Range(0, count).Select(i => new Box(i / (double)count, y, 1.0 / count, height)).ToArray();

        /// <summary>Neighbors share their edge exactly, whatever the rounding.</summary>
        public List<Box> Frames(Box area) => Cells.Select(cell =>
        {
            double left = Math.Round(area.X + cell.X * area.Width), right = Math.Round(area.X + cell.Right * area.Width);
            double top = Math.Round(area.Y + cell.Y * area.Height), bottom = Math.Round(area.Y + cell.Bottom * area.Height);
            return new Box(left, top, right - left, bottom - top);
        }).ToList();
    }

    /// <summary>Groups made by hand. They hold even when an app refuses to shrink as much as its place asks for, until one of their windows is moved, resized, minimized or closed.</summary>
    public sealed class SplitPins
    {
        private sealed class Pin { public Dictionary<long, Box> Frames = null!; public bool IsSettled; public double Since; }
        /// <summary>Seconds given to the apps to take their places.</summary>
        private const double Settling = 3;
        private const double Near = 40, Tolerance = 4;
        private readonly List<Pin> pins = new List<Pin>();

        public void Add(Dictionary<long, Box> frames, double now)
        {
            pins.RemoveAll(p => p.Frames.Keys.Any(frames.ContainsKey));
            pins.Add(new Pin { Frames = frames, Since = now });
        }

        public List<List<long>> Current(IEnumerable<SplitTile> tiles, double now)
        {
            var all = tiles.ToList();
            var shown = new List<List<long>>();
            pins.RemoveAll(pin =>
            {
                var members = all.Where(t => pin.Frames.ContainsKey(t.Id)).ToList();
                // all of them away: minimized together, or on another desktop
                if (members.Count == 0) return false;
                var isWhole = members.Count == pin.Frames.Count;
                var hasTime = now - pin.Since < Settling;
                if (!isWhole || !hasTime && !members.All(m => Alike(pin.Frames[m.Id], m.Frame, pin.IsSettled))) return !hasTime;
                shown.Add(pin.Frames.Keys.OrderBy(i => i).ToList());
                if (!hasTime && !pin.IsSettled) { pin.Frames = members.ToDictionary(m => m.Id, m => m.Frame); pin.IsSettled = true; }
                return false;
            });
            return shown;
        }

        private static bool Alike(Box a, Box b, bool isSettled) => isSettled
            ? new[] { a.X - b.X, a.Y - b.Y, a.Right - b.Right, a.Bottom - b.Bottom }.All(d => Math.Abs(d) <= Tolerance)
            : Math.Abs(a.X - b.X) <= Near && Math.Abs(a.Y - b.Y) <= Near;
    }
}
