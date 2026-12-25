using System.Linq;
using AmysTab.Core;
using Xunit;

public class WardrobeTests
{
    private const string Plain = "2027-06-01", Noel = "2026-12-24";
    private readonly Wardrobe wardrobe = Wardrobe.Shared;
    private readonly Closet closet = new Closet(Wardrobe.Shared) { Clock = () => new System.DateTime(2026, 6, 1, 12, 0, 0) };

    [Fact]
    public void EveryItemIsNamedAndDrawn()
    {
        Assert.Equal(wardrobe.Items.Count, wardrobe.Items.Select(i => i.Id).Distinct().Count());
        Assert.All(wardrobe.Items, i => Assert.True(i.Name.Length > 0 && (i.Slot == Slot.Fur ? i.Coat.Length == 3 : i.Strokes.Count > 0), i.Id));
        Assert.All(wardrobe.Holidays, h => Assert.Equal(h.Items.Length, h.Items.Select(i => wardrobe.Find(i)!.Slot).Distinct().Count()));
    }

    [Fact]
    public void TextsNameTheAnimal()
    {
        var own = new Wardrobe("text dog | cún | puppy\ntext cat | mèo | kitty\nlevel 0 | {Pet} nhí | Little {pet}\ntext a | Bé {pet} {0} | x");
        Assert.Equal(("Cún nhí", "Bé cún 1"), (own.Level(1), own.Text("a", 1)));
        own.Pet = Pet.Cat;
        Assert.Equal(("Mèo nhí", "Bé mèo 1"), (own.Level(1), own.Text("a", 1)));
    }

    [Fact]
    public void HolidayDates()
    {
        Assert.Equal("noel", wardrobe.HolidayOn(Noel)?.Id);
        Assert.Equal("newyear", wardrobe.HolidayOn("2026-12-31")?.Id);
        Assert.Equal("newyear", wardrobe.HolidayOn("2027-01-01")?.Id);
        Assert.Equal("tet", wardrobe.HolidayOn("2027-02-06")?.Id);
        Assert.Null(wardrobe.HolidayOn(Plain));
    }

    [Fact]
    public void OneItemPerSlotAndEachPuppyOnItsOwn()
    {
        closet.Toggle(0, new[] { "cap" }, Plain);
        closet.Toggle(0, new[] { "bone" }, Plain);
        closet.Toggle(0, new[] { "bow" }, Plain);
        Assert.Equal(new[] { "bone", "bow" }, closet.Outfit(0, Plain));
        Assert.Empty(closet.Outfit(1, Plain));
        closet.Toggle(0, new[] { "bow" }, Plain);
        Assert.Equal(new[] { "bone" }, closet.Outfit(0, Plain));
    }

    [Fact]
    public void ASetIsWornAndTakenOffTogether()
    {
        var berry = new[] { "strawberry", "strawberrysuit" };
        Assert.Equal(new[] { "bone", "strawberry", "strawberrysuit" }, wardrobe.Toggle(berry, new[] { "cap", "bone" }));
        Assert.Equal(new[] { "bone" }, wardrobe.Toggle(berry, berry.Append("bone").ToArray()));
        Assert.All(wardrobe.Shelves(null).SelectMany(s => s.pieces), p => Assert.Equal(p.Items.Length, p.Items.Select(i => wardrobe.Find(i)!.Slot).Distinct().Count()));
        Assert.Equal(wardrobe.Items.Count, System.Enum.GetValues(typeof(Slot)).Cast<Slot>().Sum(s => wardrobe.Shelves(s).Sum(g => g.pieces.Count)));
    }

    [Fact]
    public void HolidaysDressThemUntilTheUserPicks()
    {
        closet.Toggle(0, new[] { "snow" }, Plain);
        Assert.Equal(new[] { "santa", "santacoat", "gift", "snow" }, closet.Outfit(0, Noel));
        closet.Toggle(0, new[] { "beanie" }, Noel);
        Assert.Equal(new[] { "santacoat", "gift", "snow", "beanie" }, closet.Outfit(0, Noel));
        Assert.Contains("santa", closet.Outfit(1, Noel));
        Assert.Contains("santa", closet.Outfit(0, "2027-12-24"));
        closet.Holidays = false;
        Assert.Empty(closet.Outfit(1, Noel));
    }

    [Fact]
    public void ADayCountsOnceAndUnlocksItsItems()
    {
        Assert.Empty(closet.Count("2027-06-01")!);
        Assert.Null(closet.Count("2027-06-01"));
        Assert.Equal(new[] { "star" }, closet.Count("2027-06-09")!.Select(i => i.Id));
        Assert.True(closet.IsUnlocked(wardrobe.Find("star")!.Day));
        Assert.False(closet.IsUnlocked(wardrobe.Find("crown")!.Day));
    }

