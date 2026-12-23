using System;
using System.Collections.Generic;
using System.Linq;

namespace AmysTab.Core
{
    [Flags]
    public enum Mods { None = 0, Shift = 1, Ctrl = 2, Alt = 4, Win = 8 }

    public readonly struct Hotkey : IEquatable<Hotkey>
    {
        public readonly Mods Mods;
        public readonly int Key;
        public Hotkey(Mods mods, int key) { Mods = mods; Key = key; }
        public bool IsSet => Key != 0;
        public bool Equals(Hotkey o) => Mods == o.Mods && Key == o.Key;
        public override bool Equals(object? o) => o is Hotkey h && Equals(h);
        public override int GetHashCode() => Key * 16 + (int)Mods;
        public string Save() => $"{(int)Mods}:{Key}";
        public static Hotkey? Load(string text)
        {
            var parts = text.Split(':');
            return parts.Length == 2 && int.TryParse(parts[0], out var m) && int.TryParse(parts[1], out var k) && m >= 0 && m < 16 && k >= 0 && k < 256
                ? new Hotkey((Mods)m, k) : (Hotkey?)null;
        }
    }

    public enum KeyAction { Open, OpenSameApp, Search, Group, Close, Minimize, Maximize, Quit }

    public sealed class Shortcuts
    {
        public static readonly Dictionary<KeyAction, Hotkey> Defaults = new Dictionary<KeyAction, Hotkey>
        {
            [KeyAction.Open] = new Hotkey(Mods.Win, Vk.Tab), [KeyAction.OpenSameApp] = new Hotkey(Mods.Win, Vk.Backquote),
            [KeyAction.Search] = new Hotkey(Mods.None, 'F'), [KeyAction.Group] = new Hotkey(Mods.None, 'G'), [KeyAction.Close] = new Hotkey(Mods.None, 'W'), [KeyAction.Minimize] = new Hotkey(Mods.None, 'M'),
            [KeyAction.Maximize] = new Hotkey(Mods.None, 'S'), [KeyAction.Quit] = new Hotkey(Mods.None, 'Q')
        };
        /// <summary>Alt opened the switcher up to 11.10.2. Whoever still has those keys gets the new ones, once.</summary>
        public void LeaveOldDefaults()
        {
            foreach (var action in new[] { KeyAction.Open, KeyAction.OpenSameApp })
                if (map[action].Equals(new Hotkey(Mods.Alt, Defaults[action].Key))) map[action] = Defaults[action];
        }

        private readonly Dictionary<KeyAction, Hotkey> map = new Dictionary<KeyAction, Hotkey>(Defaults);
        public Hotkey this[KeyAction action] { get => map[action]; set => map[action] = value; }
        public static bool Opens(KeyAction action) => action == KeyAction.Open || action == KeyAction.OpenSameApp;
        public Shortcuts Copy() { var copy = new Shortcuts(); foreach (var pair in map) copy[pair.Key] = pair.Value; return copy; }

        public enum Problem { None, NeedsModifier, Reserved, Taken }

        /// <summary>Can `hotkey` be used for `action`? `owner` is the action that already has it.</summary>
        public Problem Check(KeyAction action, Hotkey hotkey, out KeyAction owner)
        {
            owner = action;
            if (!hotkey.IsSet) return Problem.None;
            if (Opens(action) && (hotkey.Mods & ~Mods.Shift) == Mods.None) return Problem.NeedsModifier;
            if (Vk.IsReserved(hotkey.Key) || !Opens(action) && hotkey.Key == Vk.Tab) return Problem.Reserved;
            foreach (var pair in map)
            {
                if (pair.Key == action || Opens(pair.Key) != Opens(action)) continue;
                if (pair.Value.Equals(hotkey)) { owner = pair.Key; return Problem.Taken; }
            }
            // a key pressed while the switcher is held open can't both move the selection and act
            foreach (var pair in map)
            {
                if (Opens(pair.Key) == Opens(action) || pair.Value.Key != hotkey.Key) continue;
                owner = pair.Key;
                return Problem.Taken;
            }
            return Problem.None;
        }
    }

    public static class Vk
    {
        public const int Back = 0x08, Tab = 0x09, Enter = 0x0D, Escape = 0x1B, Space = 0x20, Left = 0x25, Up = 0x26, Right = 0x27, Down = 0x28, Backquote = 0xC0;

