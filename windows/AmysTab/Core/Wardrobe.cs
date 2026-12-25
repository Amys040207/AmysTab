using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Linq;

namespace AmysTab.Core
{
    /// <summary>In the order the switch in Settings shows them, and their names are kept.</summary>
    public enum Pet { Dog, Cat, Seal, Rabbit, Hamster }

    public enum Slot { Hat, Glasses, Neck, Outfit, Back, Toy, Fur }

    /// <summary>What the puppies can wear, and when: the file the Mac app reads too. See WardrobeSpecs.md.</summary>
    public sealed class Wardrobe
    {
        /// <summary>One drawn shape. `Width` is 0 for a filled one; an oval has numbers instead of a path.</summary>
        public sealed class Stroke
        {
            public string Color = "", Path = "";
            public double Width;
            public double[]? Oval;
            public bool IsDouble;
        }

        public sealed class Item
        {
            public string Id = "", Name = "", Group = "";
            public Slot Slot;
            public int Day;
            public readonly List<Stroke> Strokes = new List<Stroke>();
            public string[] Coat = new string[0];
            /// <summary>It sits on one side of the puppy, and can go to the other one.</summary>
            public bool Turns;
        }

        /// <summary>Something to click in the wardrobe: one item, or a set worn together. `Day` is when the last of them opens.</summary>
        public sealed class Piece
        {
            public string Id = "", Name = "", Group = "";
            public string[] Items = new string[0];
            public int Day;
        }

        public sealed class Holiday
        {
            public string Id = "", From = "", To = "";
            public string[] Items = new string[0];
            public bool Includes(string day)
            {
                day = day.Substring(day.Length - From.Length);
                bool after = string.CompareOrdinal(day, From) >= 0, before = string.CompareOrdinal(day, To) <= 0;
                return string.CompareOrdinal(From, To) <= 0 ? after && before : after || before;
            }
        }

        private static readonly Lazy<Wardrobe> shared = new Lazy<Wardrobe>(() =>
        {
            using (var reader = new StreamReader(typeof(Wardrobe).Assembly.GetManifestResourceStream("wardrobe.txt")!)) return new Wardrobe(reader.ReadToEnd());
        });
        public static Wardrobe Shared => shared.Value;
        /// <summary>The animal the app shows everywhere.</summary>
        public Pet Pet;
        public bool IsCat => Pet == Pet.Cat;
        public string PetName => Pet.ToString().ToLowerInvariant();
        /// <summary>How many days the app has been around, which the closet counts: the seal grows up along the way.</summary>
        public int Days;
        private readonly List<(int day, string[] coat)> seals = new List<(int, string[])>();
        /// <summary>How far the seal has grown, and its fur, muzzle and marks by then.</summary>
        public int SealStage => Math.Max(0, seals.FindLastIndex(s => s.day <= Days));
        public string[] SealCoat => seals[SealStage].coat;
        /// <summary>Changes whenever the bare animal has to be drawn anew.</summary>
        public string Look => Pet == Pet.Seal ? "seal " + SealStage : PetName;
        private readonly List<Piece> sets = new List<Piece>();
        private string[] groups = new string[0];
        public readonly List<Item> Items = new List<Item>();
        public readonly List<Holiday> Holidays = new List<Holiday>();
        private readonly List<(int day, string name)> levels = new List<(int, string)>();
        private readonly Dictionary<string, string> texts = new Dictionary<string, string>();

        public Wardrobe(string file)
        {
            foreach (var line in file.Split('\n').Select(l => l.TrimEnd('\r')).Where(l => l.Length > 0 && l[0] != '#'))
            {
                var words = line.Split(new[] { ' ' }, StringSplitOptions.RemoveEmptyEntries);
                var name = line.Split('|').Skip(1).FirstOrDefault()?.Trim() ?? "";
                switch (words[0])
                {
                    case "item": Items.Add(new Item { Slot = (Slot)Enum.Parse(typeof(Slot), words[1], true), Id = words[2], Day = int.Parse(words[3]), Group = words[4], Name = name, Turns = words[1] == "toy" }); break;
                    case "turns": Items.Last().Turns = true; break;
                    case "set": sets.Add(new Piece { Id = words[1], Group = words[2], Items = words[3].Split(','), Name = name }); break;
                    case "groups": groups = words.Skip(1).ToArray(); break;
                    case "level": levels.Add((int.Parse(words[1]), name)); break;
                    case "seal": seals.Add((int.Parse(words[1]), words.Skip(2).ToArray())); break;
                    case "text": texts[words[1]] = name; break;
                    case "holiday": Holidays.Add(new Holiday { Id = words[1], From = words[2], To = words[3], Items = words[4].Split(',') }); break;
                    case "coat": Items.Last().Coat = words.Skip(1).ToArray(); break;
                    default: Items.Last().Strokes.Add(Read(words)); break;
                }
            }
        }

