using System;
using System.Collections.Generic;
using System.Linq;

namespace AmysTab.Core
{
    public sealed class SplitTile
    {
        public readonly long Id;
        public readonly Box Frame;
        public SplitTile(long id, Box frame) { Id = id; Frame = frame; }
    }

    /// <summary>Finds windows laid out side by side. Same rules as the Mac app, see SplitGroupSpecs.md.</summary>
    public static class SplitGroups
    {
        private const double MaxOverlap = 24, MinScreenShare = 0.85, MinFilledShare = 0.92;
        private const int MaxGroupSize = 6, MaxCandidates = 14;

        /// <param name="tiles">From the topmost window down.</param>
        /// <param name="areas">The usable part of each screen.</param>
        /// <param name="pinned">Groups made by hand, kept as they are.</param>
        public static List<List<long>> Find(IEnumerable<SplitTile> tiles, IEnumerable<Box> areas, List<List<long>>? pinned = null)
        {
            var groups = pinned ?? new List<List<long>>();
            var taken = new HashSet<long>(groups.SelectMany(g => g));
            var all = tiles.Where(t => !taken.Contains(t.Id)).ToList();
            foreach (var area in areas)
            {
                var pool = all.Where(t => area.Contains(t.Frame.MidX, t.Frame.MidY)).ToList();
                while (pool.Count > 0)
                {
                    var first = pool[0];
                    pool.RemoveAt(0);
                    var candidates = pool.Where(t => Fits(t, new[] { first })).Take(MaxCandidates).ToList();
                    var members = Complete(first, candidates, area);
                    if (members == null) continue;
                    groups.Add(members.Select(m => m.Id).ToList());
                    pool.RemoveAll(members.Contains);
                }
            }
            return groups;
        }

        /// <summary>The group whose deepest window is as close to the top as possible: that is the one the user sees.</summary>
        private static List<SplitTile>? Complete(SplitTile first, List<SplitTile> candidates, Box area)
        {
            for (var depth = 0; depth < candidates.Count; depth++)
            {
                var members = Search(new List<SplitTile> { first, candidates[depth] }, candidates, 0, depth, area);
                if (members != null) return members;
            }
            return null;
        }

        private static List<SplitTile>? Search(List<SplitTile> chosen, List<SplitTile> pool, int from, int to, Box area)
        {
            if (IsSplit(chosen, area)) return chosen;
            if (chosen.Count >= MaxGroupSize) return null;
            for (var i = from; i < to; i++)
            {
                if (!Fits(pool[i], chosen)) continue;
                var members = Search(new List<SplitTile>(chosen) { pool[i] }, pool, i + 1, to, area);
                if (members != null) return members;
            }
            return null;
        }

        private static bool Fits(SplitTile tile, IEnumerable<SplitTile> others) => others.All(o =>
        {
            var shared = o.Frame.Intersect(tile.Frame);
            return Math.Min(shared.Width, shared.Height) <= MaxOverlap;
        });

        private static bool IsSplit(List<SplitTile> tiles, Box area)
        {
            if (tiles.Count < 2) return false;
            for (var i = 1; i < tiles.Count; i++) if (!Fits(tiles[i], tiles.Take(i))) return false;
            var bounds = tiles.Skip(1).Aggregate(tiles[0].Frame, (b, t) => b.Union(t.Frame));
            return bounds.Intersect(area).Area >= area.Area * MinScreenShare && tiles.Sum(t => t.Frame.Area) >= bounds.Area * MinFilledShare;
        }
    }
}