        public static Mods Modifier(int vk)
        {
            switch (vk)
            {
                case 0x10: case 0xA0: case 0xA1: return Mods.Shift;
                case 0x11: case 0xA2: case 0xA3: return Mods.Ctrl;
                case 0x12: case 0xA4: case 0xA5: return Mods.Alt;
                case 0x5B: case 0x5C: return Mods.Win;
                default: return Mods.None;
            }
        }

        public static bool IsReserved(int vk) => vk == Escape || vk == Enter || vk >= Left && vk <= Down;
    }

    public enum Command { None, Open, OpenSameApp, Next, Previous, Left, Right, Up, Down, Search, Group, EndGroup, Close, Minimize, Maximize, Quit, Commit, Cancel, Recorded, Reveal, Deep }

    public readonly struct KeyResult
    {
        public readonly Command Command;
        /// <summary>The key must not reach the app in front.</summary>
        public readonly bool Swallow;
        public readonly Hotkey Recorded;
        public KeyResult(Command command, bool swallow, Hotkey recorded = default) { Command = command; Swallow = swallow; Recorded = recorded; }
    }

    /// <summary>What happens when the keys that hold the switcher open are let go.</summary>
    public enum AfterRelease { Focus, Stay, Search }

    /// <summary>Turns raw key events into commands. Called from the hook's thread and the UI's, hence the lock.</summary>
    public sealed class KeyMachine
    {
        private enum Mode { Idle, Holding, Searching, Grouping, Recording }
        private readonly object gate = new object();
        private readonly HashSet<int> swallowed = new HashSet<int>();
        private Mode mode;
        private Hotkey opener;
        private Shortcuts shortcuts = new Shortcuts();
        private bool released;
        private AfterRelease afterRelease;
        public AfterRelease AfterRelease { set { lock (gate) afterRelease = value; } }
        public Shortcuts Shortcuts { set { lock (gate) shortcuts = value.Copy(); } }
        public bool IsOpen { get { lock (gate) return mode == Mode.Holding || mode == Mode.Searching || mode == Mode.Grouping; } }

        public void BeginSearch() { lock (gate) if (mode == Mode.Holding || mode == Mode.Grouping) mode = Mode.Searching; }
        /// <summary>Enter only asked something: the switcher is still there.</summary>
        public void KeepSearching() { lock (gate) if (mode == Mode.Idle) mode = Mode.Searching; }
        /// <summary>From here the switcher stays open, whatever keys are let go.</summary>
        public void BeginGroup() { lock (gate) if (mode == Mode.Holding || mode == Mode.Searching) mode = Mode.Grouping; }
        public void EndGroup() { lock (gate) if (mode == Mode.Grouping) { mode = Mode.Holding; released = true; } }
        /// <summary>Letting the keys go won't choose a window.</summary>
        public bool Stays { get { lock (gate) return mode != Mode.Holding || released || afterRelease != AfterRelease.Focus; } }
        /// <summary>Letting the keys go no longer closes the switcher. False when it already didn't.</summary>
        public bool Stay() { lock (gate) { var changes = mode == Mode.Holding && !released; if (changes) released = true; return changes; } }
        public void Close() { lock (gate) if (mode != Mode.Recording) mode = Mode.Idle; }
        public void Record(bool on) { lock (gate) mode = on ? Mode.Recording : Mode.Idle; }

        /// <summary>The last choice came from letting go of the keys, not from Enter.</summary>
        public bool WasReleased { get { lock (gate) return released; } }

        /// <summary>Windows sometimes drops a key-up. Does what the release we never heard about should have done.</summary>
        public Command MissedRelease(Mods down)
        {
            lock (gate)
            {
                return mode != Mode.Holding || released || (down & opener.Mods) == opener.Mods ? Command.None : Release();
            }
        }

        /// <param name="mods">Modifiers held, without the key of this event.</param>
        public KeyResult Handle(int vk, bool isDown, Mods mods)
        {
            lock (gate)
            {
                var modifier = Vk.Modifier(vk);
                if (modifier != Mods.None)
                {
                    if (isDown || mode != Mode.Holding || released || (opener.Mods & modifier) == 0) return default;
                    return new KeyResult(Release(), false);
                }
                if (!isDown) return new KeyResult(Command.None, swallowed.Remove(vk));
                var isRepeat = swallowed.Contains(vk);
                var result = Down(vk, mods, isRepeat);
                if (result.Swallow) swallowed.Add(vk);
                return result;
            }
        }