        private static double Number(string word) => double.Parse(word, CultureInfo.InvariantCulture);

        private static Stroke Read(string[] words)
        {
            var kind = words[0].TrimEnd('*');
            return new Stroke
            {
                Color = words[1], IsDouble = words[0].EndsWith("*"), Width = kind == "line" ? Number(words[2]) : 0,
                Oval = kind == "oval" ? words.Skip(2).Select(Number).ToArray() : null,
                Path = kind == "oval" ? "" : string.Join(" ", words.Skip(kind == "line" ? 3 : 2))
            };
        }

        public Item? Find(string id) => Items.FirstOrDefault(i => i.Id == id);
        /// <summary>What they put on at night, by themselves.</summary>
        public string[] Pajamas => sets.First(s => s.Id == "sleepy").Items;
        public List<Item> Specials => Items.Where(i => i.Day > 0).OrderBy(i => i.Day).ToList();

        /// <summary>One shelf of the wardrobe, or the full sets for null, under the names of its groups. What opens later comes last.</summary>
        public List<(string title, List<Piece> pieces)> Shelves(Slot? slot)
        {
            var pieces = slot == null
                ? sets.Select(s => new Piece { Name = s.Name, Group = s.Group, Items = s.Items, Day = s.Items.Max(i => Find(i)?.Day ?? 0) }).ToList()
                : Items.Where(i => i.Slot == slot).Select(i => new Piece { Name = i.Name, Group = i.Group, Items = new[] { i.Id }, Day = i.Day }).ToList();
            return groups.Select(g => (Text(g), pieces.Where(p => p.Group == g && p.Day == 0).ToList()))
                .Append((Text(IsCat ? "specialOpen" : "special"), pieces.Where(p => p.Day > 0).OrderBy(p => p.Day).ToList())).Where(s => s.Item2.Count > 0).ToList();
        }

        /// <summary>`day` is year-month-day.</summary>
        public Holiday? HolidayOn(string day) => Holidays.FirstOrDefault(h => h.Includes(day));
        public string Text(string key, params object[] values) => string.Format(Naming(texts[key]), values);
        public string Level(int day) => Naming(levels.Last(l => l.day <= day).name);
        private string Naming(string text)
        {
            var pet = texts[PetName];
            return text.Replace("{pet}", pet).Replace("{Pet}", char.ToUpper(pet[0]) + pet.Substring(1));
        }

        /// <summary>At most one item per slot: the new ones take the place of the old ones, or come off when all were worn already.</summary>
        public string[] Toggle(string[] ids, string[] outfit)
        {
            if (ids.Any(i => Find(i) == null)) return outfit;
            var slots = ids.Select(i => Find(i)!.Slot).ToList();
            var others = outfit.Where(o => Find(o) is Item other && !slots.Contains(other.Slot));
            return (ids.All(outfit.Contains) ? others : others.Concat(ids)).ToArray();
        }
    }

    /// <summary>What each puppy wears today, and how many days it has been around. Index 0 is the right puppy, 1 the left one.</summary>
    public sealed class Closet
    {
        public int Days { get => days; set => days = wardrobe.Days = value; }
        private int days;
        public string LastDay = "";
        public bool Holidays = true, Tidies = true, Nights = true, Cares = true;
        public Func<DateTime> Clock = () => DateTime.Now;
        public readonly string[] Chosen = { "", "" }, Skipped = { "", "" }, Turned = { "", "" }, NightSkipped = { "", "" };
        /// <summary>The two dogs, then the two cats, the two seals, the two rabbits and the two hamsters.</summary>
        public readonly string[] Names = { "", "", "", "", "", "", "", "", "", "" };
        public const int LongestName = 20;
        private readonly Wardrobe wardrobe;

        public Closet(Wardrobe wardrobe) { this.wardrobe = wardrobe; }

        public static string Today => DateTime.Now.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture);

        /// <summary>The first opening of a day counts. Returns what that day unlocks, null when nothing changed.</summary>
        public List<Wardrobe.Item>? Count(string today)
        {
            if (LastDay == today) return null;
            LastDay = today;
            Days++;
            // everything the first day brings was there from the start
            return Days == 1 || wardrobe.IsCat ? new List<Wardrobe.Item>() : wardrobe.Items.Where(i => i.Day == Days).ToList();
        }

        /// <summary>The cat has everything from the start. The others grow into their special items.</summary>
        public bool IsUnlocked(int day) => wardrobe.IsCat || day <= Math.Max(1, Days);