    [Fact]
    public void TheCatHasEverythingAndThePuppyGrowsIntoIt()
    {
        using (var reader = new System.IO.StreamReader(typeof(Wardrobe).Assembly.GetManifestResourceStream("wardrobe.txt")!))
        {
            var own = new Wardrobe(reader.ReadToEnd()) { Pet = Pet.Cat };
            var cats = new Closet(own) { Clock = () => new System.DateTime(2026, 6, 1, 12, 0, 0) };
            Assert.All(own.Items, i => Assert.True(cats.IsUnlocked(i.Day)));
            cats.Toggle(0, new[] { "crown" }, Plain);
            cats.Toggle(0, new[] { "bone" }, Plain);
            Assert.Equal(new[] { "crown", "bone" }, cats.Outfit(0, Plain));
            own.Pet = Pet.Dog;
            Assert.Equal(new[] { "bone" }, cats.Outfit(0, Plain));
        }
    }

    [Fact]
    public void TheSealTurnsGrayAndOpensItemsLikeThePuppy()
    {
        using (var reader = new System.IO.StreamReader(typeof(Wardrobe).Assembly.GetManifestResourceStream("wardrobe.txt")!))
        {
            var own = new Wardrobe(reader.ReadToEnd()) { Pet = Pet.Seal };
            var seals = new Closet(own);
            Assert.Equal(("seal 0", "FFFFFF"), (own.Look, own.SealCoat[0]));
            Assert.False(seals.IsUnlocked(own.Find("crown")!.Day));
            seals.Days = 14;
            Assert.Equal(0, own.SealStage);
            seals.Days = 15;
            Assert.Equal(1, own.SealStage);
            seals.Days = 300;
            Assert.Equal(("seal 2", 3), (own.Look, own.SealCoat.Length));
            Assert.True(seals.IsUnlocked(own.Find("crown")!.Day));
            Assert.Equal("Hải cẩu huyền thoại", own.Level(300));
            own.Pet = Pet.Dog;
            Assert.Equal("dog", own.Look);
        }
    }

    [Fact]
    public void AtNightTheyWearPajamasUntilTheUserPicks()
    {
        closet.Toggle(0, new[] { "bone" }, Plain);
        closet.Clock = () => new System.DateTime(2026, 6, 1, 23, 10, 0);
        Assert.Equal(new[] { "nightcap", "pajama" }, closet.Outfit(0, Plain));
        Assert.Contains("santa", closet.Outfit(0, Noel));
        closet.Wear(0, "cap", Plain);
        Assert.Equal(new[] { "pajama", "cap" }, closet.Outfit(0, Plain));
        closet.Clock = () => new System.DateTime(2026, 6, 2, 4, 50, 0);
        Assert.Contains("cap", closet.Outfit(0, Plain));
        Assert.True(closet.IsInPajamas(1, Plain));
        closet.Clock = () => new System.DateTime(2026, 6, 2, 23, 0, 0);
        Assert.Contains("nightcap", closet.Outfit(0, Plain));
        closet.Nights = false;
        Assert.Contains("cap", closet.Outfit(0, Plain));
    }

    [Fact]
    public void AnItemGoesToTheOtherSideAndBack()
    {
        closet.Turn(0, Slot.Toy);
        closet.Turn(0, Slot.Back);
        Assert.Equal(new[] { Slot.Toy, Slot.Back }, closet.TurnedSlots(0));
        Assert.Empty(closet.TurnedSlots(1));
        closet.Turn(0, Slot.Toy);
        Assert.Equal("back", closet.Turned[0]);
        Assert.True(wardrobe.Find("guitar")!.Turns && !wardrobe.Find("cape")!.Turns);
    }

    [Fact]
    public void EveryAnimalHasItsOwnName()
    {
        closet.Rename(0, " Bông ");
        closet.Rename(1, "Mochi");
        wardrobe.Pet = Pet.Cat;
        Assert.Equal("", closet.Name(0));
        closet.Rename(0, "Miu");
        wardrobe.Pet = Pet.Seal;
        Assert.Equal("", closet.Name(0));
        closet.Rename(1, "Su");
        wardrobe.Pet = Pet.Rabbit;
        Assert.Equal("", closet.Name(0));
        closet.Rename(0, "Bống");
        Assert.Equal("Thỏ sữa", wardrobe.Level(1));
        wardrobe.Pet = Pet.Hamster;
        closet.Rename(1, "Bắp");
        Assert.Equal("Hamster sữa", wardrobe.Level(1));
        wardrobe.Pet = Pet.Dog;
        Assert.Equal(new[] { "Bông", "Mochi", "Miu", "", "", "Su", "Bống", "", "", "Bắp" }, closet.Names);
    }

    [Fact]
    public void AsksAboutTheWindowUnusedForTheLongest()
    {
        var idle = new IdleWindows();
        idle.Note(new[] { (1L, 0L), (2L, 0L) }, 0);
        idle.Note(new[] { (1L, 9L), (2L, 0L), (3L, 0L) }, 23);
        Assert.Null(idle.Pick(new[] { 1L, 2L, 3L }, 23));
        Assert.Equal(2, idle.Pick(new[] { 1L, 2L, 3L }, 26));
        Assert.Null(idle.Pick(new[] { 1L, 2L, 3L }, 27));
        idle.Keep(2);
        Assert.Equal(1, idle.Pick(new[] { 1L, 2L, 3L }, 60));
    }
}