        private Command Release()
        {
            released = true;
            if (afterRelease == AfterRelease.Stay) return Command.None;
            mode = afterRelease == AfterRelease.Search ? Mode.Searching : Mode.Idle;
            return afterRelease == AfterRelease.Search ? Command.Search : Command.Commit;
        }

        private KeyResult Down(int vk, Mods mods, bool isRepeat)
        {
            if (mode == Mode.Recording)
            {
                if (isRepeat) return new KeyResult(Command.None, true);
                mode = Mode.Idle;
                return new KeyResult(Command.Recorded, true, vk == Vk.Escape ? default : new Hotkey(mods, vk));
            }
            foreach (var action in new[] { KeyAction.Open, KeyAction.OpenSameApp })
            {
                var hotkey = shortcuts[action];
                if (!hotkey.IsSet || hotkey.Key != vk) continue;
                var backwards = (hotkey.Mods & Mods.Shift) == 0 && (mods & Mods.Shift) != 0;
                if ((backwards ? mods & ~Mods.Shift : mods) != hotkey.Mods) continue;
                // opened to stay, then cycled again with the opening keys: letting them go chooses once more
                if (mode == Mode.Holding) released = false;
                if (mode == Mode.Holding || mode == Mode.Searching || mode == Mode.Grouping) return new KeyResult(backwards ? Command.Previous : Command.Next, true);
                mode = Mode.Holding;
                opener = hotkey;
                released = false;
                return new KeyResult(action == KeyAction.Open ? Command.Open : Command.OpenSameApp, true);
            }
            switch (mode)
            {
                case Mode.Holding: return new KeyResult(Held(vk, mods, isRepeat), true);
                case Mode.Grouping: return new KeyResult(Grouping(vk, mods, isRepeat), true);
                case Mode.Searching: return isRepeat && vk == Vk.Enter ? new KeyResult(Command.None, true) : Searching(vk, mods);
                // a key whose press we ate keeps repeating after the switcher closed
                default: return new KeyResult(Command.None, isRepeat);
            }
        }

        private Command Held(int vk, Mods mods, bool isRepeat)
        {
            switch (vk)
            {
                case Vk.Left: return Command.Left;
                case Vk.Right: return Command.Right;
                case Vk.Up: return Command.Up;
                case Vk.Down: return Command.Down;
                case Vk.Tab: return (mods & Mods.Shift) != 0 ? Command.Previous : Command.Next;
                case Vk.Enter: mode = Mode.Idle; return Command.Commit;
                case Vk.Escape: mode = Mode.Idle; return Command.Cancel;
            }
            if (isRepeat) return Command.None;
            var extra = mods & ~opener.Mods;
            foreach (var action in new[] { KeyAction.Search, KeyAction.Group, KeyAction.Close, KeyAction.Minimize, KeyAction.Maximize, KeyAction.Quit })
            {
                var hotkey = shortcuts[action];
                if (hotkey.Key != vk || (hotkey.Mods & ~opener.Mods) != extra) continue;
                if (action == KeyAction.Search) mode = Mode.Searching;
                if (action == KeyAction.Group) mode = Mode.Grouping;
                return (Command)Enum.Parse(typeof(Command), action.ToString());
            }
            return Command.None;
        }

        private Command Grouping(int vk, Mods mods, bool isRepeat)
        {
            switch (vk)
            {
                case Vk.Left: return Command.Left;
                case Vk.Right: return Command.Right;
                case Vk.Up: return Command.Up;
                case Vk.Down: return Command.Down;
                case Vk.Tab: return (mods & Mods.Shift) != 0 ? Command.Previous : Command.Next;
                case Vk.Enter: case Vk.Space: return isRepeat ? Command.None : Command.Commit;
                case Vk.Escape: mode = Mode.Holding; released = true; return Command.EndGroup;
                default: return Command.None;
            }
        }

        private KeyResult Searching(int vk, Mods mods)
        {
            switch (vk)
            {
                case Vk.Up: return new KeyResult(Command.Up, true);
                case Vk.Down: return new KeyResult(Command.Down, true);
                case Vk.Tab: return new KeyResult((mods & Mods.Shift) != 0 ? Command.Previous : Command.Next, true);
                case Vk.Enter: mode = Mode.Idle; return new KeyResult(mods == Mods.Ctrl ? Command.Reveal : Command.Commit, true);
                case Vk.Escape: mode = Mode.Idle; return new KeyResult(Command.Cancel, true);
                case 'D' when mods == Mods.Ctrl: return new KeyResult(Command.Deep, true);
                default: return default;
            }
        }
    }
}
