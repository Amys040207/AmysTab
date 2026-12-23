using System;
using System.Collections.Generic;
using System.Linq;

namespace AmysTab.Core
{
    /// <summary>Tiles the user dragged stay where they were dropped; the others keep flowing around them, last used first.</summary>
    public sealed class TilePins
    {
        private readonly Dictionary<long, int> slots;
        public TilePins() { slots = new Dictionary<long, int>(); }
        private TilePins(Dictionary<long, int> slots) { this.slots = new Dictionary<long, int>(slots); }
        public TilePins Copy() => new TilePins(slots);

        /// <param name="ids">The windows of a tile: a group has several, and any of them holds its place.</param>
        public List<T> Order<T>(IEnumerable<T> tiles, Func<T, IEnumerable<long>> ids)
        {
            var placed = tiles.Select(tile => (tile, slot: Slot(ids(tile)))).ToList();
            var order = placed.Where(p => p.slot < 0).Select(p => p.tile).ToList();
            var next = 0;
            foreach (var (tile, slot) in placed.Where(p => p.slot >= 0).OrderBy(p => p.slot))
            {
                var at = Math.Min(Math.Max(slot, next), order.Count);
                order.Insert(at, tile);
                next = at + 1;
            }
            return order;
        }

        /// <summary>Moves a tile of `order`, pins it there, and keeps the tiles pinned before where they now show.</summary>
        public List<T> Move<T>(IReadOnlyList<T> order, int from, int to, Func<T, IEnumerable<long>> ids)
        {
            var moved = order.ToList();
            moved.RemoveAt(from);
            moved.Insert(to, order[from]);
            for (var i = 0; i < moved.Count; i++)
                if (i == to || Slot(ids(moved[i])) >= 0) foreach (var id in ids(moved[i])) slots[id] = i;
            return moved;
        }

        public void Forget(Func<long, bool> isGone) { foreach (var id in slots.Keys.Where(isGone).ToList()) slots.Remove(id); }

        private int Slot(IEnumerable<long> ids)
        {
            foreach (var id in ids) if (slots.TryGetValue(id, out var slot)) return slot;
            return -1;
        }
    }
}