        public Wardrobe.Holiday? Holiday(int puppy, string today) =>
            Holidays && wardrobe.HolidayOn(today) is Wardrobe.Holiday holiday && Skipped[puppy] != Mark(holiday, today) ? holiday : null;

        /// <summary>From 11 in the evening to 5 in the morning. The night belongs to the day it started on.</summary>
        private string? Night()
        {
            var now = Clock();
            return now.Hour >= 23 || now.Hour < 5 ? now.AddHours(-6).ToString("yyyy-MM-dd", CultureInfo.InvariantCulture) : null;
        }

        public bool IsInPajamas(int puppy, string today) => Nights && Holiday(puppy, today) == null && Night() is string night && NightSkipped[puppy] != night;

        public string[] Outfit(int puppy, string today)
        {
            var chosen = Chosen[puppy].Split(new[] { ',' }, StringSplitOptions.RemoveEmptyEntries).Where(c => wardrobe.Find(c) is Wardrobe.Item item && IsUnlocked(item.Day)).ToArray();
            var own = Holiday(puppy, today)?.Items ?? (IsInPajamas(puppy, today) ? wardrobe.Pajamas : null);
            return own != null ? own.Concat(chosen.Where(c => wardrobe.Find(c)?.Slot == Slot.Fur)).ToArray() : chosen;
        }

        public void Toggle(int puppy, string[] ids, string today) => Keep(puppy, wardrobe.Toggle(ids, Outfit(puppy, today)), today);
        public void Wear(int puppy, string id, string today) { if (!Outfit(puppy, today).Contains(id)) Toggle(puppy, new[] { id }, today); }
        /// <summary>The slots whose item the user moved to the other side.</summary>
        public Slot[] TurnedSlots(int puppy) => Turned[puppy].Split(',').Where(s => Enum.TryParse<Slot>(s, true, out _)).Select(s => (Slot)Enum.Parse(typeof(Slot), s, true)).ToArray();
        public void Turn(int puppy, Slot slot)
        {
            var slots = TurnedSlots(puppy);
            Turned[puppy] = string.Join(",", (slots.Contains(slot) ? slots.Where(s => s != slot) : slots.Append(slot)).Select(s => s.ToString().ToLowerInvariant()));
        }

        public string Name(int puppy) => Names[Animal(puppy)];
        public void Rename(int puppy, string name) => Names[Animal(puppy)] = name.Trim();
        private int Animal(int puppy) => puppy + (int)wardrobe.Pet * 2;

        public void TakeAllOff(int puppy, string today) => Keep(puppy, new string[0], today);

        /// <summary>A choice made on a holiday or at night is kept: that puppy no longer dresses up by itself until the next one.</summary>
        private void Keep(int puppy, string[] outfit, string today)
        {
            if (Holiday(puppy, today) is Wardrobe.Holiday holiday) Skipped[puppy] = Mark(holiday, today);
            else if (IsInPajamas(puppy, today)) NightSkipped[puppy] = Night()!;
            Chosen[puppy] = string.Join(",", outfit);
        }

        private static string Mark(Wardrobe.Holiday holiday, string today) => holiday.Id + "-" + today.Substring(0, 4);
    }

    /// <summary>Finds a window nobody has used for a whole day. Same as the Mac app, see PuppySpecs.md. Times are in hours.</summary>
    public sealed class IdleWindows
    {
        public const double IdleTime = 24, TimeBetweenQuestions = 4;
        private Dictionary<long, (long mark, double at)> seen = new Dictionary<long, (long, double)>();
        private readonly HashSet<long> kept = new HashSet<long>();
        private double? askedAt;

        /// <summary>`mark` changes whenever the window gets used. A window met for the first time counts as used now.</summary>
        public void Note(IEnumerable<(long id, long mark)> windows, double now)
        {
            seen = windows.ToDictionary(w => w.id, w => seen.TryGetValue(w.id, out var before) && before.mark == w.mark ? before : (w.mark, now));
            kept.IntersectWith(seen.Keys);
        }

        /// <summary>The window unused for the longest among `shown`, or null when it is too soon to ask again.</summary>
        public long? Pick(IEnumerable<long> shown, double now)
        {
            if (now - askedAt < TimeBetweenQuestions) return null;
            var idle = shown.Where(id => !kept.Contains(id) && seen.TryGetValue(id, out var s) && now - s.at >= IdleTime).OrderBy(id => seen[id].at).ToList();
            if (idle.Count == 0) return null;
            askedAt = now;
            return idle[0];
        }

        public void Keep(long id) => kept.Add(id);
    }
}
